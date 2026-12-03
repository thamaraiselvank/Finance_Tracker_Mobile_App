/// The spending calendar: each day coloured by how much went out.
/// Green is a no-spend day, then light, orange and red as spending grows.
/// Plain sums on the user's own payments: no AI.
library;

import 'format.dart';
import 'month_math.dart' show Entry;

/// How a day looks on the calendar.
enum Heat {
  /// Before the first record: nothing to say.
  empty,

  /// Still to come.
  future,

  /// Nothing spent.
  none,
  low,
  mid,
  high,
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole days from [a] to [b] (time of day and clock changes ignored).
int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

class SpendCalendar {
  /// [from] is the first day that counts (days before it are [Heat.empty]),
  /// [today] the last day with data. [dailyShare] is what the user means to
  /// spend in a day (their monthly limit spread over the month); without
  /// it, the user's own usual day is the yardstick.
  SpendCalendar({required DateTime from, required DateTime today, required List<Entry> expenses, double? dailyShare})
      : from = dayOf(from),
        today = dayOf(today) {
    for (final t in expenses) {
      final d = toDate(t['date']);
      if (d == null) continue;
      final day = dayOf(d);
      if (day.isBefore(this.from) || day.isAfter(this.today)) continue;
      _byDay[day] = (_byDay[day] ?? 0) + toDouble(t['amount']);
    }
    final spending = _byDay.values.where((v) => v > 0).toList()..sort();
    if (dailyShare != null && dailyShare > 0) {
      low = dailyShare;
      high = dailyShare * 2;
    } else {
      final usual = spending.isEmpty ? 0.0 : spending[spending.length ~/ 2];
      low = usual;
      high = usual * 3;
    }
  }

  final DateTime from, today;
  final _byDay = <DateTime, double>{};

  /// Up to [low] is a light day, up to [high] a busy one, above it heavy.
  late final double low, high;

  double spentOn(DateTime day) => _byDay[dayOf(day)] ?? 0;

  Heat heatOf(DateTime day) {
    final d = dayOf(day);
    if (d.isAfter(today)) return Heat.future;
    if (d.isBefore(from)) return Heat.empty;
    final v = spentOn(d);
    if (v <= 0) return Heat.none;
    if (v <= low) return Heat.low;
    return v <= high ? Heat.mid : Heat.high;
  }

  /// Days that count, oldest first. Today is still going, so it is left out
  /// unless [withToday].
  Iterable<DateTime> days({bool withToday = false}) sync* {
    final last = withToday ? today : today.subtract(const Duration(days: 1));
    for (var d = from; !d.isAfter(last); d = DateTime(d.year, d.month, d.day + 1)) {
      yield d;
    }
  }

  /// Finished days with nothing spent.
  int get noSpendDays => days().where((d) => spentOn(d) <= 0).length;

  /// The longest run of no-spend days: its last day and length.
  ({DateTime? end, int length}) get bestRun {
    var best = (end: null as DateTime?, length: 0);
    var run = 0;
    for (final d in days()) {
      run = spentOn(d) <= 0 ? run + 1 : 0;
      if (run > best.length) best = (end: d, length: run);
    }
    return best;
  }

  /// No-spend days in a row up to yesterday.
  int get currentRun {
    var run = 0;
    for (var d = today.subtract(const Duration(days: 1)); !d.isBefore(from) && spentOn(d) <= 0; d = DateTime(d.year, d.month, d.day - 1)) {
      run++;
    }
    return run;
  }

  /// The day the most went out.
  ({DateTime day, double amount})? get busiest {
    if (_byDay.isEmpty) return null;
    final top = _byDay.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return top.value <= 0 ? null : (day: top.key, amount: top.value);
  }

  double get total => _byDay.values.fold(0, (a, b) => a + b);

  /// Average spent on each weekday (index 0 is Monday), over the days that
  /// count, today included.
  List<double> get weekdayAverages {
    final sums = List<double>.filled(7, 0), counts = List<int>.filled(7, 0);
    for (final d in days(withToday: true)) {
      sums[d.weekday - 1] += spentOn(d);
      counts[d.weekday - 1]++;
    }
    return [for (var i = 0; i < 7; i++) counts[i] == 0 ? 0 : sums[i] / counts[i]];
  }
}
