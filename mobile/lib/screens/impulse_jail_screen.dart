import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../core/ui_prefs.dart';
import '../core/wrapped.dart';
import '../services/services.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import '../widgets/top_actions.dart' show dataVersion;

const jailColor = Color(0xFF2E2B4F);
const _jailSoft = Color(0xFF423E6B);
const _jailMute = Color(0xFFD5D1F2);

/// How long the wait still is, in plain words.
String waitLeft(Duration d) {
  if (d.inMinutes < 1) return 'less than a minute';
  String n(int v, String unit) => '$v $unit${v == 1 ? '' : 's'}';
  if (d.inDays >= 1) return d.inHours % 24 == 0 ? n(d.inDays, 'day') : '${n(d.inDays, 'day')}, ${n(d.inHours % 24, 'hour')}';
  if (d.inHours >= 1) return d.inMinutes % 60 == 0 ? n(d.inHours, 'hour') : '${n(d.inHours, 'hour')}, ${n(d.inMinutes % 60, 'minute')}';
  return n(d.inMinutes, 'minute');
}

/// How long something waits, offered when locking it up.
const jailWaits = [(24, '24 hours'), (72, '3 days'), (168, '1 week')];

/// Wanted things wait here before the user decides. Most urges pass; what
/// is let go counts as money kept.
class ImpulseJailScreen extends StatefulWidget {
  const ImpulseJailScreen({super.key});

  @override
  State<ImpulseJailScreen> createState() => _ImpulseJailScreenState();
}

class _ImpulseJailScreenState extends State<ImpulseJailScreen> {
  final _view = GlobalKey<AsyncViewState<({List<Json> items, Json summary})>>();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Countdowns move on while the screen is open.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => _view.currentState?.reload());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  ImpulseService get _jail => context.services.impulse!;

  Future<({List<Json> items, Json summary})> _load() async {
    final r = await Future.wait([_jail.list(), _jail.summary()]);
    return (items: r[0] as List<Json>, summary: r[1] as Json);
  }

  void _changed() {
    dataVersion.value++;
    _view.currentState?.reload();
  }

  Future<void> _add(Json summary) async {
    if (await addToJail(context, summary)) _changed();
  }

  Future<void> _decide(Json item, {required bool bought}) => decideJailItem(context, item, bought: bought, onChanged: _changed);

  Future<void> _remove(Json item) async {
    await _jail.delete(item['id'] as String);
    _changed();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AsyncView<({List<Json> items, Json summary})>(
          key: _view,
          load: _load,
          builder: (context, d, reload) {
            final state = context.watch<AppState>();
            final look = Look.of(context);
            String m(double v) => state.money.format(v, hidden: state.hideAmounts);
            final hourly = hourlyPayOf(context);
            final hours = context.watch<UiPrefs?>()?.workHours ?? 48;
            final kept = toDouble(d.summary['kept']);
            final waiting = d.items.where((i) => i['status'] == 'JAILED').toList();
            final decided = d.items.where((i) => i['status'] != 'JAILED').toList();
            final letGo = toInt(d.summary['let_go']), bought = toInt(d.summary['bought']);

            return Stack(children: [
              ListView(padding: EdgeInsets.zero, children: [
                HeroTop(
                  color: jailColor,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const BackButton(color: Colors.white),
                      Expanded(child: Text('Impulse Jail', style: figure(24, color: Colors.white))),
                      IconButton(
                        tooltip: 'How Impulse Jail works',
                        onPressed: () => showJailHelp(context),
                        icon: const Icon(Icons.help_outline, color: _jailMute),
                      ),
                    ]),
                    const Padding(
                      padding: EdgeInsets.only(left: 12),
                      child: Text('A waiting room for things you feel like buying. Wait first, then decide.',
                          style: TextStyle(color: _jailMute, fontSize: 14, height: 1.3)),
                    ),
                    const SizedBox(height: 14),
                    const Text('Kept by letting go', style: TextStyle(color: _jailMute, fontSize: 15)),
                    SizedBox(
                      width: double.infinity,
                      height: 66,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: CountUp(value: kept, text: m, style: figure(58, color: Look.sun)),
                      ),
                    ),
                    Text(
                      [
                        if (letGo > 0) '$letGo let go',
                        if (bought > 0) '$bought bought',
                        if (waiting.isNotEmpty) '${waiting.length} waiting',
                        if (kept > 0 && hourly != null && !state.hideAmounts) 'that is ${workTime(kept, hourly, hoursPerWeek: hours)} of work',
                      ].join(' · ').ifEmpty('Nothing locked up yet. Tap the button below to start.'),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (d.items.isEmpty) ...[
                      const SizedBox(height: 24),
                      const Block(child: JailSteps()),
                    ],
                    if (waiting.isNotEmpty) const SectionHeader('Waiting'),
                    for (final i in waiting)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _Cell(
                          item: i,
                          onLetGo: () => _decide(i, bought: false),
                          onBought: () => _decide(i, bought: true),
                          onRemove: () => _remove(i),
                        ),
                      ),
                    if (decided.isNotEmpty) const SectionHeader('Decided'),
                    for (final i in decided.take(30))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Block(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(children: [
                            Icon(i['status'] == 'LET_GO' ? Icons.check_circle : Icons.shopping_bag_outlined,
                                color: i['status'] == 'LET_GO' ? AppColors.income : look.mute),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(i['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(i['status'] == 'LET_GO' ? 'Let go' : 'Bought', style: TextStyle(fontSize: 13, color: look.mute)),
                              ]),
                            ),
                            Text(m(toDouble(i['amount'])),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: i['status'] == 'LET_GO' ? AppColors.income : look.mute,
                                  decoration: i['status'] == 'BOUGHT' ? TextDecoration.lineThrough : null,
                                )),
                            PopupMenuButton<String>(
                              tooltip: 'More',
                              onSelected: (v) => v == 'remove' ? _remove(i) : _jail.undo(i['id'] as String).then((_) => _changed()),
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'undo', child: Text('Put back in jail')),
                                PopupMenuItem(value: 'remove', child: Text('Remove')),
                              ],
                            ),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ]),
              Positioned(
                right: 16,
                bottom: 16 + MediaQuery.paddingOf(context).bottom,
                child: FloatingActionButton.extended(
                  heroTag: 'jail',
                  backgroundColor: jailColor,
                  foregroundColor: Colors.white,
                  onPressed: () => _add(d.summary),
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Lock something up'),
                ),
              ),
            ]);
          },
        ),
      );
}

