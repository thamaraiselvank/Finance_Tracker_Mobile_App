// ignore_for_file: invalid_use_of_visible_for_testing_member
// Draws the app's real screens with made-up sample data, for the Play Store.
// `tools/make_store_screenshots.py` runs this and adds the captions:
//
//   cd mobile; flutter test tool/store_screenshots.dart --dart-define=SHOTS=<folder>
//
// Nothing here is real: names, amounts and account endings are invented.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/format.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:finance_tracker_mobile/core/ui_prefs.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/heatmap_screen.dart';
import 'package:finance_tracker_mobile/screens/home_shell.dart';
import 'package:finance_tracker_mobile/screens/review_inbox_screen.dart';
import 'package:finance_tracker_mobile/screens/schedules_screen.dart';
import 'package:finance_tracker_mobile/services/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _out = String.fromEnvironment('SHOTS');

const _food = '00000000-0000-0000-0000-000000000011';
const _bills = '00000000-0000-0000-0000-000000000012';
const _travel = '00000000-0000-0000-0000-000000000013';
const _shopping = '00000000-0000-0000-0000-000000000015';
const _fun = '00000000-0000-0000-0000-000000000016';
const _salary = '00000000-0000-0000-0000-000000000001';

void main() {
  testWidgets('store screenshots', (t) async {
    await t.runAsync(() async {
      for (final (family, files) in [
        (bodyFont, ['assets/ui_fonts/Figtree-400.ttf', 'assets/ui_fonts/Figtree-500.ttf', 'assets/ui_fonts/Figtree-600.ttf', 'assets/ui_fonts/Figtree-700.ttf']),
        (displayFont, ['assets/ui_fonts/BricolageGrotesque-700.ttf', 'assets/ui_fonts/BricolageGrotesque-800.ttf']),
        ('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']),
      ]) {
        final loader = FontLoader(family);
        for (final f in files) {
          loader.addFont(rootBundle.load(f));
        }
        await loader.load();
      }
    });
    final db = LocalDb.inMemory();
    final s = localServices(db);
    final now = DateTime.now();
    DateTime ago(int days) => DateTime(now.year, now.month, now.day - days);
    final state = AppState(s.auth);
    await state.refreshUser();
    await state.updateProfile({
      'full_name': 'Asha', 'monthly_income': 60000, 'monthly_expense': 32000, 'emergency_fund_amount': 90000,
      'target_savings_rate': 20, 'current_age': 29, 'is_onboarded': true,
    });

    await s.accounts.create({'name': 'Salary account', 'account_type': 'SAVINGS', 'balance': 42000});
    final acc = (await s.accounts.list()).single['id'];
    Future<void> pay(DateTime d, double amount, String text, String category, {String type = 'EXPENSE'}) =>
        s.transactions.create({'account_id': acc, 'type': type, 'amount': amount, 'date': apiDate(d), 'description': text, 'category_id': category});

    await pay(DateTime(now.year, now.month), 60000, 'Salary', _salary, type: 'INCOME');
    const items = [(240.0, 'Lunch', _food), (640.0, 'Groceries', _food), (180.0, 'Auto', _travel), (1250.0, 'Shoes', _shopping), (420.0, 'Movie', _fun), (95.0, 'Coffee', _food), (860.0, 'Electricity', _bills), (310.0, 'Petrol', _travel), (2100.0, 'Clothes', _shopping)];
    for (var d = 1; d < 120; d++) {
      if (const {0, 4, 5, 6}.contains(d % 7)) continue; // days with no spending
      final (amount, text, category) = items[(d * 5) % items.length];
      await pay(ago(d), amount, text, category);
      if (d % 4 == 0) await pay(ago(d), 150, 'Snacks', _food);
    }
    await pay(now, 120, 'Breakfast', _food);

    for (final (name, amount, source, inDays) in [('House rent', 12000.0, 'BILL', 4), ('Internet', 799.0, 'BILL', 7), ('Bike EMI', 3200.0, 'EMI', 10), ('Music plan', 119.0, 'SUBSCRIPTION', 14), ('Health insurance', 1450.0, 'INSURANCE_PREMIUM', 19)]) {
      await s.schedules.create({
        'account_id': acc, 'description': name, 'flow_type': 'EXPENSE', 'source_type': source, 'amount': amount, 'frequency': 'MONTHLY',
        'interval_count': 1, 'start_date': apiDate(ago(-inDays)),
      });
    }
    for (final (name, type, target, saved, monthly, months) in [('Goa trip', 'VACATION', 50000.0, 30000.0, 5000.0, 5), ('New laptop', 'OTHER', 80000.0, 24000.0, 6000.0, 10)]) {
      await s.goals.create({
        'goal_name': name, 'goal_type': type, 'target_amount': target, 'current_amount': saved, 'priority': 3,
        'allocated_monthly_savings': monthly, 'target_date': apiDate(DateTime(now.year, now.month + months, 1)),
      });
    }
    for (final (name, kind, put, worth) in [('Index fund', 'MUTUAL_FUND', 150000.0, 182000.0), ('Gold', 'COMMODITY_GOLD', 80000.0, 96500.0), ('Shares', 'EQUITY', 60000.0, 71200.0)]) {
      await s.assets.create({'name': name, 'asset_class': kind, 'invested_amount': put, 'current_value': worth});
    }
    final worth = 349700 + ((await s.accounts.list()).single['balance'] as num);
    for (var d = 88; d > 0; d -= 4) {
      final then = ((worth * (1 - d * 0.0021) + (d % 12) * 350) * 100).round();
      db.execute('INSERT OR REPLACE INTO wealth_snapshots (date, net_worth_minor, assets_minor, liabilities_minor, invested_minor, holdings_minor) VALUES (?, ?, ?, 0, 29000000, ?)', [apiDate(ago(d)), then, then, then]);
    }

    final prefs = UiPrefs();
    prefs.done = {'start-closed', 'start-limit'};
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> show(Widget home) async {
      t.view.physicalSize = const Size(392 * 2.5, 760 * 2.5);
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MultiProvider(
          key: UniqueKey(),
          providers: [
            Provider<Services>.value(value: s),
            ChangeNotifierProvider.value(value: state),
            ChangeNotifierProvider(create: (_) => ProStatus(forced: true)),
            ChangeNotifierProvider.value(value: prefs),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.light),
            // Room for the phone's status bar.
            builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(padding: const EdgeInsets.only(top: 30)), child: w!),
            home: home,
          ),
        ),
      ));
      await t.pumpAndSettle();
    }

    Future<void> snap(String name) async {
      expect(t.takeException(), isNull, reason: name);
      final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2.5);
      await t.runAsync(() async => File('$_out/$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List()));
    }

    await show(const HomeShell());
    await snap('home');
    for (final tab in ['Goals', 'Wealth', 'Money']) {
      await t.tap(find.text(tab).last);
      await t.pumpAndSettle();
      await snap(tab.toLowerCase());
    }
    await show(const HeatmapScreen());
    await snap('calendar');
    await show(const SchedulesScreen());
    await snap('bills');

    // Sample bank messages, read by the app's own SMS reader.
    String day(int d) => '${ago(d).day.toString().padLeft(2, '0')}/${ago(d).month}/${ago(d).year % 100}';
    await s.capture!.ingest([
      for (final (d, hour, body) in [
        (3, 10, 'NEFT Inward INR 4,500.00 to A/c XX0000 from SAMPLE STUDIO on ${day(3)}'),
        (2, 19, 'Sent Rs.640.00 From MY BANK A/C *0000 To FRESH MART On ${day(2)} Ref 100000000001'),
        (1, 9, 'Sent Rs.240.00 From MY BANK A/C *0000 To CITY CAFE On ${day(1)} Ref 100000000002'),
        (1, 18, 'Sent Rs.85.00 From MY BANK A/C *0000 To METRO CARD On ${day(1)} Ref 100000000003'),
      ])
        CapturedMessage(source: 'SMS', sender: 'AX-MYBANK', body: body, receivedAt: ago(d).add(Duration(hours: hour))),
    ]);
    for (final p in await s.capture!.pending()) {
      await s.capture!.updatePending(p['id'] as String, {'account_id': acc});
    }
    await show(const ReviewInboxScreen());
    await snap('inbox');
    db.close();
  });
}
