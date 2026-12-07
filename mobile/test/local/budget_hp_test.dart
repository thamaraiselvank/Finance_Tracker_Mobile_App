import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/month_math.dart';
import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:finance_tracker_mobile/core/ui_prefs.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/home_hero.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> spend(String date, double amount) => {'type': 'EXPENSE', 'date': date, 'amount': amount};

void main() {
  final now = DateTime(2026, 12, 10, 20);
  MonthPace pace(List<Map<String, dynamic>> e, double? limit, {List<Map<String, dynamic>> bills = const []}) =>
      MonthPace.of(now: now, expenses: e, limit: limit, occurrences: bills);

  test('HP is what is left of the limit, out of 100', () {
    expect(pace([spend('2026-12-02', 4000)], 10000).hp, 60);
    expect(
      pace([spend('2026-12-02', 4000)], 10000, bills: [
        {'flow_type': 'EXPENSE', 'status': 'upcoming', 'occurrence_date': '2026-12-20', 'amount': 1000},
      ]).hp,
      50,
      reason: 'bills still to come are already spoken for',
    );
    expect(pace([spend('2026-12-02', 9999)], 10000).hp, 1, reason: 'not K.O. until the limit is gone');
    expect(pace([spend('2026-12-02', 12000)], 10000).hp, 0);
    expect(pace(const [], null).hp, isNull);
  });

  group('the bar', () {
    late LocalDb db;
    setUp(() => db = LocalDb.inMemory());
    tearDown(() => db.close());

    Future<void> show(WidgetTester t, Widget child) async {
      final s = localServices(db);
      await t.pumpWidget(MultiProvider(
        providers: [ChangeNotifierProvider(create: (_) => AppState(s.auth))],
        child: MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child))),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    final refill = DateTime(2027, 1);

    testWidgets('healthy: today\'s damage', (t) async {
      await show(t, BudgetHp(pace: pace([spend('2026-12-02', 3000), spend('2026-12-10', 250)], 10000), refill: refill));
      expect(find.bySemanticsLabel(RegExp(r'^Budget health: 68 percent of your monthly limit left\. ₹6,750 of ₹10,000 left\. Full again on 1 Jan')), findsOneWidget);
    });

    testWidgets('low and knocked out', (t) async {
      await show(t, Column(children: [
        BudgetHp(pace: pace([spend('2026-12-02', 8500)], 10000), refill: refill),
        BudgetHp(pace: pace([spend('2026-12-02', 10500)], 10000), refill: refill),
      ]));
      expect(find.bySemanticsLabel(RegExp(r'^Budget health: 15 percent .* left · go easy\.')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Budget health: 0 percent .*Limit used up\. Full again on 1 Jan')), findsOneWidget);
    });
  });

  test('the HP look is on unless switched off', () {
    expect(UiPrefs().hpLook, isTrue);
  });
}