/// The three steps, in plain words.
class JailSteps extends StatelessWidget {
  const JailSteps({super.key});

  static const steps = [
    ('1', Icons.lock_outline, 'Lock it up', 'Saw something you want, like new shoes or a gadget? Instead of buying it now, add it here with its price.'),
    ('2', Icons.hourglass_bottom, 'Wait', 'Pick 24 hours, 3 days or a week. Finverse reminds you when the time is up. Nothing is paid or blocked.'),
    ('3', Icons.how_to_reg_outlined, 'Decide', 'Still want it? Buy it with a clear head. Changed your mind? Tap “Let it go” and the price counts as money you kept.'),
  ];

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('How it works', style: figure(20, color: look.ink)),
      const SizedBox(height: 4),
      Text('Most “I want it now” feelings fade within a day. A short wait saves money without saying no to everything.',
          style: TextStyle(fontSize: 14, color: look.mute, height: 1.35)),
      const SizedBox(height: 14),
      for (final (n, icon, title, line) in steps)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: jailColor,
              child: Icon(icon, size: 17, color: Colors.white, semanticLabel: 'Step $n'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(line, style: const TextStyle(fontSize: 14, height: 1.35)),
              ]),
            ),
          ]),
        ),
      Text('“Kept” is a running total of what you chose not to buy. It is not moved anywhere: it simply stayed in your account.',
          style: TextStyle(fontSize: 13, color: look.mute, height: 1.35)),
    ]);
  }
}

Future<void> showJailHelp(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const SingleChildScrollView(padding: EdgeInsets.fromLTRB(20, 0, 20, 28), child: JailSteps()),
    );

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// Prison bars.
class _Bars extends StatelessWidget {
  const _Bars({required this.size, required this.color, this.lift = 0});
  final double size;
  final Color color;

  /// 0: bars down; 1: lifted right up (time served).
  final double lift;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: CustomPaint(painter: _BarsPainter(color, lift)));
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.color, this.lift);
  final Color color;
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = size.width / 11
      ..strokeCap = StrokeCap.round;
    final top = size.height * 0.08, bottom = size.height * (0.92 - 0.8 * lift.clamp(0, 1));
    if (bottom <= top) return;
    canvas.drawLine(Offset(size.width * 0.08, top), Offset(size.width * 0.92, top), p);
    for (var i = 0; i < 4; i++) {
      final x = size.width * (0.18 + i * 0.213);
      canvas.drawLine(Offset(x, top), Offset(x, bottom), p);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.color != color || old.lift != lift;
}

