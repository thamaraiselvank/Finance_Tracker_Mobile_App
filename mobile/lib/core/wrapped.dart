/// The fun parts of the month story ("Wrapped"): a money personality, a few
/// playful roast lines, and prices turned into hours of work.
///
/// All plain rules on the user's own numbers. No AI, nothing leaves the phone.
library;

import 'package:material_ui/material_ui.dart';

import 'month_math.dart';

// ---------------------------------------------------------------------------
// Life in hours
// ---------------------------------------------------------------------------

/// Pay for one hour of work, from monthly income and hours worked a week.
/// Null when either is not known.
double? hourlyPay({required double monthlyIncome, required double hoursPerWeek}) {
  if (monthlyIncome <= 0 || hoursPerWeek <= 0) return null;
  return monthlyIncome / (hoursPerWeek * 52 / 12);
}

/// "45 minutes", "3 hours", "2.5 working days".
/// A working day is a sixth of the week (8 hours for a 48-hour week).
String workTime(double amount, double hourly, {double hoursPerWeek = 48}) {
  final h = amount / hourly;
  // To the nearest half below 10, whole numbers above.
  String half(double v) {
    final r = v >= 10 ? v.roundToDouble() : (v * 2).round() / 2;
    return r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(1);
  }
  if (h < 1) {
    final m = (h * 60).round().clamp(1, 59);
    return '$m minute${m == 1 ? '' : 's'}';
  }
  final day = hoursPerWeek / 6;
  if (h < day * 2) {
    final v = half(h);
    return '$v hour${v == '1' ? '' : 's'}';
  }
  final v = half(h / day);
  return '$v working days';
}

// ---------------------------------------------------------------------------
// Personality
// ---------------------------------------------------------------------------

class MoneyPersonality {
  const MoneyPersonality(this.name, this.tagline, this.reason, this.icon, this.color);
  final String name, tagline, reason;
  final IconData icon;
  final Color color;
}

final _food = RegExp(r'food|dining|restaurant|eating|cafe|swiggy|zomato', caseSensitive: false);
final _shop = RegExp(r'shopping|clothes|clothing|fashion|amazon|flipkart|myntra|gadget', caseSensitive: false);
final _fun = RegExp(r'entertainment|movie|travel|trip|fun|outing|party', caseSensitive: false);

double _share(MonthStory s, RegExp r) => s.spent <= 0 ? 0 : s.categories.where((c) => r.hasMatch(c.name)).fold<double>(0, (a, c) => a + c.amount) / s.spent;

int _pct(double v) => (v * 100).round();

