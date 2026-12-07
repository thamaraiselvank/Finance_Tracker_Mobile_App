/// Bills and bank messages that are the same payment.
///
/// A bill (scheduled payment) can be recorded three ways: "Mark as paid",
/// automatically on its due date (auto debit), or by a bank SMS / UPI
/// notification. These helpers make sure one payment is only counted once:
///
/// * a captured payment that matches a bill due around that day is linked to
///   the bill (and added straight away when the bill is on auto debit);
/// * a captured payment that arrives after the bill was already recorded is
///   folded into that record instead of being added again;
/// * "Mark as paid" (and auto debit) use a payment already captured for the
///   bill instead of making a second one.
///
/// All functions run inside the caller's database transaction.
library;

import '../capture/sms_parser.dart' show ParsedSms;
import 'local_db.dart';
import 'local_money.dart' show applyToBalance, capturedSources;
import 'local_wealth.dart' show Recurrence;
import 'validate.dart' show dateOnly;

/// A bank may take the money a few days before or after the due date.
const billDaysBefore = 3, billDaysAfter = 5;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
int _daysApart(DateTime a, DateTime b) => DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(b.year, b.month, b.day)).inDays;

/// The same amount: to the rupee, or within 15% when the bill's amount is
/// only an estimate (electricity, credit card).
bool billAmountMatches(int billMinor, int paidMinor, {required bool estimate}) =>
    estimate ? (paidMinor - billMinor).abs() <= billMinor * 0.15 : (paidMinor - billMinor).abs() <= 100;

/// Paid on [paid] for a bill due on [due]: inside the window.
bool _near(DateTime paid, DateTime due) {
  final d = _daysApart(paid, due);
  return d >= -billDaysBefore && d <= billDaysAfter;
}

typedef BillMatch = ({Row schedule, DateTime due});

/// An active bill with a due date near [paid] that is not recorded yet (nor
/// deleted by the user) and has the same amount. The closest due date wins.
BillMatch? findOpenBill(LocalDb db, {required int amountMinor, required DateTime paid}) {
  final day = _day(paid);
  BillMatch? best;
  var bestGap = 1 << 30;
  for (final s in db.query("SELECT * FROM scheduled_cashflows WHERE is_active = 1 AND flow_type = 'EXPENSE'")) {
    if (!billAmountMatches(s['amount_minor'] as int, amountMinor, estimate: s['amount_is_estimate'] == 1)) continue;
    final r = Recurrence(
      frequency: s['frequency'] as String,
      intervalCount: s['interval_count'] as int,
      start: DateTime.parse(s['start_date'] as String),
      end: s['end_date'] == null ? null : DateTime.parse(s['end_date'] as String),
    );
    for (var k = -billDaysAfter; k <= billDaysBefore; k++) {
      final due = day.add(Duration(days: k));
      if (!r.isOccurrence(due)) continue;
      final taken = db.queryOne('SELECT id FROM transactions WHERE scheduled_cashflow_id = ? AND scheduled_occurrence_date = ?', [
        s['id'],
        dateOnly(due),
      ]);
      if (taken != null) continue;
      if (k.abs() < bestGap) {
        bestGap = k.abs();
        best = (schedule: s, due: due);
      }
    }
  }
  return best;
}

/// A bill payment already recorded (by "Mark as paid" or auto debit) that
/// a bank message for [amountMinor] on [paid] is just another sighting of.
/// Only records not yet joined with a message count.
Row? findRecordedBill(LocalDb db, {required int amountMinor, required DateTime paid}) {
  final from = dateOnly(_day(paid).subtract(const Duration(days: billDaysAfter)));
  final to = dateOnly(_day(paid).add(const Duration(days: billDaysBefore)));
  final rows = db.query(
    '''
    SELECT t.*, s.amount_is_estimate FROM transactions t JOIN scheduled_cashflows s ON s.id = t.scheduled_cashflow_id
    WHERE t.source = 'SCHEDULE' AND t.status = 'CONFIRMED' AND t.type = 'EXPENSE' AND t.dedup_key IS NULL
      AND t.scheduled_occurrence_date BETWEEN ? AND ?''',
    [from, to],
  );
  Row? best;
  var bestGap = 1 << 30;
  for (final r in rows) {
    if (!billAmountMatches(r['amount_minor'] as int, amountMinor, estimate: r['amount_is_estimate'] == 1)) continue;
    final gap = _daysApart(paid, DateTime.parse(r['scheduled_occurrence_date'] as String)).abs();
    if (gap < bestGap) {
      bestGap = gap;
      best = r;
    }
  }
  return best;
}

