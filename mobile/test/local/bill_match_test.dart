import 'package:finance_tracker_mobile/core/ui_prefs.dart';
import 'package:finance_tracker_mobile/local/local_capture.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_money.dart';
import 'package:finance_tracker_mobile/local/local_wealth.dart';
import 'package:finance_tracker_mobile/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bills (recurring payments), auto debit and bank SMS: one payment is
/// counted once, whichever way it arrives first.
void main() {
  late LocalDb db;
  late LocalCaptureService capture;
  late LocalAccountsService accounts;
  late DateTime today;
  late LocalSchedulesService schedules;
  late LocalTransactionsService transactions;

  setUp(() {
    db = LocalDb.inMemory();
    capture = LocalCaptureService(db);
    accounts = LocalAccountsService(db);
    today = DateTime(2026, 12, 5);
    schedules = LocalSchedulesService(db, today: () => today);
    transactions = LocalTransactionsService(db, today: () => today);
  });
  tearDown(() => db.close());

  Future<String> addAccount() async {
    await accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 100000});
    return (await accounts.list()).single['id'] as String;
  }

  Future<double> balance() async => (await accounts.list()).single['balance'] as double;

  /// A gold chit of ₹15,000 due on the 5th of every month.
  Future<String> addChit(String account, {bool autoDebit = false}) async {
    await schedules.create({
      'account_id': account, 'description': 'Gold chit', 'flow_type': 'EXPENSE', 'source_type': 'BILL',
      'amount': 15000, 'frequency': 'MONTHLY', 'start_date': '2026-10-05', 'auto_debit': autoDebit,
    });
    return (await schedules.list()).single['id'] as String;
  }

  CapturedMessage debit(DateTime at, {String amount = '15000.00', String ref = '431234567890'}) => CapturedMessage(
        source: 'SMS',
        sender: 'AX-HDFCBK',
        body: 'Sent Rs.$amount From HDFC Bank A/C *1234 To SRI GOLD CHITS On ${at.day.toString().padLeft(2, '0')}/${at.month}/26 Ref $ref Not You? Call 18002586161',
        receivedAt: at,
      );

  int rows() => db.queryOne("SELECT count(*) AS n FROM transactions WHERE status <> 'IGNORED'")!['n'] as int;

  Future<Map<String, dynamic>> occurrence(String date) async =>
      (await schedules.occurrences(start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 31))).firstWhere((o) => o['occurrence_date'] == date);

  group('auto debit', () {
    test('the bill is added to Money on its due date, once', () async {
      final acc = await addAccount();
      await addChit(acc, autoDebit: true);
      final list = await transactions.list();
      expect(list.map((t) => (t['description'], t['amount'], t['date'], t['source'])), [('Gold chit', 15000.0, '2026-12-05', 'SCHEDULE')]);
      expect(await balance(), 85000);
      expect((await occurrence('2026-12-05'))['status'], 'paid');
      expect((await occurrence('2026-12-05'))['auto_debit'], isTrue);
      // Reading again adds nothing more.
      await transactions.list();
      await schedules.list();
      expect(rows(), 1);
      expect(await balance(), 85000);
    });

    test('only due dates from the day it was switched on', () async {
      final acc = await addAccount();
      await addChit(acc, autoDebit: true);
      // October and November were before it was switched on.
      expect((await transactions.list()).length, 1);
    });

    test('the bank SMS that comes later is the same payment, not a second one', () async {
      final acc = await addAccount();
      await addChit(acc, autoDebit: true);
      await transactions.list();
      final r = await capture.ingest([debit(DateTime(2026, 12, 6, 9))]);
      expect(r['added'], 0);
      expect(r['bills'], 1);
      expect(rows(), 1);
      expect(await capture.pendingCount(), 0);
      expect(await balance(), 85000);
      // Reading the same SMS again is still not a new payment.
      await capture.ingest([debit(DateTime(2026, 12, 6, 9))]);
      expect(rows(), 1);
    });

    test('the bank SMS that comes first is used for the bill and added straight away', () async {
      final acc = await addAccount();
      today = DateTime(2026, 12, 3);
      await addChit(acc, autoDebit: true);
      today = DateTime(2026, 12, 4);
      await capture.ingest([debit(DateTime(2026, 12, 4, 8))]);
      expect(await capture.pendingCount(), 0, reason: 'auto debit: no need to review');
      today = DateTime(2026, 12, 6);
      await transactions.list();
      expect(rows(), 1);
      expect(await balance(), 85000);
      final t = (await transactions.list()).single;
      expect(t['scheduled_cashflow_id'], isNotNull);
      expect(t['source'], 'SMS');
    });

    test('a deleted bill payment is not added again', () async {
      final acc = await addAccount();
      await addChit(acc, autoDebit: true);
      final id = (await transactions.list()).single['id'] as String;
      await transactions.delete(id);
      expect(await transactions.list(), isEmpty);
      expect(await balance(), 100000);
      // It can still be marked as paid by hand.
      await schedules.completeOccurrence((await schedules.list()).single['id'] as String, DateTime(2026, 12, 5),
          actualAmount: 15000, actualDate: DateTime(2026, 12, 5));
      expect(rows(), 1);
    });

    test('switching auto debit off and on is kept', () async {
      final acc = await addAccount();
      final id = await addChit(acc);
      expect((await schedules.list()).single['auto_debit'], isFalse);
      await schedules.update(id, {'auto_debit': true});
      expect((await schedules.list()).single['auto_debit'], isTrue);
      await schedules.update(id, {'amount': 16000});
      expect((await schedules.list()).single['auto_debit'], isTrue);
      await schedules.update(id, {'auto_debit': false});
      expect((await schedules.list()).single['auto_debit'], isFalse);
    });
  });

  group('bills without auto debit', () {
    test('a matching SMS waits in the inbox as the bill payment, with its category', () async {
      final acc = await addAccount();
      await addChit(acc);
      await capture.ingest([debit(DateTime(2026, 12, 5, 11))]);
      final p = (await capture.pending()).single;
      expect(p['suggest_source'], 'BILL');
      expect(p['suggest_label'], 'Gold chit');
      expect((await occurrence('2026-12-05'))['status'], 'paid');
      await capture.confirm(p['id'] as String);
      expect(rows(), 1);
      expect(await balance(), 85000);
    });

    test('marking paid uses the SMS already captured instead of adding again', () async {
      final acc = await addAccount();
      // The SMS came before the bill was set up.
      await capture.ingest([debit(DateTime(2026, 12, 5, 11))]);
      final id = await addChit(acc);
      await schedules.completeOccurrence(id, DateTime(2026, 12, 5), actualAmount: 15000, actualDate: DateTime(2026, 12, 5));
      expect(rows(), 1);
      expect(await capture.pendingCount(), 0);
      expect(await balance(), 85000);
      expect((await occurrence('2026-12-05'))['status'], 'paid');
    });

    test('marked paid first, then the SMS: still one payment', () async {
      final acc = await addAccount();
      final id = await addChit(acc);
      await schedules.completeOccurrence(id, DateTime(2026, 12, 5), actualAmount: 15000, actualDate: DateTime(2026, 12, 5));
      await capture.ingest([debit(DateTime(2026, 12, 5, 18))]);
      expect(rows(), 1);
      expect(await capture.pendingCount(), 0);
      expect(await balance(), 85000);
    });

    test('a different amount, or a date far from the due date, is a separate payment', () async {
      final acc = await addAccount();
      final id = await addChit(acc);
      await schedules.completeOccurrence(id, DateTime(2026, 12, 5), actualAmount: 15000, actualDate: DateTime(2026, 12, 5));
      await capture.ingest([
        debit(DateTime(2026, 12, 5, 18), amount: '14000.00', ref: '431234567891'),
        debit(DateTime(2026, 12, 20, 18), ref: '431234567892'),
      ]);
      expect(await capture.pendingCount(), 2);
      expect((await capture.pending()).every((p) => p['suggest_source'] != 'BILL'), isTrue);
    });
  });

  group('categories', () {
    test('hidden ones are marked, and guesses skip them', () async {
      final cats = LocalCategoriesService(db);
      final food = (await cats.list()).firstWhere((c) => c['type'] == 'EXPENSE' && c['is_system'] == true);
      await cats.setHidden(food['id'] as String, true);
      expect((await cats.list()).firstWhere((c) => c['id'] == food['id'])['is_hidden'], isTrue);
      await cats.setBuiltInHidden('EXPENSE', true);
      expect((await cats.list()).where((c) => c['type'] == 'EXPENSE' && c['is_system'] == true).every((c) => c['is_hidden'] == true), isTrue);
      await capture.ingest([
        CapturedMessage(
          source: 'SMS', sender: 'AX-HDFCBK', receivedAt: DateTime(2026, 12, 5, 9),
          body: 'Sent Rs.250.00 From HDFC Bank A/C *1234 To SWIGGY On 05/12/26 Ref 431234567890 Not You? Call 18002586161',
        ),
      ]);
      expect((await capture.pending()).single['category_id'], isNull, reason: 'Food is hidden');
      await cats.setBuiltInHidden('EXPENSE', false);
      expect((await cats.list()).any((c) => c['is_hidden'] == true), isFalse);
    });

    test('a category of your own can have an emoji', () async {
      final cats = LocalCategoriesService(db);
      final id = await cats.create(name: 'Pets', type: 'EXPENSE', color: '#2F66C4', emoji: '🐶');
      expect((await cats.list()).firstWhere((c) => c['id'] == id)['emoji'], '🐶');
      await cats.update(id, name: 'Pets', color: '#2F66C4', emoji: null);
      expect((await cats.list()).firstWhere((c) => c['id'] == id)['emoji'], isNull);
      expect(() => cats.create(name: 'Bad', type: 'EXPENSE', color: '#2F66C4', emoji: 'abc'), throwsA(anything));
    });
  });

  test('a payment keeps the time it was made', () async {
    final acc = await addAccount();
    await transactions.create({
      'account_id': acc, 'type': 'EXPENSE', 'amount': 120, 'date': '2026-12-05', 'description': 'Tea',
      'occurred_at': DateTime(2026, 12, 5, 16, 45).toIso8601String(),
    });
    final t = (await transactions.list()).single;
    expect(DateTime.parse(t['occurred_at'] as String).toLocal(), DateTime(2026, 12, 5, 16, 45));
    await transactions.update(t['id'] as String, {'occurred_at': null});
    expect((await transactions.list()).single['occurred_at'], isNull);
  });

  test('the monthly limit can use the whole income when savings go out as bills', () {
    final user = {'monthly_income': 100000, 'target_savings_rate': 20};
    final prefs = UiPrefs();
    expect(limitFrom(prefs, user), closeTo(80000, 0.01));
    prefs.keepSavingsAside = false;
    expect(limitFrom(prefs, user), closeTo(100000, 0.01));
    prefs.spendLimit = 50000;
    expect(limitFrom(prefs, user), 50000);
  });
}
