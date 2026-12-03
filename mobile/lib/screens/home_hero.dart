import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/month_math.dart';
import '../core/theme.dart';
import '../core/ui_prefs.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import '../widgets/top_actions.dart';
import 'story_screen.dart';

/// The user's monthly limit: their own choice, else what their income and
/// savings target leave.
double? monthlyLimit(BuildContext context) {
  final state = context.watch<AppState>();
  return context.watch<UiPrefs?>()?.spendLimit ??
      suggestedLimit(monthlyIncome: toDouble(state.user?['monthly_income']), targetSavingsRate: toDouble(state.user?['target_savings_rate']));
}

/// Top of Home: what is safe to spend today, and the month as bars to drag
/// along.
class SpendHero extends StatefulWidget {
  const SpendHero({super.key, required this.pace, required this.expenses, required this.stories, this.onReturn});
  final MonthPace pace;
  final List<Map<String, dynamic>> expenses;

  final List<Story> stories;
  final VoidCallback? onReturn;

  @override
  State<SpendHero> createState() => _SpendHeroState();
}

class _SpendHeroState extends State<SpendHero> {
  /// Chosen day (0-based); null follows today.
  int? _picked;

  String _greeting(DateTime now) => now.hour < 12 ? 'Good morning' : (now.hour < 17 ? 'Good afternoon' : 'Good evening');

  /// The category that took most on a day.
  String? _mostly(int day) {
    final totals = <String, double>{};
    for (final t in widget.expenses) {
      if (toDate(t['date'])?.day != day) continue;
      final name = (t['category_name'] ?? t['description'] ?? '').toString();
      totals[name] = (totals[name] ?? 0) + toDouble(t['amount']);
    }
    if (totals.isEmpty) return null;
    return totals.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final pace = widget.pace;
    final streak = context.watch<UiPrefs?>()?.streak ?? 1;
    final now = DateTime.now();
    String m(double v) => state.money.format(v, hidden: state.hideAmounts);

    final perDay = math.max(0.0, pace.perDay ?? 0);
    final selected = (_picked ?? pace.today - 1).clamp(0, pace.days.length - 1);
    // One big bill (rent) must not flatten every other day.
    final sorted = pace.days.take(pace.today).where((v) => v > 0).toList()..sort();
    final usual = sorted.isEmpty ? 0.0 : sorted[sorted.length ~/ 2];
    final cap = math.max(usual > 0 ? usual * 2.6 : perDay * 1.5, 1.0);
    final heights = [for (var i = 0; i < pace.days.length; i++) math.min(1.0, (i < pace.today ? pace.days[i] : perDay) / cap)];
    final high = usual * 1.8;
    final colors = [
      for (var i = 0; i < pace.days.length; i++) i >= pace.today ? look.barFuture : (pace.days[i] > high && high > 0 ? Look.coral : look.barPast),
    ];

    final left = pace.left, safe = pace.safeToday;
    final lastDay = DateFormat('d MMMM').format(DateTime(now.year, now.month + 1, 0));
    final (String label, double number, String note, Color color) = switch ((left, safe)) {
      (null, _) || (_, null) => ('Spent this month', pace.spent, 'Set a monthly limit to see what is safe to spend', Colors.white),
      (final l?, _) when l < 0 => ('Over this month’s limit by', -l, pace.billsDue > 0 ? 'Counting ${m(pace.billsDue)} of bills still to come' : 'Every no-spend day now helps', Look.coral),
      (final l?, final s?) when s < 0 => ('Over today’s share by', -s, '${m(l)} left until $lastDay', Look.coral),
      (final l?, final s?) => ('Safe to spend today', s, '${m(l)} left until $lastDay', Look.sun),
    };

    final day = DateTime(now.year, now.month, selected + 1);
    final past = selected < pace.today;
    final value = pace.days[selected];
    final mostly = past ? _mostly(selected + 1) : null;
    final dayName = selected == pace.today - 1 ? 'Today so far' : DateFormat('EEE, d MMM').format(day);
    final dayNote = past
        ? (value == 0 ? (selected == pace.today - 1 ? 'Nothing spent yet' : 'No-spend day') : [m(value), ?mostly].join(' · '))
        : (pace.limit == null ? 'Still to come' : 'About ${m(perDay)} to spend');

    return HeroTop(
      color: look.hero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(DateFormat('EEE, d MMM').format(now), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.heroMute, fontSize: 13))),
                if (streak >= 2) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.local_fire_department, size: 15, color: Look.sun),
                  Flexible(child: Text('$streak days', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Look.sun, fontSize: 13, fontWeight: FontWeight.w700))),
                ],
              ]),
              Text('${_greeting(now)}, ${state.displayName.split(' ').first}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(width: 8),
          const TopActions(onColour: true),
        ]),
        if (widget.stories.isNotEmpty) ...[
          const SizedBox(height: 16),
          StoryRow(stories: widget.stories, onReturn: widget.onReturn),
        ],
        const SizedBox(height: 14),
        Pressable(
          onTap: () => showLimitSheet(context, pace),
          label: '$label ${m(number)}. $note. Tap to see how this is worked out',
          child: ExcludeSemantics(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: TextStyle(color: look.heroMute, fontSize: 15)),
                const SizedBox(width: 6),
                Icon(Icons.info_outline, size: 16, color: look.heroMute),
              ]),
              SizedBox(
                width: double.infinity,
                height: 74,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: CountUp(value: number, text: m, style: figure(66, color: color)),
                ),
              ),
              Text(note, style: const TextStyle(color: Colors.white, fontSize: 14)),
            ]),
          ),
        ),
        if (pace.limit != null && (context.watch<UiPrefs?>()?.hpLook ?? false)) ...[
          const SizedBox(height: 14),
          BudgetHp(pace: pace, refill: DateTime(now.year, now.month + 1)),
        ],
        const SizedBox(height: 14),
        ScrubBars(heights: heights, colors: colors, selected: selected, onSelect: (i) => setState(() => _picked = i), semantics: '$dayName, $dayNote'),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(color: look.heroSoft, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Text(dayName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
            const SizedBox(width: 10),
            Expanded(child: Text(dayNote, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: const TextStyle(color: Colors.white, fontSize: 14))),
          ]),
        ),
      ]),
    );
  }
}