/// One label for the month, picked by the first rule that fits.
MoneyPersonality personalityOf(MonthStory s) {
  final rate = s.income > 0 ? s.saved / s.income : null;
  final food = _share(s, _food), shop = _share(s, _shop), fun = _share(s, _fun);
  final weekend = s.spent > 0 ? s.weekendSpent / s.spent : 0.0;
  final big = s.biggest != null && s.spent > 0 ? s.biggest!.amount / s.spent : 0.0;
  final quiet = s.noSpendDays.length;

  if (rate != null && rate < 0) {
    return const MoneyPersonality('The Main Character', 'Living large, no regrets (yet).', 'You spent more than you earned this month.', Icons.auto_awesome, Color(0xFFB8462E));
  }
  if (rate != null && rate >= 0.4) {
    return MoneyPersonality('The Silent Saver', 'Quiet wallet, loud bank balance.', 'You kept ${_pct(rate)}% of what you earned.', Icons.savings_outlined, const Color(0xFF0B4F49));
  }
  if (quiet >= 10) {
    return MoneyPersonality('The Monk', 'Needs nothing. Wants nothing. Mostly.', '$quiet days with nothing spent.', Icons.self_improvement, const Color(0xFF43307A));
  }
  if (food >= 0.3) {
    return MoneyPersonality('The Foodie', 'Your love language is the delivery app.', 'Food took ${_pct(food)}% of your spending.', Icons.ramen_dining_outlined, const Color(0xFFE8A317));
  }
  if (shop >= 0.25) {
    return MoneyPersonality('The Cart Champion', 'Add to cart is your cardio.', 'Shopping took ${_pct(shop)}% of your spending.', Icons.shopping_bag_outlined, const Color(0xFFB8462E));
  }
  if (big >= 0.35) {
    return MoneyPersonality('The Big-Ticket Buyer', 'Rarely spends. Then spends big.', 'One payment was ${_pct(big)}% of the month.', Icons.diamond_outlined, const Color(0xFF17407F));
  }
  if (fun >= 0.25) {
    return MoneyPersonality('The Experience Collector', 'Memories over things.', 'Fun and outings took ${_pct(fun)}% of your spending.', Icons.confirmation_number_outlined, const Color(0xFF6A4BB0));
  }
  if (weekend >= 0.45) {
    return MoneyPersonality('The Weekend Warrior', 'Saves all week, lives on Saturday.', 'Weekends took ${_pct(weekend)}% of your spending.', Icons.celebration_outlined, const Color(0xFF0E7490));
  }
  if (s.payments >= 20 && s.smallPayments >= s.payments * 0.5) {
    return MoneyPersonality('The UPI Tapper', 'Small taps, all day long.', '${s.smallPayments} of your ${s.payments} payments were small ones.', Icons.touch_app_outlined, const Color(0xFF0E5566));
  }
  if (rate != null && rate >= 0.2) {
    return MoneyPersonality('The Steady Planner', 'Boring? No. Balanced.', 'You kept ${_pct(rate)}% of what you earned.', Icons.balance, const Color(0xFF0B4F49));
  }
  return const MoneyPersonality('The Free Spirit', 'Goes where the money flows.', 'No single habit stood out this month.', Icons.air, Color(0xFF4D6662));
}

// ---------------------------------------------------------------------------
// Roast
// ---------------------------------------------------------------------------

/// Up to [max] playful lines about the month, most telling first.
/// [money] formats an amount (it may hide it).
List<String> roastLines(MonthStory s, String Function(double) money, {int max = 3}) {
  final lines = <String>[];
  final rate = s.income > 0 ? s.saved / s.income : null;
  final food = _share(s, _food), shop = _share(s, _shop);
  final weekend = s.spent > 0 ? s.weekendSpent / s.spent : 0.0;
  final fav = s.favourite;
  final big = s.biggest;

  if (rate != null && rate < 0) lines.add('You spent ${money(-s.saved)} more than you earned. Bold. Let’s not make it a habit.');
  if (s.spentBefore > 0 && s.spent > s.spentBefore * 1.2) {
    lines.add('Spending went up ${_pct(s.spent / s.spentBefore - 1)}% from the month before. Your wallet felt that one.');
  }
  if (food >= 0.3) lines.add('Food took ${_pct(food)}% of your money. Your kitchen is starting to feel lonely.');
  if (shop >= 0.25) lines.add('Shopping took ${_pct(shop)}%. The delivery person knows your gate by heart.');
  if (fav != null && fav.times >= 6) lines.add('You paid ${fav.name} ${fav.times} times. At this point you are basically an investor.');
  if (s.smallPayments >= 15) lines.add('${s.smallPayments} tiny payments added up to ${money(s.smallTotal)}. Small taps, big total.');
  if (big != null && s.spent > 0 && big.amount / s.spent >= 0.35) lines.add('${big.name} alone was ${_pct(big.amount / s.spent)}% of the month. Main character energy.');
  if (weekend >= 0.45) lines.add('Weekends took ${_pct(weekend)}% of your spending. Monday-you is paying for Saturday-you.');
  if (s.spent > 0 && s.noSpendDays.isEmpty) lines.add('Not a single day without spending. Your money never got a day off.');
  if (rate != null && rate >= 0.3) lines.add('You kept ${_pct(rate)}% of your income. Honestly, we have nothing to roast. Annoying.');
  if (lines.isEmpty) lines.add('A calm, sensible month. Very hard to roast. Try harder next month.');
  return lines.take(max).toList();
}
