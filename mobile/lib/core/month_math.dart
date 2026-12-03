/// The numbers behind Home's "safe to spend", the month story and the
/// monthly challenge. Plain sums on the user's own data: no AI.
library;

import 'dart:math' as math;

import 'format.dart';

typedef Entry = Map<String, dynamic>;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

String _name(Entry t) => t['category_name']?.toString() ?? 'Uncategorised';

/// Spending for each day of a month (index 0 is the 1st).
List<double> spendByDay(List<Entry> expenses, int year, int month) {
  final days = List<double>.filled(DateTime(year, month + 1, 0).day, 0);
  for (final t in expenses) {
    final d = toDate(t['date']);
    if (d == null || d.year != year || d.month != month) continue;
    days[d.day - 1] += toDouble(t['amount']);
  }
  return days;
}

/// This month against the user's limit.
class MonthPace {
  MonthPace({required this.today, required this.days, required this.limit, required this.billsDue});

  /// [limit] is what the user wants to spend this month, bills included
  /// (null when not known). [billsDue] are bills still to pay this month.
  factory MonthPace.of({required DateTime now, required List<Entry> expenses, required double? limit, required List<Entry> occurrences}) {
    final end = DateTime(now.year, now.month + 1, 0);
    var bills = 0.0;
    for (final o in occurrences) {
      if (o['flow_type'] == 'INCOME' || (o['status'] != 'upcoming' && o['status'] != 'overdue')) continue;
      final d = toDate(o['occurrence_date']);
      if (d == null || _day(d).isAfter(end)) continue;
      bills += toDouble(o['amount']);
    }
    return MonthPace(today: now.day, days: spendByDay(expenses, now.year, now.month), limit: limit != null && limit > 0 ? limit : null, billsDue: bills);
  }

  final int today;
  final List<double> days;
  final double? limit;
  final double billsDue;

  double get spent => days.fold(0, (a, b) => a + b);
  double get spentToday => days[today - 1];
  int get daysLeft => days.length - today + 1;

  /// Left of the limit after bills still to come. Negative when over.
  double? get left => limit == null ? null : limit! - spent - billsDue;

  /// An even share of what was left this morning, for each day from today.
  double? get perDay => limit == null ? null : (limit! - (spent - spentToday) - billsDue) / daysLeft;

  /// What can still be spent today. Never more than is left.
  double? get safeToday => limit == null ? null : math.min(perDay! - spentToday, left!);

  /// Budget HP: what is left of the limit after bills to come, out of 100.
  /// Null without a limit; 0 when over.
  int? get hp => left == null ? null : (left! / limit! * 100).clamp(0, 100).ceil();

  /// Days so far with nothing spent (today counts only once it is over).
  int get noSpendDays => days.take(today - 1).where((v) => v == 0).length;
}

/// The limit to use when the user has not set one: income less the share
/// they want to save.
double? suggestedLimit({required double monthlyIncome, required double targetSavingsRate}) {
  if (monthlyIncome <= 0) return null;
  final keep = targetSavingsRate.clamp(0, 90) / 100;
  return monthlyIncome * (1 - keep);
}

