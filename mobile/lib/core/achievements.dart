/// Badges the user earns from their own money habits. Each badge has three
/// levels (bronze, silver, gold). Plain counts on the user's data: no AI.
library;

import 'heatmap.dart';

/// What the badge rules look at. Worked out on the phone (LocalBadgesService).
class BadgeFacts {
  const BadgeFacts({
    this.payments = 0,
    this.captured = 0,
    this.bestNoSpendRun = 0,
    this.quietWeekends = 0,
    this.monthsUnderLimit = 0,
    this.monthsSaved20 = 0,
    this.monthsSpentLess = 0,
    this.letGo = 0,
    this.kept = 0,
    this.endedRecurring = 0,
    this.goalsDone = 0,
    this.streak = 0,
  });

  /// Payments recorded, and how many of them came in by themselves.
  final int payments, captured;

  /// Longest run of no-spend days, and weekends with nothing spent.
  final int bestNoSpendRun, quietWeekends;

  /// Finished months under the monthly limit, keeping at least 20% of
  /// income, and spending less than the month before.
  final int monthsUnderLimit, monthsSaved20, monthsSpentLess;

  /// Impulse Jail: things let go and the money kept.
  final int letGo;
  final double kept;

  final int endedRecurring, goalsDone;

  /// Days in a row Finverse was opened.
  final int streak;
}

class BadgeDef {
  const BadgeDef(this.id, this.title, this.emoji, this.how, this.unit, this.tiers, this.value, {this.money = false});
  final String id, title, emoji;

  /// How to earn it, with `{n}` for the target.
  final String how;

  /// What is counted ("no-spend days in a row").
  final String unit;

  /// Targets for bronze, silver and gold.
  final List<num> tiers;
  final num Function(BadgeFacts) value;

  /// The targets are amounts of money.
  final bool money;

  /// 0 (not yet) to 3 (gold).
  int levelFor(num v) => tiers.where((t) => v >= t).length;
}

const levelNames = ['Not yet', 'Bronze', 'Silver', 'Gold'];

final badges = <BadgeDef>[
  BadgeDef('no_spend', 'No-Spend Warrior', '🛡️', 'Go {n} days in a row without spending', 'no-spend days in a row', const [3, 5, 7], (f) => f.bestNoSpendRun),
  BadgeDef('impulse', 'Impulse Survivor', '🔓', 'Let go of {n} things in Impulse Jail', 'things let go', const [1, 5, 15], (f) => f.letGo),
  BadgeDef('kept', 'Money Keeper', '💎', 'Keep {n} by letting things go in Impulse Jail', 'kept', const [1000, 10000, 50000], (f) => f.kept, money: true),
  BadgeDef('budget', 'Budget Ninja', '🥷', 'Finish {n} months under your monthly limit', 'months under the limit', const [1, 3, 6], (f) => f.monthsUnderLimit),
  BadgeDef('saver', 'Super Saver', '💰', 'Keep 20% of your income in {n} months', 'months keeping 20%', const [1, 3, 6], (f) => f.monthsSaved20),
  BadgeDef('weekend', 'Weekend Hero', '🏖️', 'Spend nothing on {n} weekends', 'weekends with no spending', const [1, 4, 10], (f) => f.quietWeekends),
  BadgeDef('less', 'Trend Setter', '📉', 'Spend less than the month before, {n} times', 'months spending less', const [1, 3, 6], (f) => f.monthsSpentLess),
  BadgeDef('slayer', 'Subscription Slayer', '⚔️', 'End {n} subscriptions or recurring payments', 'recurring payments ended', const [1, 3, 5], (f) => f.endedRecurring),
  BadgeDef('streak', 'On a Roll', '🔥', 'Open Finverse {n} days in a row', 'days in a row', const [7, 30, 100], (f) => f.streak),
  BadgeDef('tracker', 'Money Tracker', '🧾', 'Have {n} payments in Finverse', 'payments', const [10, 100, 500], (f) => f.payments),
  BadgeDef('auto', 'Autopilot', '🤖', 'Add {n} payments from SMS, UPI apps or screenshots', 'payments added for you', const [25, 100, 500], (f) => f.captured),
  BadgeDef('goal', 'Goal Getter', '🎯', 'Complete {n} savings goals', 'goals completed', const [1, 3, 5], (f) => f.goalsDone),
];

BadgeDef? badgeById(String id) => badges.where((b) => b.id == id).firstOrNull;

/// Weekends (Saturday and Sunday both over) with nothing spent.
int quietWeekends(SpendCalendar c) {
  var n = 0;
  for (final d in c.days()) {
    if (d.weekday != DateTime.saturday) continue;
    final sunday = DateTime(d.year, d.month, d.day + 1);
    if (!sunday.isBefore(c.today)) continue;
    if (c.spentOn(d) <= 0 && c.spentOn(sunday) <= 0) n++;
  }
  return n;
}

/// Month totals, oldest first, of finished months: (income, expense).
/// Counts months under [limit], keeping 20%, and spending less than the
/// month before.
({int underLimit, int saved20, int spentLess}) monthCounts(List<({double income, double expense})> months, {double? limit}) {
  var under = 0, saved = 0, less = 0;
  for (var i = 0; i < months.length; i++) {
    final m = months[i];
    if (limit != null && limit > 0 && m.expense > 0 && m.expense <= limit) under++;
    if (m.income > 0 && (m.income - m.expense) / m.income >= 0.2) saved++;
    if (i > 0 && m.expense > 0 && months[i - 1].expense > 0 && m.expense < months[i - 1].expense) less++;
  }
  return (underLimit: under, saved20: saved, spentLess: less);
}
