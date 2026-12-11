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
double? monthlyLimit(BuildContext context) => limitFrom(context.watch<UiPrefs?>(), context.watch<AppState>().user);

/// Top of Home: what is safe to spend today, and the month as bars to drag
/// along.
class SpendHero extends StatefulWidget {
  const SpendHero({super.key, required this.pace, required this.expenses, required this.stories, this.onReturn, this.income = 0, this.expectedIncome = false});
  final MonthPace pace;

  /// Money that came in this month; with [expectedIncome], the monthly
  /// income from the profile because nothing has come in yet.
  final double income;
  final bool expectedIncome;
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
      (final l?, final s?) => ('Safe to spend today', s, 'Spend up to this today and you stay inside your limit. ${m(l)} left until $lastDay.', Look.sun),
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
        if (widget.income > 0 || pace.spent > 0) ...[
          const SizedBox(height: 16),
          MonthLine(income: widget.income, expected: widget.expectedIncome, spent: pace.spent),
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
          Pressable(onTap: () => showLimitSheet(context, pace), label: 'Budget health. Tap to see how it is worked out', child: BudgetHp(pace: pace, refill: DateTime(now.year, now.month + 1))),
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

/// The month in one line: what came in, what went out, what is left.
class MonthLine extends StatelessWidget {
  const MonthLine({super.key, required this.income, required this.spent, this.expected = false});
  final double income, spent;
  final bool expected;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    String c(double v) => state.money.compact(v, hidden: state.hideAmounts);
    final left = income - spent;
    Widget part(String label, String value, Color color) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.heroMute, fontSize: 12.5)),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: figure(20, color: color))),
          ]),
        );
    Widget arrow() => Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward, size: 16, color: look.heroMute));
    return Semantics(
      label: income > 0
          ? '${expected ? 'Expected income' : 'Came in this month'} ${c(income)}, spent ${c(spent)}, ${left >= 0 ? 'left ${c(left)}' : 'over by ${c(-left)}'}'
          : 'Spent this month ${c(spent)}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: look.heroSoft, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          if (income > 0) ...[
            part(expected ? 'Salary (expected)' : 'Came in', c(income), Colors.white),
            arrow(),
          ],
          part('Spent', c(spent), Look.coral),
          if (income > 0) ...[
            arrow(),
            part(left >= 0 ? 'Left' : 'Over by', c(left.abs()), left >= 0 ? hpGreen : Look.coral),
          ],
        ]),
      ),
    );
  }
}

const hpGreen = Color(0xFF5EE08F);

/// How much of the month's limit is left, as a health bar: it drops as you
/// spend (bills still to come are taken off already) and is full again on
/// the 1st.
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
    String m(double v) => state.money.format(v, hidden: state.hideAmounts);
    final left = pace.left ?? 0, limit = pace.limit ?? 0;
    final String note = hp == 0
        ? 'Limit used up. Full again on $day'
        : '${m(left)} of ${m(limit)} left${hp <= 20 ? ' · go easy' : ''}';
    final String small = hp == 0
        ? 'Spending from here goes over your monthly limit'
        : [
            if (pace.billsDue > 0) 'Bills still to come are already taken off',
            'Full again on $day',
          ].join(' · ');
    return Semantics(
      label: 'Budget health: $hp percent of your monthly limit left. $note. $small',
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(hp == 0 ? Icons.heart_broken : Icons.favorite, size: 18, color: color),
          const SizedBox(width: 6),
          const Text('Budget health', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(note,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: hp <= 20 ? color : Colors.white, fontSize: 13, fontWeight: hp <= 20 ? FontWeight.w700 : FontWeight.w500)),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TweenAnimationBuilder<double>(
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
          ),
          const SizedBox(width: 10),
          Text('$hp%', style: figure(18, color: color)),
        ]),
        const SizedBox(height: 6),
        Text(small, maxLines: 2, style: TextStyle(color: look.heroMute, fontSize: 12)),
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
  late final TextEditingController _limit = TextEditingController(text: context.read<UiPrefs?>()?.spendLimit?.toStringAsFixed(0) ?? '');
  final _form = GlobalKey<FormState>();

  /// 'save' (income − savings), 'full' (all income) or 'own' (typed amount).
  late String _mode = context.read<UiPrefs?>()?.spendLimit != null || _income <= 0
      ? 'own'
      : (context.read<UiPrefs?>()?.keepSavingsAside == false ? 'full' : 'save');

  double get _income => toDouble(context.read<AppState>().user?['monthly_income']);

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_mode == 'own' && !_form.currentState!.validate()) return;
    final prefs = context.read<UiPrefs?>();
    try {
      if (_mode == 'own') {
        await prefs?.setSpendLimit(parseAmount(_limit));
      } else {
        await prefs?.setSpendLimit(null);
        await prefs?.setKeepSavingsAside(_mode == 'save');
      }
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
    final look = Look.of(context);
    final pace = widget.pace;
    String m(double v) => state.money.format(v, hidden: state.hideAmounts);
    final income = toDouble(state.user?['monthly_income']);
    final rate = toDouble(state.user?['target_savings_rate']).clamp(0, 90).toDouble();
    final saving = income * rate / 100;
    Widget row(String label, String value, {bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontWeight: strong ? FontWeight.w700 : null))),
            Text(value, style: TextStyle(fontWeight: strong ? FontWeight.w700 : FontWeight.w600)),
          ]),
        );
    Widget choice(String value, String title, String amount, String note) => RadioListTile<String>(
          value: value,
          contentPadding: EdgeInsets.zero,
          title: Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
            Text(amount, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          subtitle: Text(note, style: TextStyle(color: look.mute, height: 1.3)),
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
                if (pace.hp != null) ...[
                  const Divider(),
                  row('Budget health', '${pace.hp}% left'),
                  Text('The health bar on Home is this “left” amount as a share of your limit. It drops as you spend and is full again on the 1st.',
                      style: TextStyle(fontSize: 13, color: look.mute, height: 1.3)),
                ],
              ]),
            ),
          const SizedBox(height: 18),
          Text('Your monthly limit', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          RadioGroup<String>(
            groupValue: _mode,
            onChanged: (v) => setState(() => _mode = v ?? _mode),
            child: Column(children: [
              if (income > 0) ...[
                choice('save', 'Income minus savings', m(income - saving),
                    '${m(income)} income − ${rate.round()}% savings (${m(saving)}). Pick this when you move your savings yourself, outside your bills.'),
                choice('full', 'My full income', m(income),
                    'Pick this when your savings already go out as bills, like a gold chit, RD or SIP. Those bills are inside the limit, so the savings are not kept aside twice. Whatever is left at month end is extra savings.'),
              ],
              choice('own', 'My own amount', '', income > 0 ? 'Type any amount you like.' : 'Add your monthly income in Profile to get a suggestion.'),
            ]),
          ),
          if (_mode == 'own') AmountField(controller: _limit, label: 'Monthly limit', prefix: state.money.symbol),
          if (context.watch<UiPrefs?>() case final prefs?)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.favorite_outline),
              title: const Text('Show budget health bar'),
              subtitle: const Text('A bar on Home showing how much of this month’s limit is left. It drops as you spend and is full again on the 1st.'),
              value: prefs.hpLook,
              onChanged: prefs.setHpLook,
            ),
          SaveButton(busy: false, label: 'Save limit', onPressed: _save),
        ]),
      ),
    );
  }
}
