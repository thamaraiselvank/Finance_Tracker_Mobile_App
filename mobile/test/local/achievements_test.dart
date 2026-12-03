import 'package:finance_tracker_mobile/core/achievements.dart';
import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/heatmap.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:finance_tracker_mobile/core/ui_prefs.dart';
import 'package:finance_tracker_mobile/local/local_badges.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/achievements_screen.dart';
import 'package:finance_tracker_mobile/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  test('levels from targets', () {
    final b = badgeById('no_spend')!;
    expect([b.levelFor(0), b.levelFor(3), b.levelFor(6), b.levelFor(40)], [0, 1, 2, 3]);
    expect(badges.map((b) => b.id).toSet(), hasLength(badges.length), reason: 'ids are unique');
    for (final b in badges) {
      expect(b.tiers, hasLength(3));
      expect(b.how, contains('{n}'));
    }
  });

  test('quiet weekends only count when both days are over and empty', () {
    // 2026-11-28/29 and 2026-12-05/06 are weekends.
    final c = SpendCalendar(
      from: DateTime(2026, 11, 23),
      today: DateTime(2026, 12, 6),
      expenses: [
        {'date': '2026-11-24', 'amount': 50},
      ],
    );
    expect(quietWeekends(c), 1, reason: 'the second Sunday is today, not over yet');
  });

  test('finished months: under the limit, keeping 20%, spending less', () {
    final c = monthCounts([
      (income: 50000, expense: 30000),
      (income: 50000, expense: 45000),
      (income: 50000, expense: 20000),
      (income: 0, expense: 0),
    ], limit: 35000);
    expect([c.underLimit, c.saved20, c.spentLess], [2, 2, 1]);
    expect(monthCounts([(income: 1, expense: 1)]).underLimit, 0, reason: 'no limit, no count');
  });

  group('on the phone', () {
    late LocalDb db;
    late Services s;
    var now = DateTime(2026, 12, 10, 9);
    late LocalBadgesService service;
    setUp(() async {
      db = LocalDb.inMemory();
      s = localServices(db);
      now = DateTime(2026, 12, 10, 9);
      service = LocalBadgesService(db, now: () => now);
    });
    tearDown(() => db.close());

    Future<String> account() async {
      await s.accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 100000});
      return (await s.accounts.list()).single['id'] as String;
    }

    test('facts come from the records', () async {
      final acc = await account();
      Future<void> add(String type, String date, double amount) =>
          s.transactions.create({'type': type, 'amount': amount, 'date': date, 'account_id': acc, 'description': 'x'});
      await add('INCOME', '2026-10-01', 50000);
      await add('EXPENSE', '2026-10-02', 30000);
      await add('INCOME', '2026-11-01', 50000);
      await add('EXPENSE', '2026-11-02', 25000);
      await add('EXPENSE', '2026-11-20', 1000);
      await add('EXPENSE', '2026-12-09', 100);
      await s.impulse!.jail({'name': 'Shoes', 'amount': 2500, 'hours': 24}).then((i) => s.impulse!.decide(i['id'], bought: false));

      final f = service.facts(streak: 8, monthlyLimit: 28000);
      expect(f.payments, 6);
      expect(f.bestNoSpendRun, 30, reason: '3 Oct to 1 Nov (income is not spending)');
      expect(f.monthsUnderLimit, 1, reason: 'November only');
      expect(f.monthsSaved20, 2);
      expect(f.monthsSpentLess, 1);
      expect([f.letGo, f.kept], [1, 2500.0]);
      expect(f.quietWeekends, greaterThanOrEqualTo(2));
    });

    test('levels are kept, and new ones wait to be seen', () async {
      var list = await service.list(streak: 8);
      Json streak() => list.firstWhere((b) => b['id'] == 'streak');
      expect([streak()['level'], streak()['new']], [1, true]);
      expect(streak()['earned_at'], now);

      await service.markSeen();
      list = await service.list(streak: 1);
      expect([streak()['level'], streak()['new'], streak()['value']], [1, false, 1], reason: 'a broken streak keeps its badge');

      list = await service.list(streak: 30);
      expect([streak()['level'], streak()['new']], [2, true]);
    });
  });

  group('screens', () {
    late LocalDb db;
    late Services s;
    setUp(() {
      db = LocalDb.inMemory();
      s = localServices(db);
    });
    tearDown(() => db.close());

    Future<void> show(WidgetTester t, Widget home) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [
          Provider<Services>.value(value: s),
          ChangeNotifierProvider(create: (_) => AppState(s.auth)),
          ChangeNotifierProvider(create: (_) => ProStatus(forced: true)),
          ChangeNotifierProvider(create: (_) => UiPrefs()..streak = 7),
        ],
        child: MaterialApp(theme: buildTheme(Brightness.light), home: home),
      ));
      await t.pumpAndSettle();
    }

    testWidgets('a new badge is celebrated once, then the grid shows it', (t) async {
      await show(t, const AchievementsScreen());
      expect(find.text('New badge!'), findsOneWidget);
      expect(find.text('On a Roll'), findsWidgets);
      await t.tap(find.text('Nice!'));
      await t.pumpAndSettle();
      expect(find.text('1 of ${badges.length} earned'), findsOneWidget);
      await t.tap(find.text('No-Spend Warrior'));
      await t.pumpAndSettle();
      expect(find.text('Go 3 days in a row without spending'), findsOneWidget);
      expect(t.takeException(), isNull);
      expect((await s.badges!.list(streak: 7)).firstWhere((b) => b['id'] == 'streak')['new'], false);
    });

    testWidgets('Home card: new badge nudge, then what is next', (t) async {
      await show(
        t,
        Scaffold(
          body: Column(children: [
            BadgesCard(list: [
              {'id': 'streak', 'level': 1, 'value': 7, 'new': true},
              {'id': 'no_spend', 'level': 0, 'value': 2, 'new': false},
            ]),
            BadgesCard(list: [
              {'id': 'streak', 'level': 1, 'value': 7, 'new': false},
              {'id': 'no_spend', 'level': 0, 'value': 2, 'new': false},
            ]),
          ]),
        ),
      );
      expect(find.text('New badge unlocked! Tap to see it.'), findsOneWidget);
      expect(find.text('Next: No-Spend Warrior, 2 of 3'), findsOneWidget);
    });
  });
}
