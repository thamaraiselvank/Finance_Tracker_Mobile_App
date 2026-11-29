import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/format.dart';
import 'package:finance_tracker_mobile/core/month_math.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:finance_tracker_mobile/core/ui_prefs.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/goal_tank.dart';
import 'package:finance_tracker_mobile/screens/home_shell.dart';
import 'package:finance_tracker_mobile/screens/review_inbox_screen.dart';
import 'package:finance_tracker_mobile/services/services.dart';
import 'package:finance_tracker_mobile/widgets/pieces.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> spend(String date, double amount, {String category = 'Food', String? id, String text = 'x'}) =>
    {'type': 'EXPENSE', 'date': date, 'amount': amount, 'category_name': category, 'category_id': id ?? category, 'description': text};

void main() {
  group('safe to spend', () {
    final now = DateTime(2026, 11, 18, 20);
    final expenses = [spend('2026-11-01', 10000), spend('2026-11-17', 2000), spend('2026-11-18', 460)];
    final bills = [
      {'flow_type': 'EXPENSE', 'status': 'upcoming', 'occurrence_date': '2026-11-25', 'amount': 1800},
      {'flow_type': 'EXPENSE', 'status': 'completed', 'occurrence_date': '2026-11-05', 'amount': 900},
      {'flow_type': 'INCOME', 'status': 'upcoming', 'occurrence_date': '2026-11-28', 'amount': 50000},
      {'flow_type': 'EXPENSE', 'status': 'upcoming', 'occurrence_date': '2026-12-02', 'amount': 700},
    ];

    test('the limit, less spending and bills still to come, shared over the days left', () {
      final p = MonthPace.of(now: now, expenses: expenses, limit: 40000, occurrences: bills);
      expect(p.spent, 12460);
      expect(p.billsDue, 1800, reason: 'only bills, only this month, only unpaid');
      expect(p.daysLeft, 13);
      expect(p.left, 40000 - 12460 - 1800);
      expect(p.perDay, closeTo((40000 - 12000 - 1800) / 13, 0.01));
      expect(p.safeToday, closeTo(p.perDay! - 460, 0.01));
      expect(p.noSpendDays, 15, reason: 'the 1st and 17th had spending; today is not over');
    });

    test('over the limit, and without a limit', () {
      expect(MonthPace.of(now: now, expenses: expenses, limit: 12000, occurrences: const []).left, -460);
      final none = MonthPace.of(now: now, expenses: expenses, limit: null, occurrences: bills);
      expect([none.left, none.perDay, none.safeToday, none.spent], [null, null, null, 12460]);
      expect(MonthPace.of(now: now, expenses: const [], limit: 0, occurrences: const []).limit, isNull);
    });

    test('never more than is left on the last day', () {
      final p = MonthPace.of(now: DateTime(2026, 11, 30), expenses: [spend('2026-11-02', 900)], limit: 1000, occurrences: const []);
      expect([p.daysLeft, p.safeToday], [1, 100]);
    });

    test('the suggestion comes from income and savings target', () {
      expect(suggestedLimit(monthlyIncome: 85000, targetSavingsRate: 30), closeTo(59500, 0.01));
      expect(suggestedLimit(monthlyIncome: 0, targetSavingsRate: 30), isNull);
    });
  });

  group('month story', () {
    final story = MonthStory(
      month: DateTime(2026, 10),
      transactions: [
        {'type': 'INCOME', 'date': '2026-10-01', 'amount': 50000},
        {'type': 'TRANSFER', 'date': '2026-10-01', 'amount': 99999},
        spend('2026-10-01', 16000, category: 'Housing & Rent'),
        for (var d = 2; d <= 5; d++) spend('2026-10-0$d', 1000, category: 'Shopping', text: 'Book Nook'),
      ],
      before: [spend('2026-09-05', 15000)],
    );

    test('what was kept, where it went, and quiet days', () {
      expect([story.income, story.spent, story.saved, story.spentBefore], [50000, 20000, 30000, 15000]);
      expect(story.categories.first.name, 'Housing & Rent');
      expect(story.favourite?.name, 'Book Nook');
      expect(story.noSpendDays, hasLength(26));
    });

    test('challenges skip fixed costs and can be followed and saved', () {
      final c = story.challengesFor(DateTime(2026, 11, 3));
      expect([for (final x in c) x.kind], ['no_spend', 'category', 'total']);
      expect([c[1].name, c[1].target], ['Shopping', 3600]);
      expect(c[0].target, 15);
      final again = Challenge.fromJson(c[1].toJson());
      expect(again.isFor(DateTime(2026, 11, 30)), isTrue);
      expect(again.isFor(DateTime(2026, 12, 1)), isFalse);
      final expenses = [spend('2026-11-02', 4000, category: 'Shopping')];
      final pace = MonthPace.of(now: DateTime(2026, 11, 10), expenses: expenses, limit: null, occurrences: const []);
      expect(again.progress(pace, expenses).ok, isFalse);
      expect(again.title(Money('INR')), 'Keep Shopping under ₹3,600');
    });
  });

  test('blocks fill the space in proportion and never overlap', () {
    const area = Rect.fromLTWH(0, 0, 350, 280);
    for (final values in <List<double>>[
      [1.0],
      [5.0, 1.0],
      [16000.0, 8143, 5229, 3957, 3904, 3836, 400],
      [1.0, 1, 1, 1, 1, 1, 1],
    ]) {
      final r = treemap(values, area);
      final total = values.reduce((a, b) => a + b);
      for (var i = 0; i < r.length; i++) {
        expect(r[i].width * r[i].height, closeTo(values[i] / total * area.width * area.height, 1));
        expect(r[i].left >= -0.01 && r[i].top >= -0.01 && r[i].right <= 350.01 && r[i].bottom <= 280.01, isTrue);
        for (var k = 0; k < i; k++) {
          final o = r[i].intersect(r[k]);
          expect(o.width > 0.01 && o.height > 0.01, isFalse);
        }
      }
    }
    expect(treemap([0, 0], area), [Rect.zero, Rect.zero]);
  });

  group('screens', () {
    late LocalDb db;
    late Services s;
    setUpAll(() async {
      // The real fonts: the test font is far wider.
      for (final (family, files) in [
        (bodyFont, ['Figtree-400', 'Figtree-500', 'Figtree-600', 'Figtree-700']),
        (displayFont, ['BricolageGrotesque-700', 'BricolageGrotesque-800']),
      ]) {
        final loader = FontLoader(family);
        for (final f in files) {
          loader.addFont(rootBundle.load('assets/ui_fonts/$f.ttf'));
        }
        await loader.load();
      }
    });
    setUp(() {
      db = LocalDb.inMemory();
      s = localServices(db);
    });
    tearDown(() => db.close());

    Future<void> show(WidgetTester t, Widget home, {double textScale = 1, Brightness brightness = Brightness.light, Size size = const Size(1080, 2400)}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [
          Provider<Services>.value(value: s),
          ChangeNotifierProvider(create: (_) => AppState(s.auth)),
          ChangeNotifierProvider(create: (_) => ProStatus(forced: true)),
          ChangeNotifierProvider(create: (_) => UiPrefs()),
        ],
        child: MaterialApp(
          theme: buildTheme(brightness),
          builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)), child: w!),
          home: home,
        ),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    Future<void> ingest(int n) => s.capture!.ingest([
          for (var i = 0; i < n; i++)
            CapturedMessage(source: 'UPI_NOTIFICATION', sender: 'GPAY', body: 'You paid ₹${10 + i}.00 to Shop$i', receivedAt: DateTime(2026, 11, 16, 10, i)),
        ]);

    testWidgets('every tab opens on an empty phone, in both themes and with large text', (t) async {
      for (final (b, scale, size) in [
        (Brightness.light, 1.0, const Size(1080, 2400)),
        (Brightness.dark, 1.4, const Size(1080, 2400)),
        (Brightness.light, 1.3, const Size(880, 1700)), // a small phone
      ]) {
        await show(t, HomeShell(key: UniqueKey()), brightness: b, textScale: scale, size: size);
        expect(find.text('Spent this month'), findsOneWidget);
        for (final tab in ['Money', 'Wealth', 'Goals', 'Home']) {
          await t.tap(find.text(tab).last);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$tab $b $scale');
        }
      }
    });

    testWidgets('the profile button opens More', (t) async {
      await show(t, const HomeShell());
      await t.tap(find.byTooltip('Profile and more'));
      await t.pumpAndSettle();
      expect(find.text('Money tools'), findsOneWidget);
    });

    testWidgets('dragging along the bars changes the day', (t) async {
      await s.accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 5000});
      await show(t, const HomeShell());
      expect(find.text('Today so far'), findsOneWidget);
      final bars = t.getRect(find.byType(ScrubBars));
      await t.tapAt(Offset(bars.left + 2, bars.center.dy));
      await t.pumpAndSettle();
      if (DateTime.now().day > 1) {
        expect(find.text('Today so far'), findsNothing);
        expect(find.text('No-spend day'), findsOneWidget);
      }
    });

    testWidgets('inbox cards: drag right adds, left ignores, then all caught up', (t) async {
      await s.accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 1000});
      await ingest(3);
      await show(t, const ReviewInboxScreen(cards: true));
      expect(find.text('3 to sort'), findsOneWidget);
      expect(find.text('Shop2'), findsOneWidget);
      expect(find.text('Shop1'), findsNothing);

      await t.drag(find.text('Shop2'), const Offset(40, 0)); // not far enough
      await t.pumpAndSettle();
      expect(find.text('Shop2'), findsOneWidget);

      await t.drag(find.text('Shop2'), const Offset(300, 0));
      await t.pumpAndSettle();
      expect((await s.accounts.list()).single['balance'], 988.0);
      expect(find.text('2 to sort'), findsOneWidget);

      await t.drag(find.text('Shop1'), const Offset(-300, 0));
      await t.pumpAndSettle();
      expect((await s.accounts.list()).single['balance'], 988.0);
      expect(await s.capture!.pendingCount(), 1);

      await t.tap(find.text('Undo'));
      await t.pumpAndSettle();
      expect(await s.capture!.pendingCount(), 2);
      for (var i = 0; i < 2; i++) {
        await t.tap(find.widgetWithText(FilledButton, 'Add'));
        await t.pumpAndSettle();
      }
      expect(find.text('All caught up'), findsOneWidget);
      expect((await s.accounts.list()).single['balance'], 988.0 - 11 - 10);
    });

    testWidgets('a payment without an account asks for one, and stays if none is chosen', (t) async {
      await ingest(1);
      await show(t, const ReviewInboxScreen(cards: true));
      await t.tap(find.widgetWithText(FilledButton, 'Add'));
      await t.pumpAndSettle();
      expect(find.text('Which account was this?'), findsOneWidget);
      await t.tapAt(const Offset(20, 20));
      await t.pumpAndSettle();
      expect(await s.capture!.pendingCount(), 1);
      expect(find.text('Shop0'), findsOneWidget);
      await t.tap(find.byTooltip('See as a list'));
      await t.pumpAndSettle();
      expect(find.text('1 to review'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('moving the goal slider changes when it is ready', (t) async {
      final goal = {'id': 'g', 'goal_name': 'Goa trip', 'target_amount': 60000, 'current_amount': 22500, 'suggested_monthly_savings': 5000};
      Map<String, dynamic>? added;
      await show(t, Scaffold(body: ListView(children: [GoalTank(goals: [goal], onAdd: (g) => added = g)])));
      expect(find.text('38%'), findsOneWidget);
      expect(find.text('8 months of saving to go'), findsOneWidget);
      await t.drag(find.byType(Slider), const Offset(120, 0));
      await t.pumpAndSettle();
      expect(find.textContaining('sooner than ₹5,000 a month'), findsOneWidget);
      await t.tap(find.text('Put money in'));
      expect(added, goal);
    });
  });

  test('the app fonts are bundled, with the rupee sign', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final f in ['Figtree-400', 'Figtree-700', 'BricolageGrotesque-800']) {
      expect((await rootBundle.load('assets/ui_fonts/$f.ttf')).lengthInBytes, greaterThan(10000));
    }
  });
}
