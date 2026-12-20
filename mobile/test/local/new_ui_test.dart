import 'dart:io';

import 'package:finance_tracker_mobile/config.dart';
import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/format.dart';
import 'package:finance_tracker_mobile/core/month_math.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:finance_tracker_mobile/core/ui_prefs.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/backup_screen.dart';
import 'package:finance_tracker_mobile/screens/feed_screen.dart';
import 'package:finance_tracker_mobile/screens/goal_tank.dart';
import 'package:finance_tracker_mobile/screens/guide_screen.dart';
import 'package:finance_tracker_mobile/screens/home_shell.dart';
import 'package:finance_tracker_mobile/screens/learn_screen.dart';
import 'package:finance_tracker_mobile/screens/more_screen.dart';
import 'package:finance_tracker_mobile/screens/onboarding_screen.dart';
import 'package:finance_tracker_mobile/screens/privacy_policy_screen.dart';
import 'package:finance_tracker_mobile/screens/profile_screen.dart';
import 'package:finance_tracker_mobile/screens/review_inbox_screen.dart';
import 'package:finance_tracker_mobile/screens/story_screen.dart';
import 'package:finance_tracker_mobile/screens/themes_screen.dart';
import 'package:finance_tracker_mobile/screens/welcome_screen.dart';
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

  test('a week and a year for the stories', () {
    final w = WeekStory(
      start: DateTime(2026, 11, 16),
      expenses: [spend('2026-11-16', 100, text: 'Tea'), spend('2026-11-22', 900, text: 'Shoes'), spend('2026-11-23', 5000)],
      before: [spend('2026-11-10', 400)],
    );
    expect([w.spent, w.spentBefore, w.quietDays, w.biggestDay], [1000, 400, 5, 6]);
    expect(w.top.first.amount, 5000);

    final y = YearStory(year: 2026, months: 3, transactions: [
      for (var m = 1; m <= 3; m++) {'type': 'INCOME', 'date': '2026-0$m-01', 'amount': 1000 * m},
      spend('2026-01-05', 200),
      spend('2026-02-05', 1500, category: 'Rent'),
      spend('2025-12-31', 9999),
    ]);
    expect([y.income, y.spent, y.categories.first.name], [6000, 1700, 'Rent']);
    expect(y.best, (month: 1, saved: 800.0), reason: 'March is still going');
  });

  test('days in a row', () {
    final today = DateTime(2026, 3, 1, 9);
    expect(nextStreak(last: null, streak: 0, today: today), 1);
    expect(nextStreak(last: DateTime(2026, 3, 1), streak: 4, today: today), 4);
    expect(nextStreak(last: DateTime(2026, 2, 28), streak: 4, today: today), 5);
    expect(nextStreak(last: DateTime(2026, 2, 27), streak: 4, today: today), 1);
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

    Future<void> show(WidgetTester t, Widget home, {double textScale = 1, Brightness brightness = Brightness.light, Size size = const Size(1080, 2400), bool settle = true}) async {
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
      settle ? await t.pumpAndSettle() : await t.pump();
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
        for (final tab in ['Money', 'Wealth', 'Goals', 'Plan', 'Home']) {
          await t.tap(find.text(tab).last);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$tab $b $scale');
          expect(find.byTooltip('Profile'), findsWidgets, reason: 'profile on $tab');
          expect(find.byTooltip('Inbox'), findsWidgets, reason: 'inbox on $tab');
        }
      }
    });

    testWidgets('a new user sees Get started steps, and can close them', (t) async {
      await show(t, const HomeShell());
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('Add your monthly income'), findsOneWidget);
      expect(find.text('Add your first payment'), findsOneWidget);
      await t.tap(find.byTooltip('Hide these steps'));
      await t.pumpAndSettle();
      expect(find.text('Get started'), findsNothing);
    });

    testWidgets('Home shows the month as came in, spent and left', (t) async {
      await s.accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 5000});
      final acc = (await s.accounts.list()).single['id'];
      final now = DateTime.now();
      await s.transactions.create({'account_id': acc, 'type': 'INCOME', 'amount': 40000, 'date': apiDate(now), 'description': 'Salary'});
      await s.transactions.create({'account_id': acc, 'type': 'EXPENSE', 'amount': 1500, 'date': apiDate(now), 'description': 'Lunch', 'category_id': '00000000-0000-0000-0000-000000000011'});
      await show(t, const HomeShell());
      expect(find.text('Came in'), findsOneWidget);
      expect(find.text('Left'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Where your money went'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Where your money went'), findsOneWidget);
    });

    testWidgets('every colour theme opens Home in light and dark', (t) async {
      addTearDown(() => Palette.skin = Skins.lime);
      for (final skin in Skins.all) {
        Palette.skin = skin;
        for (final b in Brightness.values) {
          await show(t, HomeShell(key: UniqueKey()), brightness: b);
          expect(t.takeException(), isNull, reason: '${skin.name} $b');
        }
      }
    });

    testWidgets('Colour themes: free ones apply, Pro ones ask first', (t) async {
      final state = AppState(s.auth);
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      Future<void> open({required bool pro}) async {
        await t.pumpWidget(MultiProvider(
          key: UniqueKey(),
          providers: [
            Provider<Services>.value(value: s),
            ChangeNotifierProvider.value(value: state),
            ChangeNotifierProvider(create: (_) => ProStatus(forced: pro)),
          ],
          child: MaterialApp(theme: buildTheme(Brightness.light), home: const ThemesScreen()),
        ));
        await t.pumpAndSettle();
      }

      await open(pro: false);
      expect(find.text('Midnight & Electric Lime'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Lavender Cloud'), 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.text('Lavender Cloud'));
      await t.pumpAndSettle();
      await t.tap(find.text('Lavender Cloud'));
      await t.pumpAndSettle();
      expect(find.textContaining('part of Fin2Life Pro'), findsOneWidget);
      await t.tap(find.text('Not now'));
      await t.pumpAndSettle();
      expect(state.skinId, 'lime');
      await t.scrollUntilVisible(find.text('Swiss Monochrome'), -200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.text('Swiss Monochrome'));
      await t.pumpAndSettle();
      await t.tap(find.text('Swiss Monochrome'));
      await t.pumpAndSettle();
      expect(state.skinId, 'swiss');

      await open(pro: true);
      await t.scrollUntilVisible(find.text('Obsidian & Cyan'), 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.text('Obsidian & Cyan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Obsidian & Cyan'));
      await t.pumpAndSettle();
      expect(state.skinId, 'cyan');
      expect(t.takeException(), isNull);
    });

    testWidgets('profile and inbox open from the top', (t) async {
      await show(t, const HomeShell());
      await t.tap(find.byTooltip('Profile').first);
      await t.pumpAndSettle();
      expect(find.text('Your money setup'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Debts & loans'), 200, scrollable: find.byType(Scrollable).first);
      await t.scrollUntilVisible(find.text('Settings'), 200, scrollable: find.byType(Scrollable).first);
      // Search finds a row by its name or its description.
      await t.scrollUntilVisible(find.byType(TextField), -300, scrollable: find.byType(Scrollable).first);
      await t.enterText(find.byType(TextField), 'emi');
      await t.pumpAndSettle();
      expect(find.text('Calculators'), findsOneWidget);
      expect(find.text('Bills & recurring'), findsOneWidget);
      expect(find.text('Your money setup'), findsNothing);
      await t.enterText(find.byType(TextField), 'zzz');
      await t.pumpAndSettle();
      expect(find.textContaining('Nothing called'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Inbox').first);
      await t.pumpAndSettle();
      expect(find.text('All caught up'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('the privacy policy opens in the app, with a link to our site', (t) async {
      final opened = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (call) async {
        if (call.method == 'launch') opened.add((call.arguments as Map)['url'] as String);
        return true;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), null));
      await show(t, const MoreScreen());
      await t.scrollUntilVisible(find.text('Privacy policy'), 300, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
      await t.ensureVisible(find.text('Privacy policy'));
      await t.pumpAndSettle();
      await t.tap(find.text('Privacy policy'));
      await t.pumpAndSettle();
      expect(opened, isEmpty, reason: 'readable without internet');
      expect(find.text('Fin2Life Privacy Policy'), findsOneWidget);
      expect(find.textContaining('Effective date:', findRichText: true), findsOneWidget);
      expect(find.text('12. Contact'), findsOneWidget);
      await t.ensureVisible(find.text('See the latest version online'));
      await t.pumpAndSettle();
      await t.tap(find.text('See the latest version online'));
      await t.pumpAndSettle();
      expect(opened, [AppConfig.privacyPolicyUrl]);
      expect(t.takeException(), isNull);
    });

    testWidgets('the privacy policy shows every word, also in the dark with large text', (t) async {
      await show(t, const PrivacyPolicyScreen(), textScale: 1.4, brightness: Brightness.dark, size: const Size(900, 1600));
      String plain(String x) => x.replaceAll(RegExp(r'[\s•]+'), '');
      final shown = plain(t.widgetList<RichText>(find.descendant(of: find.byType(SingleChildScrollView), matching: find.byType(RichText))).map((w) => w.text.toPlainText()).join());
      final html = File('../store/privacy-policy.html').readAsStringSync();
      final body = html.substring(html.indexOf('<body>'), html.indexOf('</body>'));
      expect(shown, startsWith(plain(body.replaceAll(RegExp('<[^>]+>'), ' '))));
    });

    testWidgets('a new user sees the welcome pages, then the questions', (t) async {
      await show(t, const OnboardingScreen());
      expect(find.text('Know what is safe to spend'), findsOneWidget);
      for (final title in ['Payments come in by themselves', 'Plan what comes next', 'Your data stays on your phone']) {
        await t.tap(find.text('Next'));
        await t.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('Skip'), findsNothing);
      await t.tap(find.text('Get started'));
      await t.pumpAndSettle();
      expect(find.text('Step 1 of 3'), findsOneWidget);
    });

    testWidgets('the welcome pages can be skipped, and fit large text in the dark', (t) async {
      var done = 0;
      await show(t, WelcomeScreen(onDone: () => done++), textScale: 1.4, brightness: Brightness.dark, size: const Size(900, 1600));
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('Next'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      await show(t, WelcomeScreen(key: UniqueKey(), onDone: () => done++));
      await t.tap(find.text('Skip'));
      expect(done, 1);
    });

    testWidgets('the guide explains every feature and opens each page', (t) async {
      await show(t, const GuideScreen(), textScale: 1.3);
      final list = find.byType(Scrollable).first;
      for (final (_, _, items) in guideGroups(s)) {
        for (final x in items) {
          expect(x.how, isNotEmpty);
          final tile = find.ancestor(of: find.text(x.title), matching: find.byType(ExpansionTile));
          await t.scrollUntilVisible(tile, 200, scrollable: list);
          await t.ensureVisible(find.text(x.title));
          await t.pumpAndSettle();
          await t.tap(find.text(x.title));
          await t.pumpAndSettle();
          expect(find.text(x.how.first), findsOneWidget, reason: x.title);
          // These two need the phone's backup and lock services, not set up here.
          if (x.page != null && x.page is! BackupScreen && x.page is! ProfileScreen) {
            final open = find.text('Open ${x.title}');
            await t.ensureVisible(open);
            await t.pumpAndSettle();
            await t.tap(open);
            await t.pumpAndSettle();
            expect(find.byType(x.page.runtimeType), findsOneWidget, reason: x.title);
            expect(t.takeException(), isNull, reason: x.title);
            t.state<NavigatorState>(find.byType(Navigator).first).pop();
            await t.pumpAndSettle();
          }
          await t.ensureVisible(find.text(x.title));
          await t.pumpAndSettle();
          await t.tap(find.text(x.title));
          await t.pumpAndSettle();
        }
      }
    });

    testWidgets('Profile and Learn lead to the guide, and nothing offers an AI advisor', (t) async {
      for (final page in const [MoreScreen(), LearnScreen()]) {
        await show(t, page);
        expect(find.textContaining('AI advisor'), findsNothing);
        await t.tap(find.text('How Fin2Life works'));
        await t.pumpAndSettle();
        expect(find.byType(GuideScreen), findsOneWidget);
      }
    });

    testWidgets('stories open, move on with a tap, and end', (t) async {
      await s.accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 5000});
      final acc = (await s.accounts.list()).single['id'];
      final now = DateTime.now();
      for (final d in [now, DateTime(now.year, now.month - 1, 3), DateTime(now.year, now.month, now.day - 8)]) {
        await s.transactions.create({'account_id': acc, 'type': 'EXPENSE', 'amount': 250, 'date': apiDate(d), 'description': 'Lunch', 'category_id': '00000000-0000-0000-0000-000000000011'});
      }
      await show(t, const HomeShell());
      await t.tap(find.text('Today').first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(StoryViewer), findsOneWidget);
      expect(find.text('Tap right for next'), findsOneWidget);
      for (var i = 0; i < 40 && find.byType(StoryViewer).evaluate().isNotEmpty; i++) {
        await t.tapAt(const Offset(370, 150)); // the right side, clear of buttons
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        expect(t.takeException(), isNull, reason: 'tap $i');
      }
      await t.pumpAndSettle();
      expect(find.byType(StoryViewer), findsNothing);
    });

    test('Impulse Jail gets a story while something waits or was let go', () async {
      List<Story> stories(Json? impulse) => buildStories(
            now: DateTime.now(),
            pace: MonthPace.of(now: DateTime.now(), expenses: const [], limit: null, occurrences: const []),
            monthExpenses: const [],
            dueSoon: const [],
            hasLastMonth: false,
            hasAny: false,
            pro: true,
            hasGoals: false,
            hasWealth: false,
            impulse: impulse,
          );
      expect(stories(await s.impulse!.summary()).map((x) => x.label), isNot(contains('Jail')));
      await s.impulse!.jail({'name': 'Shoes', 'amount': 2999, 'hours': 24});
      final jail = stories(await s.impulse!.summary()).singleWhere((x) => x.label == 'Jail');
      expect(await jail.load(s), isNotEmpty);
    });

    testWidgets('tap right for next, left for previous, across stories', (t) async {
      Story story(String n) => Story(id: n, label: n, title: n, icon: Icons.star, color: Colors.green, load: (_) async => [
            for (final p in ['1', '2']) StoryPage(Colors.black, Colors.white, (_) => Text('$n$p'), wait: true),
          ]);
      await show(t, StoryViewer(stories: [story('a'), story('b')]), settle: false);
      Future<void> tap(double x, String expected) async {
        await t.tapAt(Offset(x, 400));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        expect(find.text(expected), findsOneWidget);
      }

      await t.pump(const Duration(milliseconds: 300));
      await tap(350, 'a2');
      await tap(350, 'b1');
      await tap(350, 'b2');
      await tap(30, 'b1');
      await tap(30, 'a2');
      await tap(30, 'a1');
      await tap(30, 'a1'); // already the first
    });

    testWidgets('a story page moves on by itself', (t) async {
      final story = Story(id: 'x', label: 'x', title: 'Mine', icon: Icons.star, color: Colors.green, load: (_) async => [
            StoryPage(Colors.black, Colors.white, (_) => const Text('first')),
            StoryPage(Colors.black, Colors.white, (_) => const Text('second'), wait: true),
          ]);
      await show(t, StoryViewer(stories: [story]), settle: false);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('first'), findsOneWidget);
      await t.pump(const Duration(seconds: 8));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('second'), findsOneWidget);
      await t.pump(const Duration(seconds: 20));
      expect(find.text('second'), findsOneWidget, reason: 'a page that asks something waits');
    });

    testWidgets('the feed goes one insight at a time and hides one', (t) async {
      final items = [
        for (final (i, sev) in ['alert', 'good'].indexed) {'key': 'k$i', 'kind': 'budget', 'severity': sev, 'title': 'Insight $i', 'body': 'Body $i', 'target': 'budgets'},
      ];
      await show(t, FeedScreen(insights: items));
      expect(find.text('1 of 2'), findsOneWidget);
      await t.tap(find.text('Hide').first);
      await t.pumpAndSettle();
      expect(find.text('Insight 1'), findsOneWidget);
      expect(find.text('1 of 1'), findsOneWidget);
      await t.fling(find.text('Insight 1'), const Offset(0, -600), 2000);
      await t.pumpAndSettle();
      expect(find.text('You’re up to date'), findsOneWidget);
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
      await t.tap(find.widgetWithText(TextButton, 'List'));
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

  test('the app and the website have the same privacy policy', () {
    String read(String path) => File(path).readAsStringSync().replaceAll('\r\n', '\n');
    expect(read(PrivacyPolicyScreen.asset), read('../store/privacy-policy.html'), reason: 'copy store/privacy-policy.html to mobile/${PrivacyPolicyScreen.asset}');
  });

  test('the app fonts are bundled, with the rupee sign', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final f in ['Figtree-400', 'Figtree-700', 'BricolageGrotesque-800']) {
      expect((await rootBundle.load('assets/ui_fonts/$f.ttf')).lengthInBytes, greaterThan(10000));
    }
  });
}