/// One finished month, for the story.
class MonthStory {
  MonthStory({required this.month, required List<Entry> transactions, required List<Entry> before}) {
    final expenses = [for (final t in transactions) if (t['type'] == 'EXPENSE') t];
    double sum(List<Entry> l, String type) => l.where((t) => t['type'] == type).fold(0, (s, t) => s + toDouble(t['amount']));
    income = sum(transactions, 'INCOME');
    spent = sum(transactions, 'EXPENSE');
    spentBefore = sum(before, 'EXPENSE');
    days = spendByDay(expenses, month.year, month.month);

    final cats = <String, (String?, double)>{};
    final payees = <String, (int, double)>{};
    for (final t in expenses) {
      final c = cats[_name(t)];
      cats[_name(t)] = (t['category_id']?.toString(), (c?.$2 ?? 0) + toDouble(t['amount']));
      final who = (t['merchant'] ?? t['description'])?.toString().trim() ?? '';
      if (who.isEmpty) continue;
      final p = payees[who];
      payees[who] = ((p?.$1 ?? 0) + 1, (p?.$2 ?? 0) + toDouble(t['amount']));
    }
    categories = [for (final e in cats.entries) (id: e.value.$1, name: e.key, amount: e.value.$2)]..sort((a, b) => b.amount.compareTo(a.amount));
    payments = expenses.length;
    final small = expenses.where((t) => toDouble(t['amount']) < smallPayment).toList();
    smallPayments = small.length;
    smallTotal = small.fold(0, (s, t) => s + toDouble(t['amount']));
    weekendSpent = expenses.where((t) => (toDate(t['date'])?.weekday ?? 1) >= DateTime.saturday).fold(0, (s, t) => s + toDouble(t['amount']));
    final big = [...expenses]..sort((a, b) => toDouble(b['amount']).compareTo(toDouble(a['amount'])));
    biggest = big.isEmpty ? null : (name: (big.first['merchant'] ?? big.first['description'])?.toString().trim() ?? 'One payment', amount: toDouble(big.first['amount']));
    final often = payees.entries.where((e) => e.value.$1 >= 3).toList()..sort((a, b) => b.value.$1.compareTo(a.value.$1));
    favourite = often.isEmpty ? null : (name: often.first.key, times: often.first.value.$1, amount: often.first.value.$2);
  }

  final DateTime month;
  late final double income, spent, spentBefore;
  late final List<double> days;
  late final List<({String? id, String name, double amount})> categories;

  /// Paid most often (three times or more).
  late final ({String name, int times, double amount})? favourite;

  /// A payment below this counts as small (a tea, a snack, a quick top-up).
  static const smallPayment = 200.0;

  /// Number of expenses, and how many (and how much) were small.
  late final int payments, smallPayments;
  late final double smallTotal;

  /// Spent on Saturdays and Sundays.
  late final double weekendSpent;

  /// The single biggest payment.
  late final ({String name, double amount})? biggest;

  double get saved => income - spent;
  bool get hasData => spent > 0 || income > 0;

  /// Days of the month with nothing spent (1-based).
  List<int> get noSpendDays => [for (var i = 0; i < days.length; i++) if (days[i] == 0) i + 1];

  /// Three things to try next month, from this month's own numbers.
  List<Challenge> challengesFor(DateTime next) {
    final month = '${next.year}-${next.month.toString().padLeft(2, '0')}';
    double round(double v) => v >= 5000 ? (v / 500).round() * 500 : (v / 100).round() * 100;
    // Rent, EMIs and the like can't be cut by trying: skip the fixed ones.
    final fixed = RegExp(r'rent|emi|loan|insurance|bill|education|tax', caseSensitive: false);
    final choice = categories.where((c) => c.amount >= 500 && !fixed.hasMatch(c.name)).firstOrNull;
    return [
      Challenge(month: month, kind: 'no_spend', target: (noSpendDays.length + 1).clamp(2, 15).toDouble()),
      if (choice != null) Challenge(month: month, kind: 'category', target: round(choice.amount * 0.9), categoryId: choice.id, name: choice.name),
      if (spent >= 1000) Challenge(month: month, kind: 'total', target: round(spent * 0.95)),
    ];
  }
}

/// Something the user chose to try this month.
class Challenge {
  const Challenge({required this.month, required this.kind, required this.target, this.categoryId, this.name});

  /// yyyy-MM.
  final String month;

  /// 'no_spend' (at least [target] days), 'category' or 'total' (spend no
  /// more than [target]).
  final String kind;
  final double target;
  final String? categoryId, name;

  factory Challenge.fromJson(Entry j) => Challenge(
        month: j['month'] as String,
        kind: j['kind'] as String,
        target: toDouble(j['target']),
        categoryId: j['category_id'] as String?,
        name: j['name'] as String?,
      );
  Entry toJson() => {'month': month, 'kind': kind, 'target': target, 'category_id': categoryId, 'name': name};

  bool isFor(DateTime d) => month == '${d.year}-${d.month.toString().padLeft(2, '0')}';