const hpGreen = Color(0xFF5EE08F);

/// The month's limit as a game health bar: spending takes HP away, the
/// next month fills it up again.
class BudgetHp extends StatelessWidget {
  const BudgetHp({super.key, required this.pace, required this.refill, this.segments = 20});
  final MonthPace pace;
  final DateTime refill;
  final int segments;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final hp = pace.hp ?? 0;
    final color = hp > 50 ? hpGreen : (hp > 20 ? Look.sun : Look.coral);
    final day = DateFormat('d MMM').format(refill);
    final hit = pace.spentToday;
    final String note = hp == 0
        ? 'K.O. HP refills on $day'
        : hp <= 20
            ? 'Low HP! Go easy until $day'
            : hit > 0
                ? '−${state.money.format(hit, hidden: state.hideAmounts)} today'
                : 'Refills on $day';
    return Semantics(
      label: 'Budget HP $hp out of 100. $note',
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(hp == 0 ? Icons.heart_broken : Icons.favorite, size: 18, color: color),
          const SizedBox(width: 6),
          Text('HP', style: TextStyle(color: look.heroMute, fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1)),
          const SizedBox(width: 6),
          Text('$hp', style: figure(18, color: color)),
          Text(' / 100', style: TextStyle(color: look.heroMute, fontSize: 13)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(note,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: hp <= 20 ? color : Colors.white, fontSize: 13, fontWeight: hp <= 20 ? FontWeight.w700 : FontWeight.w500)),
          ),
        ]),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: hp / 100),
          duration: Duration(milliseconds: reduceMotion(context) ? 0 : 900),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => Row(children: [
            for (var i = 0; i < segments; i++)
              Expanded(
                child: Container(
                  height: 12,
                  margin: EdgeInsets.only(right: i == segments - 1 ? 0 : 3),
                  decoration: BoxDecoration(
                    color: (i + 0.5) / segments <= v ? color : look.heroSoft,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(i == 0 ? 6 : 2),
                      right: Radius.circular(i == segments - 1 ? 6 : 2),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// How "safe to spend" is worked out, and the monthly limit.
Future<void> showLimitSheet(BuildContext context, MonthPace pace) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _LimitSheet(pace: pace),
    );

class _LimitSheet extends StatefulWidget {
  const _LimitSheet({required this.pace});
  final MonthPace pace;

  @override
  State<_LimitSheet> createState() => _LimitSheetState();
}

class _LimitSheetState extends State<_LimitSheet> {
  late final TextEditingController _limit = TextEditingController(text: widget.pace.limit?.toStringAsFixed(0) ?? '');
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save(double? value) async {
    try {
      await context.read<UiPrefs?>()?.setSpendLimit(value);
    } catch (_) {
      if (mounted) context.showSnack('Could not save the limit. Please try again.', error: true);
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final pace = widget.pace;
    String m(double v) => state.money.format(v, hidden: state.hideAmounts);
    Widget row(String label, String value, {bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontWeight: strong ? FontWeight.w700 : null))),
            Text(value, style: TextStyle(fontWeight: strong ? FontWeight.w700 : FontWeight.w600)),
          ]),
        );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Safe to spend', style: figure(26, color: theme.colorScheme.onSurface)),
          const SizedBox(height: 8),
          if (pace.limit == null)
            const Text('Choose how much you want to spend in a month, with rent and bills included. Home then shows what is left for each day.')
          else
            Block(
              child: Column(children: [
                row('Monthly limit', m(pace.limit!)),
                row('Spent so far', '− ${m(pace.spent)}'),
                if (pace.billsDue > 0) row('Bills still to come', '− ${m(pace.billsDue)}'),
                const Divider(),
                row(pace.left! < 0 ? 'Over the limit by' : 'Left for ${pace.daysLeft} day${pace.daysLeft == 1 ? '' : 's'}', m(pace.left!.abs()), strong: true),
                if (pace.left! >= 0) row('Share for today', m(math.max(0, pace.perDay!))),
                if (pace.left! >= 0 && pace.spentToday > 0) row('Spent today', '− ${m(pace.spentToday)}'),
              ]),
            ),
          const SizedBox(height: 18),
          AmountField(controller: _limit, label: 'Monthly limit', prefix: state.money.symbol),
          if (context.watch<UiPrefs?>() case final prefs?)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.favorite_outline),
              title: const Text('Budget HP'),
              subtitle: const Text('Show the limit as a game health bar. Spending takes HP away; the 1st of the month fills it up.'),
              value: prefs.hpLook,
              onChanged: prefs.setHpLook,
            ),
          SaveButton(busy: false, label: 'Save limit', onPressed: () {
            if (_form.currentState!.validate()) _save(parseAmount(_limit));
          }),
          if (context.watch<UiPrefs?>()?.spendLimit != null && toDouble(state.user?['monthly_income']) > 0)
            TextButton(onPressed: () => _save(null), child: const Text('Use my income and savings target instead')),
        ]),
      ),
    );
  }
}
