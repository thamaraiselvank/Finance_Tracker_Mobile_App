import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:finance_tracker_mobile/core/ui_prefs.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_impulse.dart';
import 'package:finance_tracker_mobile/local/local_insights.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/impulse_jail_screen.dart';
import 'package:finance_tracker_mobile/services/errors.dart';
import 'package:finance_tracker_mobile/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  group('jail on the phone', () {
    late LocalDb db;
    var now = DateTime(2026, 12, 3, 10);
    late LocalImpulseService jail;
    setUp(() {
      db = LocalDb.inMemory();
      now = DateTime(2026, 12, 3, 10);
      jail = LocalImpulseService(db, now: () => now);
    });
    tearDown(() => db.close());

    test('an item waits, then is free to decide', () async {
      final item = await jail.jail({'name': ' Sneakers ', 'amount': 4999, 'hours': 24, 'note': 'Saw an ad'});
      expect([item['name'], item['amount'], item['status'], item['free']], ['Sneakers', 4999.0, 'JAILED', false]);
      expect(item['release_at'], DateTime(2026, 12, 4, 10));
      now = DateTime(2026, 12, 4, 10);
      expect((await jail.list()).single['free'], true);
      expect((await jail.summary())['free'], 1);
    });

    test('letting go counts as kept; buying does not', () async {
      final a = await jail.jail({'name': 'Headphones', 'amount': 3000, 'hours': 72});
      final b = await jail.jail({'name': 'Jacket', 'amount': 2000, 'hours': 24});
      final c = await jail.jail({'name': 'Watch', 'amount': 8000, 'hours': 168});
      await jail.decide(a['id'], bought: false);
      await jail.decide(b['id'], bought: true);
      await jail.decide(c['id'], bought: false);
      final s = await jail.summary();
      expect([s['jailed'], s['let_go'], s['bought'], s['kept'], s['kept_this_month']], [0, 2, 1, 11000.0, 11000.0]);
      expect(s['best'], {'name': 'Watch', 'amount': 8000.0});
      expect(() => jail.decide(a['id'], bought: true), throwsA(isA<ServiceException>()));

      await jail.undo(c['id']);
      expect((await jail.summary())['kept'], 3000.0);
      expect((await jail.list()).first['name'], 'Watch', reason: 'waiting items come first');

      now = DateTime(2027, 1, 2);
      expect((await jail.summary())['kept_this_month'], 0.0);
      await jail.delete(c['id']);
      expect(await jail.list(), hasLength(2));
    });

    test('checks what it is given', () async {
      expect(() => jail.jail({'name': ' ', 'amount': 10, 'hours': 24}), throwsA(isA<ServiceException>()));
      expect(() => jail.jail({'name': 'x', 'amount': 0, 'hours': 24}), throwsA(isA<ServiceException>()));
      expect(() => jail.jail({'name': 'x', 'amount': 10, 'hours': 0}), throwsA(isA<ServiceException>()));
      expect(() => jail.decide('nope', bought: false), throwsA(isA<NotFoundException>()));
    });

    test('a reminder when time is up', () async {
      await jail.jail({'name': 'Gaming chair', 'amount': 12000, 'hours': 72});
      final all = InsightEngine(db, now).reminders().where((r) => r['kind'] == 'jail').toList();
      final id = (await jail.list()).single['id'];
      Json byKey(String k) => all.singleWhere((r) => r['key'] == '$k:$id');
      final r = byKey('jail');
      expect(r['title'], 'Time’s up for Gaming chair');
      expect(DateTime.parse(r['at'] as String), DateTime(2026, 12, 6, 10));
      expect(r['target'], 'jail:$id');
      expect(r['actions'], ['buy', 'letgo']);
      expect(notificationKinds.containsKey('jail'), isTrue);
      // Halfway (22:00 is late, so 19:00 that evening), with only "Let it go".
      final mid = byKey('jail-mid');
      expect(DateTime.parse(mid['at'] as String), DateTime(2026, 12, 4, 19));
      expect(mid['title'], 'Still thinking about Gaming chair?');
      expect(mid['actions'], ['letgo']);
      // Then a day and three days after, if still not decided.
      expect(DateTime.parse(byKey('jail-late1')['at'] as String), DateTime(2026, 12, 7, 19));
      expect(DateTime.parse(byKey('jail-late3')['at'] as String), DateTime(2026, 12, 9, 19));
    });

    test('a short wait gets no halfway nudge', () async {
      await jail.jail({'name': 'Snacks', 'amount': 300, 'hours': 24});
      final keys = InsightEngine(db, now).reminders().where((r) => r['kind'] == 'jail').map((r) => (r['key'] as String).split(':').first);
      expect(keys, ['jail', 'jail-late1', 'jail-late3']);
    });

    test('waiting times in words', () {
      expect(waitLeft(const Duration(days: 2, hours: 5)), '2 days, 5 hours');
      expect(waitLeft(const Duration(days: 1)), '1 day');
      expect(waitLeft(const Duration(hours: 3, minutes: 1)), '3 hours, 1 minute');
      expect(waitLeft(const Duration(minutes: 12)), '12 minutes');
      expect(waitLeft(const Duration(seconds: 20)), 'less than a minute');
    });
  });

  group('screen', () {
    late LocalDb db;
    late Services s;
    setUp(() {
      db = LocalDb.inMemory();
      s = localServices(db);
    });
    tearDown(() => db.close());

    Future<void> show(WidgetTester t, {bool pro = true}) async {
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
        child: MaterialApp(theme: buildTheme(Brightness.light), home: const ImpulseJailScreen()),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    testWidgets('lock something up from the sheet', (t) async {
      await show(t);
      expect(find.text('How it works'), findsOneWidget);
      await t.tap(find.text('Lock something up'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextFormField, 'What do you want to buy?'), 'Smart watch');
      await t.enterText(find.widgetWithText(TextFormField, 'Price'), '7500');
      await t.tap(find.text('3 days'));
      await t.pump();
      await t.tap(find.text('Put it in jail'));
      await t.pumpAndSettle();
      expect(find.text('Smart watch'), findsOneWidget);
      expect(find.textContaining('Free in 2 days, 23 hours'), findsOneWidget);
      expect((await s.impulse!.list()).single['hours'], 72);
    });

    testWidgets('time is up: let it go, keep the money, undo', (t) async {
      final past = DateTime.now().subtract(const Duration(days: 2)).toUtc();
      db.execute('INSERT INTO impulse_items (id, name, amount_minor, hours, jailed_at, release_at) VALUES (?, ?, ?, ?, ?, ?)',
          ['a', 'Concert tickets', 450000, 24, past.toIso8601String(), past.add(const Duration(hours: 24)).toIso8601String()]);
      await show(t);
      expect(find.text('Time’s up. Do you still want it?'), findsOneWidget);
      await t.tap(find.text('Let it go'));
      await t.pumpAndSettle();
      expect(find.textContaining('stays with you'), findsOneWidget);
      expect(find.text('Decided'), findsOneWidget);
      expect((await s.impulse!.summary())['kept'], 4500.0);
      await t.tap(find.text('Undo'));
      await t.pumpAndSettle();
      expect(find.text('Time’s up. Do you still want it?'), findsOneWidget);
      expect((await s.impulse!.summary())['kept'], 0.0);
    });

    testWidgets('Home card: decide a ready one without opening the jail', (t) async {
      final past = DateTime.now().subtract(const Duration(days: 2)).toUtc();
      db.execute('INSERT INTO impulse_items (id, name, amount_minor, hours, jailed_at, release_at) VALUES (?, ?, ?, ?, ?, ?)',
          ['a', 'Concert tickets', 450000, 24, past.toIso8601String(), past.add(const Duration(hours: 24)).toIso8601String()]);
      final summary = await s.impulse!.summary(), items = await s.impulse!.list();
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [
          Provider<Services>.value(value: s),
          ChangeNotifierProvider(create: (_) => AppState(s.auth)),
          ChangeNotifierProvider(create: (_) => ProStatus(forced: true)),
        ],
        child: MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: JailCard(summary: summary, items: items))),
      ));
      await t.pumpAndSettle();
      expect(find.text('Time’s up. Still want it?'), findsOneWidget);
      expect(find.text('Buy it'), findsOneWidget);
      await t.tap(find.text('Let it go'));
      await t.pumpAndSettle();
      expect(find.textContaining('stays with you'), findsOneWidget);
      expect((await s.impulse!.summary())['kept'], 4500.0);
    });

    testWidgets('free version: three at a time', (t) async {
      for (var i = 0; i < FreeLimits.jailed; i++) {
        await s.impulse!.jail({'name': 'Thing $i', 'amount': 100, 'hours': 24});
      }
      await show(t, pro: false);
      await t.tap(find.text('Lock something up'));
      await t.pumpAndSettle();
      expect(find.textContaining('Free version: up to ${FreeLimits.jailed}'), findsOneWidget);
    });

    testWidgets('Home card says what is waiting', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [ChangeNotifierProvider(create: (_) => AppState(s.auth))],
        child: MaterialApp(
          home: Scaffold(
            body: Column(children: [
              JailCard(summary: const {'jailed': 1, 'free': 0, 'kept': 500}, items: [
                {'id': 'x', 'name': 'Headphones', 'amount': 3000, 'status': 'JAILED', 'free': false,
                 'jailed_at': DateTime.now().subtract(const Duration(hours: 10)), 'release_at': DateTime.now().add(const Duration(hours: 62))},
              ]),
              const JailCard(summary: {'jailed': 0, 'free': 0, 'kept': 0}),
            ]),
          ),
        ),
      ));
      expect(find.textContaining('1 waiting'), findsOneWidget);
      expect(find.text('Headphones'), findsOneWidget);
      expect(find.textContaining('Free in 3 days'), findsOneWidget);
      expect(find.text('Buy it'), findsNothing); // only once its time is up
      expect(find.text('Want something? Make it wait a day before you buy.'), findsOneWidget);
      expect(find.text('Put something in jail'), findsOneWidget);
    });
  });
}