/// A waiting item: what it is, how long is left, and the choice once free.
class _Cell extends StatelessWidget {
  const _Cell({required this.item, required this.onLetGo, required this.onBought, required this.onRemove});
  final Json item;
  final VoidCallback onLetGo, onBought, onRemove;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final jailed = item['jailed_at'] as DateTime, release = item['release_at'] as DateTime;
    final now = DateTime.now();
    final total = release.difference(jailed).inSeconds;
    final served = total <= 0 ? 1.0 : (now.difference(jailed).inSeconds / total).clamp(0.0, 1.0);
    final free = item['free'] == true || served >= 1;
    final hourly = hourlyPayOf(context);
    final amount = toDouble(item['amount']);
    return Block(
      color: free ? Look.sun : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: free ? Colors.white : jailColor, borderRadius: BorderRadius.circular(14)),
            child: Stack(alignment: Alignment.center, children: [
              Icon(Icons.shopping_bag_outlined, color: free ? Look.onSun : _jailMute, size: 26),
              _Bars(size: 44, color: free ? Look.onSun.withValues(alpha: 0.5) : Colors.white, lift: served),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item['name'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: free ? Look.onSun : null)),
              Text(
                [
                  state.money.format(amount, hidden: state.hideAmounts),
                  if (hourly != null && !state.hideAmounts) workTime(amount, hourly, hoursPerWeek: context.watch<UiPrefs?>()?.workHours ?? 48),
                ].join(' · '),
                style: TextStyle(fontSize: 14, color: free ? Look.onSun : look.mute),
              ),
            ]),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            iconColor: free ? Look.onSun : null,
            onSelected: (v) => switch (v) { 'let_go' => onLetGo(), 'bought' => onBought(), _ => onRemove() },
            itemBuilder: (_) => [
              if (!free) const PopupMenuItem(value: 'let_go', child: Text('Let it go now')),
              if (!free) const PopupMenuItem(value: 'bought', child: Text('I bought it anyway')),
              const PopupMenuItem(value: 'remove', child: Text('Remove')),
            ],
          ),
        ]),
        if (item['note'] != null) ...[
          const SizedBox(height: 8),
          Text('“${item['note']}”', style: TextStyle(fontStyle: FontStyle.italic, color: free ? Look.onSun : look.mute)),
        ],
        const SizedBox(height: 12),
        if (!free) ...[
          ProgressBar(value: served, color: jailColor),
          const SizedBox(height: 6),
          Text('Free in ${waitLeft(release.difference(now))}', style: TextStyle(fontSize: 13, color: look.mute)),
        ] else ...[
          const Text('Time’s up. Do you still want it?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Look.onSun)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.income, foregroundColor: Colors.white),
                onPressed: onLetGo,
                icon: const Icon(Icons.lock_open),
                label: const Text('Let it go'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Look.onSun, side: const BorderSide(color: Look.onSun)),
                onPressed: onBought,
                child: const Text('I’ll buy it'),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}

/// Locks something up: what, how much, how long, and why.
class _JailSheet extends StatefulWidget {
  const _JailSheet();

  @override
  State<_JailSheet> createState() => _JailSheetState();
}

class _JailSheetState extends State<_JailSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _amount = TextEditingController(), _note = TextEditingController();
  int _hours = 24;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.services.impulse!.jail({'name': _name.text, 'amount': parseAmount(_amount), 'hours': _hours, 'note': _note.text});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        context.showSnack(e.toString(), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hourly = hourlyPayOf(context);
    final hours = context.watch<UiPrefs?>()?.workHours ?? 48;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Lock it up', style: figure(26, color: Theme.of(context).colorScheme.onSurface)),
          const SizedBox(height: 6),
          const Text('Don’t buy it yet. Let it wait, then decide with a clear head.'),
          const SizedBox(height: 18),
          TextInput(controller: _name, label: 'What do you want to buy?', required: true, textCapitalization: TextCapitalization.sentences),
          AmountField(controller: _amount, label: 'Price', prefix: state.money.symbol),
          if (hourly != null)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _amount,
              builder: (_, v, _) {
                final a = double.tryParse(v.text.trim()) ?? 0;
                return a <= 0
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Text('That is ${workTime(a, hourly, hoursPerWeek: hours)} of your work.', style: const TextStyle(fontWeight: FontWeight.w600)),
                      );
              },
            ),
          const Text('Wait for', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final (h, label) in jailWaits)
              ChoiceChip(label: Text(label), selected: _hours == h, onSelected: (_) => setState(() => _hours = h)),
          ]),
          const SizedBox(height: 14),
          TextInput(controller: _note, label: 'Why do you want it? (optional)', textCapitalization: TextCapitalization.sentences),
          SaveButton(busy: _busy, label: 'Put it in jail', onPressed: _save),
        ]),
      ),
    );
  }
}

