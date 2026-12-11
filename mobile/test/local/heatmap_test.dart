import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/heatmap.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:finance_tracker_mobile/core/ui_prefs.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/heatmap_screen.dart';
import 'package:finance_tracker_mobile/services/services.dart';
import 'package:finance_tracker_mobile/widgets/heat_grid.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> spend(String date, double amount, {String text = 'Shop'}) => {'type': 'EXPENSE', 'date': date, 'amount': amount, 'description': text};

void main() {
  group('spending calendar', () {
    final today = DateTime(2026, 12, 10, 18);
    final expenses = [
      spend('2026-12-01', 300),
      spend('2026-12-01', 200), // same day adds up
      spend('2026-12-02', 1500),
      spend('2026-12-05', 9000),
      spend('2026-12-09', 100),
      spend('2026-11-30', 5000), // before the start
    ];

    test('days are coloured against the daily share', () {
      final c = SpendCalendar(from: DateTime(2026, 12, 1), today: today, expenses: expenses, dailyShare: 1000);
      expect(c.spentOn(DateTime(2026, 12, 1)), 500);
      expect(c.heatOf(DateTime(2026, 12, 1)), Heat.low);
      expect(c.heatOf(DateTime(2026, 12, 2)), Heat.mid);
      expect(c.heatOf(DateTime(2026, 12, 5)), Heat.high);
      expect(c.heatOf(DateTime(2026, 12, 3)), Heat.none);
      expect(c.heatOf(DateTime(2026, 11, 30)), Heat.empty);
      expect(c.heatOf(DateTime(2026, 12, 11)), Heat.future);
    });

    test('without a limit the usual day is the yardstick', () {
      final c = SpendCalendar(from: DateTime(2026, 12, 1), today: today, expenses: expenses);
      // Spending days: 100, 500, 1500, 9000 -> usual 1500.
      expect([c.low, c.high], [1500, 4500]);
      expect(c.heatOf(DateTime(2026, 12, 2)), Heat.low);
      expect(c.heatOf(DateTime(2026, 12, 5)), Heat.high);
    });

    test('no-spend days and runs leave today out', () {
      final c = SpendCalendar(from: DateTime(2026, 12, 1), today: today, expenses: expenses);
      // Days 1-9: spending on 1, 2, 5, 9.
      expect(c.noSpendDays, 5);
      expect(c.bestRun.length, 3, reason: '6, 7, 8');
      expect(c.bestRun.end, DateTime(2026, 12, 8));
      expect(c.currentRun, 0, reason: 'something was spent yesterday');
      final quiet = SpendCalendar(from: DateTime(2026, 12, 1), today: DateTime(2026, 12, 9), expenses: expenses);
      expect(quiet.currentRun, 3);
      expect(c.busiest?.amount, 9000);
    });

    test('average for each weekday', () {
      final c = SpendCalendar(from: DateTime(2026, 12, 1), today: today, expenses: expenses);
      final avg = c.weekdayAverages;
      // 5 Dec 2026 is a Saturday, the only one.
      expect(avg[5], 9000);
      expect(avg.indexOf(avg.reduce((a, b) => a > b ? a : b)), 5);
    });

    test('daily share from the monthly limit', () {
      expect(dailyShareOf(36500), closeTo(1200, 0.01));
      expect(dailyShareOf(null), isNull);
      expect(dailyShareOf(0), isNull);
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

    Future<void> show(WidgetTester t, Widget home, {bool pro = true}) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [
          Provider<Services>.value(value: s),
          ChangeNotifierProvider(create: (_) => AppState(s.auth)),
          ChangeNotifierProvider(create: (_) => ProStatus(forced: pro)),
          ChangeNotifierProvider(create: (_) => UiPrefs()),
        ],
        child: MaterialApp(theme: buildTheme(Brightness.light), home: home),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    Future<void> addSpending() async {
      await s.accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 50000});
      final acc = (await s.accounts.list()).single['id'];
      for (final (date, amount, text) in [('2026-12-01', 400.0, 'Tea stall'), ('2026-12-04', 2500.0, 'Big Bazaar'), ('2026-12-04', 120.0, 'Bus')]) {
        await s.transactions.create({'type': 'EXPENSE', 'amount': amount, 'date': date, 'account_id': acc, 'description': text});
      }
    }

    testWidgets('empty phone: a friendly note', (t) async {
      await show(t, HeatmapScreen(today: DateTime(2026, 12, 10)));
      expect(find.text('Nothing to colour in yet'), findsOneWidget);
    });

    testWidgets('tapping a day shows its payments; Pro sees the year', (t) async {
      await addSpending();
      await show(t, HeatmapScreen(today: DateTime(2026, 12, 10)));
      expect(find.byType(YearHeat), findsOneWidget);
      expect(find.byType(MonthHeat), findsOneWidget);
      await t.ensureVisible(find.bySemanticsLabel(RegExp('^4 December')).first);
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel(RegExp('^4 December')).first);
      await t.pumpAndSettle();
      expect(find.text('Friday, 4 December'), findsOneWidget);
      expect(find.text('Big Bazaar'), findsOneWidget);
      expect(find.text('Bus'), findsOneWidget);
      await t.tap(find.bySemanticsLabel(RegExp('^2 December')).first);
      await t.pumpAndSettle();
      expect(find.text('No-spend day. Nice!'), findsOneWidget);
      await t.tap(find.byTooltip('Previous month'));
      await t.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('free users see a locked year and three months', (t) async {
      await addSpending();
      await show(t, HeatmapScreen(today: DateTime(2026, 12, 10)), pro: false);
      expect(find.byType(YearHeat), findsNothing);
      expect(find.text('See all 365 days in one picture'), findsOneWidget);
      await t.ensureVisible(find.byTooltip('Previous month'));
      await t.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await t.tap(find.byTooltip('Previous month'));
        await t.pumpAndSettle();
      }
      expect(find.text('October 2026'), findsOneWidget);
      final back = t.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_left));
      expect(back.onPressed, isNull, reason: 'no further back for free');
    });

    testWidgets('the Home card opens the calendar', (t) async {
      await show(t, Scaffold(body: SpendCalendarCard(expenses: [spend('2026-12-01', 300)], now: DateTime(2026, 12, 4))));
      expect(find.text('December'), findsOneWidget);
      expect(find.textContaining('2 no-spend days in a row. Keep it green!'), findsOneWidget);
      expect(find.textContaining('Most spent on Tue 1 Dec'), findsOneWidget);
      await t.tap(find.byType(SpendCalendarCard));
      await t.pumpAndSettle();
      expect(find.text('Spending calendar'), findsOneWidget);
    });
  });
}
