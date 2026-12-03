/// Squares for the spending calendar: a month (Home and the calendar
/// screen) and a whole year, GitHub style.
library;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/heatmap.dart';
import '../core/theme.dart';

const heatNone = Color(0xFF2BB673);
const heatLow = Color(0xFFFFE08A);
const heatMid = Color(0xFFFFA94D);
const heatHigh = Color(0xFFE5484D);

Color heatColor(Heat h, Look look) => switch (h) {
      Heat.empty => look.track,
      Heat.future => Colors.transparent,
      Heat.none => heatNone,
      Heat.low => heatLow,
      Heat.mid => heatMid,
      Heat.high => heatHigh,
    };

Color _onHeat(Heat h, Look look) => switch (h) {
      Heat.none || Heat.high => Colors.white,
      Heat.low || Heat.mid => const Color(0xFF2B2000),
      _ => look.mute,
    };

String heatWords(Heat h) => switch (h) {
      Heat.empty => 'no records yet',
      Heat.future => 'still to come',
      Heat.none => 'no-spend day',
      Heat.low => 'light spending',
      Heat.mid => 'busy spending',
      Heat.high => 'heavy spending',
    };

/// One month as a calendar, Monday first.
class MonthHeat extends StatelessWidget {
  const MonthHeat({super.key, required this.calendar, required this.month, this.selected, this.onTap, this.numbers = true, this.gap = 6});
  final SpendCalendar calendar;
  final DateTime month;
  final DateTime? selected;
  final ValueChanged<DateTime>? onTap;
  final bool numbers;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final first = DateTime(month.year, month.month);
    final count = DateTime(month.year, month.month + 1, 0).day;
    final blanks = first.weekday - 1;
    final rows = ((blanks + count) / 7).ceil();
    return LayoutBuilder(builder: (context, box) {
      final size = ((box.maxWidth - gap * 6) / 7).clamp(8.0, 56.0);
      Widget cell(int i) {
        final n = i - blanks + 1;
        if (n < 1 || n > count) return SizedBox.square(dimension: size);
        final day = DateTime(month.year, month.month, n);
        final heat = calendar.heatOf(day);
        final isSelected = selected != null && dayOf(selected!) == day;
        final isToday = day == calendar.today;
        final square = Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: heatColor(heat, look),
            borderRadius: BorderRadius.circular(size / 4),
            border: isSelected
                ? Border.all(color: look.ink, width: 2.5)
                : (heat == Heat.future || isToday ? Border.all(color: look.mute.withValues(alpha: isToday ? 1 : 0.35), width: isToday ? 1.5 : 1) : null),
          ),
          child: numbers
              ? FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Text('$n', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _onHeat(heat, look))),
                  ),
                )
              : null,
        );
        return Semantics(
          button: onTap != null,
          label: '${DateFormat('d MMMM').format(day)}, ${heatWords(heat)}',
          excludeSemantics: true,
          child: onTap == null || heat == Heat.future ? square : GestureDetector(onTap: () => onTap!(day), child: square),
        );
      }

      return Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
            SizedBox(width: size, child: Text(d, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: look.mute, fontWeight: FontWeight.w600))),
        ]),
        SizedBox(height: gap),
        for (var r = 0; r < rows; r++)
          Padding(
            padding: EdgeInsets.only(bottom: r == rows - 1 ? 0 : gap),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var c = 0; c < 7; c++) cell(r * 7 + c)]),
          ),
      ]);
    });
  }
}

/// The last year in weeks (columns) and weekdays (rows), newest on the right.
class YearHeat extends StatelessWidget {
  const YearHeat({super.key, required this.calendar, this.selected, this.onTap, this.cell = 14, this.gap = 3});
  final SpendCalendar calendar;
  final DateTime? selected;
  final ValueChanged<DateTime>? onTap;
  final double cell, gap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final today = calendar.today;
    final lastMonday = today.subtract(Duration(days: today.weekday - 1));
    final start = DateTime(lastMonday.year, lastMonday.month, lastMonday.day - 52 * 7);
    final columns = <Widget>[];
    for (var w = 0; w <= 52; w++) {
      final monday = DateTime(start.year, start.month, start.day + w * 7);
      final days = [for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)];
      final firstOfMonth = days.where((d) => d.day == 1).firstOrNull;
      columns.add(Padding(
        padding: EdgeInsets.only(right: w == 52 ? 0 : gap),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: cell,
            height: 16,
            child: firstOfMonth == null
                ? null
                : Text(DateFormat('MMM').format(firstOfMonth), softWrap: false, overflow: TextOverflow.visible, style: TextStyle(fontSize: 11, color: look.mute)),
          ),
          for (final d in days)
            Padding(
              padding: EdgeInsets.only(top: gap),
              child: GestureDetector(
                onTap: onTap == null || d.isAfter(today) ? null : () => onTap!(d),
                child: Container(
                  width: cell,
                  height: cell,
                  decoration: BoxDecoration(
                    color: d.isAfter(today) ? Colors.transparent : heatColor(calendar.heatOf(d), look),
                    borderRadius: BorderRadius.circular(3),
                    border: selected != null && dayOf(selected!) == d ? Border.all(color: look.ink, width: 2) : null,
                  ),
                ),
              ),
            ),
        ]),
      ));
    }
    return Semantics(
      label: 'A year of spending, one square a day. ${calendar.noSpendDays} no-spend days.',
      child: SingleChildScrollView(scrollDirection: Axis.horizontal, reverse: true, child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: columns)),
    );
  }
}

/// What the colours mean.
class HeatLegend extends StatelessWidget {
  const HeatLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Wrap(spacing: 12, runSpacing: 6, children: [
      for (final h in const [Heat.none, Heat.low, Heat.mid, Heat.high])
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: heatColor(h, look), borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 5),
          Text(switch (h) { Heat.none => 'No spend', Heat.low => 'Light', Heat.mid => 'Busy', _ => 'Heavy' }, style: TextStyle(fontSize: 12, color: look.mute)),
        ]),
    ]);
  }
}