/// Home's door to the jail: money kept, and what is waiting.
/// Asks what to put in jail (after the free limit check). True when added.
Future<bool> addToJail(BuildContext context, Json summary) async {
  if (!await checkFreeLimit(context, current: toInt(summary['jailed']), limit: FreeLimits.jailed, what: 'things in Impulse Jail at a time')) return false;
  if (!context.mounted) return false;
  final added = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _JailSheet(),
  );
  if (added == true) dataVersion.value++;
  return added == true;
}

/// Bought it or let it go, with a short note and Undo. Used by the Jail
/// screen, the Home card and the buttons on a Jail notification.
Future<void> decideJailItem(BuildContext context, Json item, {required bool bought, VoidCallback? onChanged}) async {
  final jail = context.read<Services>().impulse!;
  final state = context.read<AppState>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await jail.decide(item['id'] as String, bought: bought);
  } catch (e) {
    if (context.mounted) context.showSnack(e.toString(), error: true);
    return;
  }
  dataVersion.value++;
  onChanged?.call();
  final amount = state.money.format(item['amount'], hidden: state.hideAmounts);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: const Duration(seconds: 4),
      content: Text(bought ? 'Marked as bought. Enjoy it!' : 'Let go! $amount stays with you.'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          await jail.undo(item['id'] as String);
          dataVersion.value++;
          onChanged?.call();
        },
      ),
    ));
}

class JailCard extends StatelessWidget {
  const JailCard({super.key, required this.summary, this.items = const [], this.onReturn});
  final Json summary;

  /// Things still waiting, soonest free first (for the buttons on Home).
  final List<Json> items;
  final VoidCallback? onReturn;

  void _open(BuildContext context) => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImpulseJailScreen())).then((_) => onReturn?.call());

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    String c(double v) => state.money.compact(v, hidden: state.hideAmounts);
    final kept = toDouble(summary['kept']);
    final waiting = items.where((i) => i['status'] == 'JAILED').toList();
    final ready = waiting.where((i) => i['free'] == true).firstOrNull;
    final next = ready ?? waiting.firstOrNull;
    final note = ready != null
        ? 'Time’s up. Still want it?'
        : waiting.isNotEmpty
            ? '${waiting.length} waiting${kept > 0 ? ' · ${c(kept)} kept so far' : ''}'
            : kept > 0
                ? '${c(kept)} kept by letting go'
                : 'Want something? Make it wait a day before you buy.';
    return Block(
      color: jailColor,
      label: 'Impulse Jail. $note',
      onTap: () => _open(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: _jailSoft, borderRadius: BorderRadius.circular(14)),
            child: const Center(child: _Bars(size: 30, color: _jailMute)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Impulse Jail', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
              Text(note, style: TextStyle(color: ready != null ? Look.sun : _jailMute, fontSize: 14, fontWeight: ready != null ? FontWeight.w700 : null)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: Colors.white),
        ]),
        if (next != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: _jailSoft, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${next['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700))),
                Text(state.money.format(next['amount'], hidden: state.hideAmounts), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 4),
              if (ready == null) ...[
                Text(_timeLeft(next), style: const TextStyle(color: _jailMute, fontSize: 13)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(minHeight: 6, value: _served(next), color: Look.sun, backgroundColor: jailColor),
                ),
              ] else
                const Text('You waited. If you still want it, buy it. If not, keep the money.', style: TextStyle(color: _jailMute, fontSize: 13, height: 1.3)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Look.sun, foregroundColor: Look.onSun),
                    onPressed: () => decideJailItem(context, next, bought: false, onChanged: onReturn),
                    child: const Text('Let it go'),
                  ),
                ),
                if (ready != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: _jailMute)),
                      onPressed: () => decideJailItem(context, next, bought: true, onChanged: onReturn),
                      child: const Text('Buy it'),
                    ),
                  ),
                ],
              ]),
            ]),
          ),
        ] else ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Look.sun),
              onPressed: () async {
                if (await addToJail(context, summary)) onReturn?.call();
              },
              icon: const Icon(Icons.add),
              label: const Text('Put something in jail'),
            ),
          ),
        ],
      ]),
    );
  }

  static double _served(Json i) {
    final start = i['jailed_at'] as DateTime, end = i['release_at'] as DateTime;
    final total = end.difference(start).inMinutes;
    return total <= 0 ? 1 : (DateTime.now().difference(start).inMinutes / total).clamp(0, 1).toDouble();
  }

  static String _timeLeft(Json i) {
    final left = (i['release_at'] as DateTime).difference(DateTime.now());
    if (left.inHours >= 48) return 'Free in ${(left.inHours / 24).round()} days. Most urges fade before then.';
    if (left.inHours >= 1) return 'Free in ${left.inHours} hour${left.inHours == 1 ? '' : 's'}';
    return 'Free in a few minutes';
  }
}
