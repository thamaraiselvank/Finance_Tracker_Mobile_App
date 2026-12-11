import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_planning.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/calculators_screen.dart';
import 'package:finance_tracker_mobile/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  late LocalDb db;
  late Services services;
  setUp(() {
    db = LocalDb.inMemory();
    services = localServices(db);
  });
  tearDown(() => db.close());

  Widget app() => MultiProvider(
        providers: [
          Provider<Services>.value(value: services),
          ChangeNotifierProvider(create: (_) => AppState(services.auth)),
          ChangeNotifierProvider(create: (_) => ProStatus(forced: true)),
        ],
        child: const MaterialApp(home: CalculatorsScreen()),
      );

  Future<void> open(WidgetTester tester, String name) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  test('FD: interest added every quarter, like the banks', () {
    final r = runCalculator(CalculatorKind.fd, {'deposit': 100000, 'interest_rate_pct': 7, 'time_period_years': 5});
    expect(r['total_value'], 141477.82);
    expect(r['estimated_returns'], 41477.82);
    expect(r['effective_yearly_pct'], 7.19);
    expect((r['yearly_schedule'] as List).length, 5);
    // Half years work too (18 months).
    expect(runCalculator(CalculatorKind.fd, {'deposit': 100000, 'interest_rate_pct': 7, 'time_period_years': 1.5})['total_value'], 110970.24);
  });

  test('RD: matches the bank formula', () {
    final r = runCalculator(CalculatorKind.rd, {'monthly_deposit': 5000, 'interest_rate_pct': 6.5, 'time_period_years': 3});
    expect(r['total_invested'], 180000.0);
    expect(r['total_value'], 199121.86);
    expect((r['yearly_schedule'] as List).last['future_value'], 199121.86);
  });

  testWidgets('EMI: picking a loan type fills typical numbers; typing makes them your own', (tester) async {
    await open(tester, 'EMI');
    expect(find.textContaining('Home loan'), findsOneWidget);
    await tester.tap(find.textContaining('Home loan'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Bike loan').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '11'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '36'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, '11'), '10.5');
    await tester.pumpAndSettle();
    expect(find.text('My own numbers'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('FD and RD open with results', (tester) async {
    await open(tester, 'FD');
    expect(find.text('Amount at maturity'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('RD'));
    await tester.pumpAndSettle();
    expect(find.text('Amount at maturity'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SIP shows results and charts straight away, and updates while typing', (tester) async {
    await open(tester, 'SIP');
    expect(find.text('Total value'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Year by year'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Where the final amount comes from'), findsOneWidget);
    expect(find.text('Year by year'), findsOneWidget);

    final before = tester.widget<Text>(find.descendant(of: find.widgetWithText(ListTile, 'Total value'), matching: find.byType(Text)).last).data;
    await tester.scrollUntilVisible(find.widgetWithText(TextFormField, 'Monthly investment'), -300, scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.widgetWithText(TextFormField, 'Monthly investment'), '20000');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final after = tester.widget<Text>(find.descendant(of: find.widgetWithText(ListTile, 'Total value'), matching: find.byType(Text)).last).data;
    expect(after, isNot(before));
  });

  testWidgets('EMI shows how the payments split and the loan left', (tester) async {
    await open(tester, 'EMI');
    await tester.scrollUntilVisible(find.text('Loan left to pay'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('What you pay back'), findsOneWidget);
    expect(find.text("Each year's payments"), findsOneWidget);
  });

  testWidgets('FIRE and CAGR draw their charts', (tester) async {
    await open(tester, 'FIRE');
    await tester.scrollUntilVisible(find.text('Your savings vs what you need'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('CAGR'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.textContaining('Growing at'), 300, scrollable: find.byType(Scrollable).first);
  });
}
