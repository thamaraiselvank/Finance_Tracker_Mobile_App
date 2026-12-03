/// Badges on the phone: the facts come from the database, the rules from
/// core/achievements.dart. Levels reached are kept in app_settings (so they
/// travel with backups) and never go down.
library;

import 'dart:convert';

import '../core/achievements.dart';
import '../core/heatmap.dart';
import '../services/services.dart';
import 'local_db.dart';
import 'py_round.dart' show fromMinor;
import 'validate.dart' show dateOnly;

class LocalBadgesService implements BadgesService {
  LocalBadgesService(this._db, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final LocalDb _db;
  final DateTime Function() _now;

  static const _earnedKey = 'badges_earned';
  static const _seenKey = 'badges_seen';

  Map<String, dynamic> _read(String key) {
    final v = _db.queryOne('SELECT value FROM app_settings WHERE key = ?', [key])?['value'] as String?;
    if (v == null) return {};
    try {
      final d = jsonDecode(v);
      return d is Map<String, dynamic> ? d : {};
    } on FormatException {
      return {};
    }
  }

  void _write(String key, Object value) => _db.execute(
        'INSERT INTO app_settings (key, value) VALUES (?, ?) ON CONFLICT (key) DO UPDATE SET value = excluded.value',
        [key, jsonEncode(value)],
      );

  int _count(String sql, [List<Object?> params = const []]) => (_db.queryOne(sql, params)?.values.first as int?) ?? 0;

  /// What the rules look at, from the user's own records.
  BadgeFacts facts({int streak = 0, double? monthlyLimit}) {
    final now = _now();
    final today = dayOf(now);
    const confirmed = "status = 'CONFIRMED'";

    // Spending days over the last year, from the first record on.
    final first = _db.queryOne('SELECT MIN(date) AS d FROM transactions WHERE $confirmed')?['d'] as String?;
    var calendar = 0, weekends = 0;
    if (first != null) {
      final yearAgo = DateTime(today.year - 1, today.month, today.day);
      final firstDay = DateTime.parse(first);
      final from = firstDay.isBefore(yearAgo) ? yearAgo : firstDay;
      final spent = [
        for (final r in _db.query("SELECT date, SUM(amount_minor) AS m FROM transactions WHERE $confirmed AND type = 'EXPENSE' AND date >= ? GROUP BY date",
            [dateOnly(from)]))
          {'date': r['date'], 'amount': fromMinor(r['m'] as int)},
      ];
      final c = SpendCalendar(from: from, today: today, expenses: spent);
      calendar = c.bestRun.length;
      weekends = quietWeekends(c);
    }

    // Finished months, from the first record to last month.
    final months = <({double income, double expense})>[];
    if (first != null) {
      final totals = {
        for (final r in _db.query('''
          SELECT substr(date, 1, 7) AS m,
                 SUM(CASE WHEN type = 'INCOME' THEN amount_minor ELSE 0 END) AS i,
                 SUM(CASE WHEN type = 'EXPENSE' THEN amount_minor ELSE 0 END) AS e
          FROM transactions WHERE $confirmed GROUP BY m'''))
          r['m'] as String: (income: fromMinor(r['i'] as int), expense: fromMinor(r['e'] as int)),
      };
      final start = DateTime.parse(first);
      for (var m = DateTime(start.year, start.month); m.isBefore(DateTime(today.year, today.month)); m = DateTime(m.year, m.month + 1)) {
        months.add(totals['${m.year}-${m.month.toString().padLeft(2, '0')}'] ?? (income: 0, expense: 0));
      }
    }
    final counts = monthCounts(months, limit: monthlyLimit);

    final jail = _db.queryOne("SELECT COUNT(*) AS n, COALESCE(SUM(amount_minor), 0) AS m FROM impulse_items WHERE status = 'LET_GO'")!;
    return BadgeFacts(
      payments: _count("SELECT COUNT(*) FROM transactions WHERE $confirmed AND type != 'TRANSFER'"),
      captured: _count("SELECT COUNT(*) FROM transactions WHERE $confirmed AND source IN ('SMS', 'UPI_NOTIFICATION', 'SHARE')"),
      bestNoSpendRun: calendar,
      quietWeekends: weekends,
      monthsUnderLimit: counts.underLimit,
      monthsSaved20: counts.saved20,
      monthsSpentLess: counts.spentLess,
      letGo: jail['n'] as int,
      kept: fromMinor(jail['m'] as int),
      endedRecurring: _count(
          "SELECT COUNT(*) FROM scheduled_cashflows WHERE flow_type = 'EXPENSE' AND (is_active = 0 OR (end_date IS NOT NULL AND end_date < ?))", [dateOnly(today)]),
      goalsDone: _count("SELECT COUNT(*) FROM goals WHERE status = 'COMPLETED'"),
      streak: streak,
    );
  }

  @override
  Future<List<Json>> list({int streak = 0, double? monthlyLimit}) async {
    final f = facts(streak: streak, monthlyLimit: monthlyLimit);
    final earned = _read(_earnedKey), seen = _read(_seenKey);
    var changed = false;
    final out = <Json>[];
    for (final b in badges) {
      final value = b.value(f);
      final saved = earned[b.id] is Map ? earned[b.id] as Map : const {};
      final before = (saved['level'] as int?) ?? 0;
      final level = b.levelFor(value) > before ? b.levelFor(value) : before;
      var at = saved['at'] as String?;
      if (level > before) {
        at = _now().toUtc().toIso8601String();
        earned[b.id] = {'level': level, 'at': at};
        changed = true;
      }
      out.add({
        'id': b.id,
        'level': level,
        'value': value,
        'earned_at': at == null ? null : DateTime.parse(at).toLocal(),
        'new': level > ((seen[b.id] as int?) ?? 0),
      });
    }
    if (changed) _write(_earnedKey, earned);
    return out;
  }

  @override
  Future<void> markSeen() async {
    final earned = _read(_earnedKey);
    _write(_seenKey, {for (final e in earned.entries) if (e.value is Map) e.key: (e.value as Map)['level']});
  }
}