/// Folds a bank message into the bill payment [row] already in Money: the
/// record keeps its bill, amount and account, and learns the message's
/// details so the same message is never added again.
void joinMessageToBill(
  LocalDb db,
  Row row, {
  required ParsedSms parsed,
  required String body,
  required String source,
  required String dedupKey,
  required DateTime at,
  required String seen,
}) {
  db.execute(
    '''
    UPDATE transactions SET dedup_key = ?, upi_ref = COALESCE(upi_ref, ?), account_last4 = COALESCE(account_last4, ?), bank = COALESCE(bank, ?),
      merchant = COALESCE(merchant, ?), raw_text = COALESCE(raw_text, ?), occurred_at = ?, direction = 'OUT',
      seen_via = CASE WHEN seen_via IS NULL THEN ? ELSE seen_via || '|' || ? END
    WHERE id = ?''',
    [dedupKey, parsed.upiRef, parsed.accountLast4, parsed.bank, parsed.merchant, body, at.toUtc().toIso8601String(), seen, seen, row['id']],
  );
}

/// A payment captured from a message (waiting in the inbox or already in
/// Money) that pays the bill [schedule] due on [due], not linked to a bill.
Row? findCapturedFor(LocalDb db, Row schedule, DateTime due, int amountMinor) {
  final from = dateOnly(due.subtract(const Duration(days: billDaysBefore)));
  final to = dateOnly(due.add(const Duration(days: billDaysAfter)));
  final rows = db.query(
    '''
    SELECT * FROM transactions
    WHERE source IN (${capturedSources.map((_) => '?').join(', ')}) AND status IN ('PENDING', 'CONFIRMED') AND type = 'EXPENSE'
      AND scheduled_cashflow_id IS NULL AND date BETWEEN ? AND ?''',
    [...capturedSources, from, to],
  );
  Row? best;
  var bestGap = 1 << 30;
  for (final r in rows) {
    if (!billAmountMatches(amountMinor, r['amount_minor'] as int, estimate: schedule['amount_is_estimate'] == 1)) continue;
    final gap = _daysApart(DateTime.parse(r['date'] as String), due).abs();
    if (gap < bestGap && _near(DateTime.parse(r['date'] as String), due)) {
      bestGap = gap;
      best = r;
    }
  }
  return best;
}

/// Makes the captured payment [row] the payment of [schedule]'s bill due on
/// [due]: it gets the bill's category, and is added to Money if it was
/// still waiting in the inbox.
void linkCapturedToBill(LocalDb db, Row row, Row schedule, DateTime due) {
  final accountId = (row['account_id'] as String?) ?? schedule['account_id'] as String;
  db.execute(
    '''
    UPDATE transactions SET scheduled_cashflow_id = ?, scheduled_occurrence_date = ?, category_id = COALESCE(?, category_id),
      subcategory_id = CASE WHEN ? IS NULL THEN subcategory_id ELSE NULL END, account_id = ?, status = 'CONFIRMED',
      suggest_source = 'BILL', suggest_label = ?
    WHERE id = ?''',
    [schedule['id'], dateOnly(due), schedule['category_id'], schedule['category_id'], accountId, schedule['description'], row['id']],
  );
  if (row['status'] == 'CONFIRMED') {
    final old = row['account_id'] as String?;
    if (old != accountId) {
      if (old != null) applyToBalance(db, old, 'EXPENSE', -(row['amount_minor'] as int));
      applyToBalance(db, accountId, 'EXPENSE', row['amount_minor'] as int);
    }
  } else {
    applyToBalance(db, accountId, 'EXPENSE', row['amount_minor'] as int);
  }
}

/// Makes room to record [scheduleId]'s due date [due] again after the user
/// deleted its payment (a due date holds one payment). A deleted payment
/// that came from a bank message stays, unlinked, so the message is still
/// not captured twice.
void freeDueDate(LocalDb db, String scheduleId, DateTime due) {
  final row = db.queryOne(
    "SELECT id, dedup_key FROM transactions WHERE status = 'IGNORED' AND scheduled_cashflow_id = ? AND scheduled_occurrence_date = ?",
    [scheduleId, dateOnly(due)],
  );
  if (row == null) return;
  if (row['dedup_key'] == null) {
    db.execute('DELETE FROM transactions WHERE id = ?', [row['id']]);
  } else {
    db.execute('UPDATE transactions SET scheduled_cashflow_id = NULL, scheduled_occurrence_date = NULL WHERE id = ?', [row['id']]);
  }
}
