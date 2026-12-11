import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/heatmap.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../widgets/common.dart';
import '../widgets/heat_grid.dart';
import '../widgets/pieces.dart';
import 'home_hero.dart' show monthlyLimit;

/// What the user means to spend in a day, from their monthly limit.
double? dailyShareOf(double? monthlyLimit) => monthlyLimit == null || monthlyLimit <= 0 ? null : monthlyLimit * 12 / 365;

/// Months a free user can look back on (this one included).
const freeHeatMonths = 3;

/// Every day coloured by how much went out: the month to step through, and
/// (Pro) the whole year at a glance.
class HeatmapScreen extends StatefulWidget {
  const HeatmapScreen({super.key, this.today});

  /// Tests only.
  final DateTime? today;

  @override
  State<HeatmapScreen> createState() => _HeatmapScreenState();
}

class _HeatmapScreenState extends State<HeatmapScreen> {
  late final DateTime _today = dayOf(widget.today ?? DateTime.now());
  late DateTime _month = DateTime(_today.year, _today.month);
  late DateTime _selected = _today;
  bool? _loadedPro;
  late Future<List<Json>> _expenses;

  DateTime get _earliest => context.isProNow
      ? DateTime(_today.year, _today.month, _today.day - 53 * 7)
      : DateTime(_today.year, _today.month - (freeHeatMonths - 1));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pro = context.isPro;
    if (_loadedPro != pro) {
      _loadedPro = pro;
      _expenses = context.services.transactions.list(start: _earliest, end: _today, type: 'EXPENSE', limit: 100000);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.isPro;
    return Scaffold(
      appBar: AppBar(title: const Text('Spending calendar')),
      body: FutureBuilder<List<Json>>(
        future: _expenses,
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(message: 'Could not read your payments.', onRetry: () => setState(() => _loadedPro = null));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final expenses = snap.data!;
          if (expenses.isEmpty) {
            return const EmptyState(
              icon: Icons.calendar_month_outlined,
              title: 'Nothing to colour in yet',
              message: 'Once payments come in from your bank SMS or you add them, every day here turns green, yellow, orange or red.',
            );
          }
          final first = expenses.map((t) => toDate(t['date'])).whereType<DateTime>().reduce((a, b) => a.isBefore(b) ? a : b);
          final from = first.isBefore(_earliest) ? _earliest : first;
          final cal = SpendCalendar(from: from, today: _today, expenses: expenses, dailyShare: dailyShareOf(monthlyLimit(context)));
          return _Body(
            calendar: cal,
            expenses: expenses,
            pro: pro,
            month: _month,
            selected: _selected,
            firstMonth: DateTime(_earliest.year, _earliest.month),
            onMonth: (m) => setState(() => _month = m),
            onSelect: (d) => setState(() {
              _selected = d;
              _month = DateTime(d.year, d.month);
            }),
          );
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.calendar,
    required this.expenses,
    required this.pro,
    required this.month,
    required this.selected,
    required this.firstMonth,
    required this.onMonth,
    required this.onSelect,
  });
  final SpendCalendar calendar;
  final List<Json> expenses;
  final bool pro;
  final DateTime month, selected, firstMonth;
  final ValueChanged<DateTime> onMonth, onSelect;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    String m(double v) => state.money.format(v, hidden: state.hideAmounts);
    final thisMonth = DateTime(calendar.today.year, calendar.today.month);
    final best = calendar.bestRun;
    final run = calendar.currentRun;
    final weekdays = calendar.weekdayAverages;
    final topDay = weekdays.indexOf(weekdays.reduce(math.max));
    const names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final dayPayments = expenses.where((t) {
      final d = toDate(t['date']);
      return d != null && dayOf(d) == dayOf(selected);
    }).toList()
      ..sort((a, b) => toDouble(b['amount']).compareTo(toDouble(a['amount'])));
    final heat = calendar.heatOf(selected);

    Widget stat(String value, String label, Color bg, Color fg) => Expanded(
          child: Block(
            color: bg,
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: figure(28, color: fg)),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 13, color: fg, height: 1.25)),
            ]),
          ),
        );

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          stat('${calendar.noSpendDays}', 'no-spend days${pro ? ' this year' : ''}', heatNone, Colors.white),
          const SizedBox(width: 10),
          stat('${best.length}', 'longest run of no-spend days', look.card, look.ink),
          const SizedBox(width: 10),
          stat('$run', run == 1 ? 'no-spend day up to yesterday' : 'no-spend days in a row now', look.card, look.ink),
        ]),
      ),
      const SectionHeader('The year'),
      if (pro)
        Block(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            YearHeat(calendar: calendar, selected: selected, onTap: onSelect),
            const SizedBox(height: 12),
            const HeatLegend(),
          ]),
        )
      else
        Block(
          onTap: () => openUpgrade(context, reason: 'The full-year calendar is in Finverse Pro.'),
          child: Row(children: [
            CircleAvatar(radius: 22, backgroundColor: look.track, child: Icon(Icons.grid_view_rounded, color: look.navOn)),
            const SizedBox(width: 14),
            const Expanded(child: Text('See all 365 days in one picture', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            const ProBadge(),
          ]),
        ),
      SectionHeader('Month by month'),
      Block(
        child: Column(children: [
          Row(children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: month.isAfter(firstMonth) ? () => onMonth(DateTime(month.year, month.month - 1)) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(child: Text(DateFormat('MMMM y').format(month), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            IconButton(
              tooltip: 'Next month',
              onPressed: month.isBefore(thisMonth) ? () => onMonth(DateTime(month.year, month.month + 1)) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ]),
          const SizedBox(height: 8),
          MonthHeat(calendar: calendar, month: month, selected: selected, onTap: onSelect),
          const SizedBox(height: 14),
          const Align(alignment: Alignment.centerLeft, child: HeatLegend()),
        ]),
      ),
      const SizedBox(height: 12),
      Block(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(color: heatColor(heat, look), borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 8),
            Expanded(child: Text(DateFormat('EEEE, d MMMM').format(selected), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            Text(dayPayments.isEmpty ? '' : m(calendar.spentOn(selected)), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 6),
          if (dayPayments.isEmpty)
            Text(heat == Heat.empty ? 'No records from this day.' : (dayOf(selected) == calendar.today ? 'Nothing spent so far today.' : 'No-spend day. Nice!'),
                style: TextStyle(color: look.mute))
          else
            for (final t in dayPayments.take(6))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  Expanded(
                    child: Text((t['merchant'] ?? t['description'] ?? t['category_name'] ?? 'Payment').toString(),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                  ),
                  const SizedBox(width: 8),
                  Text(m(toDouble(t['amount'])), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ]),
              ),
          if (dayPayments.length > 6) Padding(padding: const EdgeInsets.only(top: 6), child: Text('and ${dayPayments.length - 6} more', style: TextStyle(color: look.mute))),
        ]),
      ),
      if (calendar.total > 0) ...[
        const SectionHeader('Your costliest weekday'),
        Block(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${names[topDay]}s: about ${m(weekdays[topDay])} on average', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            SizedBox(
              height: 90,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Flexible(
                          child: FractionallySizedBox(
                            heightFactor: weekdays[topDay] <= 0 ? 0.02 : math.max(0.02, weekdays[i] / weekdays[topDay]),
                            child: Container(decoration: BoxDecoration(color: i == topDay ? heatHigh : look.barPast, borderRadius: BorderRadius.circular(6))),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(names[i].substring(0, 1), style: TextStyle(fontSize: 12, color: look.mute)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ],
      if (!pro) ...[
        const SizedBox(height: 12),
        Text('The free version shows the last $freeHeatMonths months.', textAlign: TextAlign.center, style: TextStyle(color: look.mute, fontSize: 13)),
      ],
    ]);
  }
}

/// Home's small calendar of this month. Tapping opens the full calendar.
class SpendCalendarCard extends StatelessWidget {
  const SpendCalendarCard({super.key, required this.expenses, required this.now, this.onReturn});
  final List<Json> expenses;
  final DateTime now;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final cal = SpendCalendar(from: DateTime(now.year, now.month), today: now, expenses: expenses, dailyShare: dailyShareOf(monthlyLimit(context)));
    final run = cal.currentRun;
    // The costliest day so far, so the card says something plain.
    final byDay = <int, double>{};
    for (final t in expenses) {
      final d = toDate(t['date']);
      if (d == null || d.year != now.year || d.month != now.month) continue;
      byDay[d.day] = (byDay[d.day] ?? 0) + toDouble(t['amount']);
    }
    final top = byDay.isEmpty ? null : byDay.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final state = context.watch<AppState>();
    final costliest = top == null
        ? null
        : 'Most spent on ${DateFormat('EEE d MMM').format(DateTime(now.year, now.month, top.key))}: ${state.money.compact(top.value, hidden: state.hideAmounts)}.';
    final note = [
      ?costliest,
      run >= 2 ? '$run no-spend days in a row. Keep it green!' : '${cal.noSpendDays} green day${cal.noSpendDays == 1 ? '' : 's'} so far.',
    ].join(' ');
    return Block(
      label: 'Spending calendar. $note',
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HeatmapScreen())).then((_) => onReturn?.call()),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(DateFormat('MMMM').format(now), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          Icon(Icons.chevron_right, color: look.mute),
        ]),
        const SizedBox(height: 10),
        MonthHeat(calendar: cal, month: now, numbers: true, gap: 5),
        const SizedBox(height: 12),
        Text(note, style: TextStyle(fontSize: 13, color: look.mute)),
      ]),
    );
  }
}