  String title(Money money, {bool hidden = false}) => switch (kind) {
        'no_spend' => '${target.round()} no-spend days',
        'category' => 'Keep $name under ${money.format(target, hidden: hidden)}',
        _ => 'Spend less than ${money.format(target, hidden: hidden)}',
      };

  /// How far along this month is: the number so far, 0..1, and whether it
  /// is still possible.
  ({double value, double fraction, bool ok}) progress(MonthPace pace, List<Entry> expenses) {
    final value = switch (kind) {
      'no_spend' => pace.noSpendDays.toDouble(),
      'category' => expenses.where((t) => t['category_id']?.toString() == categoryId).fold<double>(0, (s, t) => s + toDouble(t['amount'])),
      _ => pace.spent,
    };
    final ok = kind == 'no_spend' ? value + pace.daysLeft >= target : value <= target;
    return (value: value, fraction: target <= 0 ? 0 : (value / target).clamp(0, 1).toDouble(), ok: ok);
  }
}

/// A finished Monday-to-Sunday week, for the story.
class WeekStory {
  WeekStory({required this.start, required List<Entry> expenses, required List<Entry> before}) {
    days = List<double>.filled(7, 0);
    for (final t in expenses) {
      final d = toDate(t['date']);
      if (d == null) continue;
      final i = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
      if (i >= 0 && i < 7) days[i] += toDouble(t['amount']);
    }
    spentBefore = before.fold(0, (s, t) => s + toDouble(t['amount']));
    final sorted = [...expenses]..sort((a, b) => toDouble(b['amount']).compareTo(toDouble(a['amount'])));
    top = [
      for (final t in sorted.take(3))
        if (toDate(t['date']) != null) (name: t['description']?.toString() ?? 'Payment', date: toDate(t['date'])!, amount: toDouble(t['amount'])),
    ];
  }

  final DateTime start;
  late final List<double> days;
  late final double spentBefore;
  late final List<({String name, DateTime date, double amount})> top;

  double get spent => days.fold(0, (a, b) => a + b);
  int get quietDays => days.where((v) => v == 0).length;
  int get biggestDay => days.indexOf(days.reduce(math.max));
}

/// This year up to now, for the story.
class YearStory {
  YearStory({required int year, required int months, required List<Entry> transactions}) {
    spentByMonth = List<double>.filled(months, 0);
    final earned = List<double>.filled(months, 0);
    final cats = <String, double>{};
    for (final t in transactions) {
      final d = toDate(t['date']);
      if (d == null || d.year != year || d.month > months) continue;
      final a = toDouble(t['amount']);
      if (t['type'] == 'INCOME') earned[d.month - 1] += a;
      if (t['type'] == 'EXPENSE') {
        spentByMonth[d.month - 1] += a;
        cats[_name(t)] = (cats[_name(t)] ?? 0) + a;
      }
    }
    income = earned.fold(0, (a, b) => a + b);
    categories = [for (final e in cats.entries) (name: e.key, amount: e.value)]..sort((a, b) => b.amount.compareTo(a.amount));
    // The month that is still going can't be the best yet.
    ({int month, double saved})? top;
    for (var i = 0; i < months - 1; i++) {
      final saved = earned[i] - spentByMonth[i];
      if (earned[i] > 0 && saved > 0 && (top == null || saved > top.saved)) top = (month: i + 1, saved: saved);
    }
    best = top;
  }

  late final List<double> spentByMonth;
  late final double income;
  late final List<({String name, double amount})> categories;
  late final ({int month, double saved})? best;
  double get spent => spentByMonth.fold(0, (a, b) => a + b);
}

/// Days in a row the app was opened, given the last day and the run so far.
int nextStreak({required DateTime? last, required int streak, required DateTime today}) {
  if (last == null) return 1;
  final gap = DateTime.utc(today.year, today.month, today.day).difference(DateTime.utc(last.year, last.month, last.day)).inDays;
  if (gap == 0) return math.max(1, streak);
  return gap == 1 ? streak + 1 : 1;
}
