import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/month_math.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:finance_tracker_mobile/core/ui_prefs.dart';
import 'package:finance_tracker_mobile/core/wrapped.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/story_screen.dart';
import 'package:finance_tracker_mobile/services/services.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> spend(String date, double amount, {String category = 'Food & Dining', String text = 'x'}) =>
    {'type': 'EXPENSE', 'date': date, 'amount': amount, 'category_name': category, 'category_id': category, 'description': text};

Map<String, dynamic> earn(double amount) => {'type': 'INCOME', 'date': '2026-10-01', 'amount': amount};

MonthStory month(List<Map<String, dynamic>> tx, {List<Map<String, dynamic>> before = const []}) => MonthStory(month: DateTime(2026, 10), transactions: tx, before: before);

/// Spending on every day of October 2026, so no quiet days.
List<Map<String, dynamic>> daily(double each, {String category = 'Groceries'}) => [
      for (var d = 1; d <= 31; d++) spend('2026-10-${d.toString().padLeft(2, '0')}', each, category: category),
    ];

String rupees(double v) => '₹${v.round()}';

void main() {
  group('life in hours', () {
    test('hourly pay from income and a working week', () {
      // 48 hours a week is 208 hours a month.
      expect(hourlyPay(monthlyIncome: 52000, hoursPerWeek: 48), closeTo(250, 0.01));
      expect(hourlyPay(monthlyIncome: 0, hoursPerWeek: 48), isNull);
      expect(hourlyPay(monthlyIncome: 50000, hoursPerWeek: 0), isNull);
    });

    test('minutes, hours and working days', () {
      expect(workTime(50, 250), '12 minutes');
      expect(workTime(1, 250), '1 minute');
      expect(workTime(250, 250), '1 hour');
      expect(workTime(800, 250), '3 hours', reason: '3.2 rounds to the nearest half');
      expect(workTime(875, 250), '3.5 hours');
      expect(workTime(4000, 250), '2 working days', reason: '16 hours, 8 a day');
      expect(workTime(250 * 8 * 25, 250), '25 working days');
    });
  });

  group('personality', () {
    test('spent more than earned comes first', () {
      expect(personalityOf(month([earn(10000), ...daily(500)])).name, 'The Main Character');
    });

    test('a big saver', () {
      expect(personalityOf(month([earn(100000), ...daily(500)])).name, 'The Silent Saver');
    });

    test('many quiet days', () {
      expect(personalityOf(month([spend('2026-10-02', 300), spend('2026-10-20', 300, category: 'Groceries')])).name, 'The Monk');
    });

    test('food and shopping', () {
      final food = month([...daily(100), for (var d = 1; d <= 9; d++) spend('2026-10-0$d', 1000)]);
      expect(personalityOf(food).name, 'The Foodie');
      final shop = month([...daily(100), for (var d = 1; d <= 9; d++) spend('2026-10-0$d', 1000, category: 'Shopping')]);
      expect(personalityOf(shop).name, 'The Cart Champion');
    });

    test('one big payment, weekends, small taps, and the fallback', () {
      expect(personalityOf(month([...daily(100), spend('2026-10-15', 3000, category: 'Electronics', text: 'Phone')])).name, 'The Big-Ticket Buyer');
      // October 2026: the 3rd, 10th, 17th, 24th and 31st are Saturdays.
      final weekend = month([...daily(100), for (final d in ['03', '04', '10', '11', '17']) spend('2026-10-$d', 700, category: 'Groceries')]);
      expect(personalityOf(weekend).name, 'The Weekend Warrior');
      expect(personalityOf(month(daily(50))).name, 'The UPI Tapper');
      expect(personalityOf(month([earn(10000), ...daily(300)])).name, 'The Free Spirit');
    });

    test('a balanced month', () {
      expect(personalityOf(month([earn(40000), ...daily(1000)])).name, 'The Steady Planner');
    });
  });

  group('roast', () {
    test('picks the most telling lines, at most three', () {
      final s = month(
        [earn(15000), ...daily(100), for (var i = 0; i < 8; i++) spend('2026-10-${(i + 1).toString().padLeft(2, '0')}', 2000, text: 'Swiggy')],
        before: [spend('2026-09-05', 5000)],
      );
      final lines = roastLines(s, rupees);
      expect(lines, hasLength(3));
      expect(lines[0], contains('more than you earned'));
      expect(lines[1], contains('went up'));
      expect(lines[2], contains('Food took'));
    });

    test('amounts go through the formatter (so hidden amounts stay hidden)', () {
      final lines = roastLines(month(daily(50)), (_) => '••••', max: 10);
      expect(lines.firstWhere((l) => l.contains('tiny payments')), contains('••••'));
      expect(lines.any((l) => l.contains('never got a day off')), isTrue);
    });

    test('a good month gets a kind line', () {
      expect(roastLines(month([earn(100000), for (final d in ['05', '12', '19']) spend('2026-10-$d', 2000, category: 'Groceries')]), rupees).single, contains('nothing to roast'));
      expect(roastLines(month([for (final d in ['05', '12', '19']) spend('2026-10-$d', 300, category: 'Groceries')]), rupees).single, contains('Very hard to roast'));
    });
  });

  group('wrapped pages', () {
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

    final story = month([earn(60000), ...daily(400), spend('2026-10-15', 9000, category: 'Shopping', text: 'New shoes')], before: [spend('2026-09-05', 10000)]);

    test('the new pages come only when there is spending', () {
      final now = DateTime(2026, 11, 2);
      expect(monthPages(story, now).length, 7);
      expect(monthPages(story, now, hourly: 290).length, 8);
      expect(monthPages(month([earn(5000)]), now, hourly: 290).length, 3, reason: 'no roast, personality or card for an empty month');
    });

    testWidgets('every page opens, and the card shows no amounts', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      final pages = monthPages(story, DateTime(2026, 11, 2), hourly: 290);
      await t.pumpWidget(MultiProvider(
        providers: [
          Provider<Services>.value(value: s),
          ChangeNotifierProvider(create: (_) => AppState(s.auth)),
          ChangeNotifierProvider(create: (_) => ProStatus(forced: true)),
          ChangeNotifierProvider(create: (_) => UiPrefs()),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: StoryViewer(stories: [Story(id: 'm', label: 'October', title: 'Your October, wrapped', icon: Icons.star, color: Colors.blue, load: (_) async => pages)]),
        ),
      ));
      await t.pump(const Duration(milliseconds: 300));
      final seen = <String>[];
      for (var i = 0; i < pages.length; i++) {
        await t.pump(const Duration(seconds: 2));
        expect(t.takeException(), isNull, reason: 'page $i');
        for (final text in ['Your month in hours of work', 'Roast time', 'Your money personality this month', 'Share my Wrapped']) {
          if (find.text(text).evaluate().isNotEmpty) seen.add(text);
        }
        if (find.text('Share my Wrapped').evaluate().isNotEmpty) {
          final card = find.byType(WrappedCard);
          expect(card, findsOneWidget);
          final words = find.descendant(of: card, matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').join(' ');
          expect(words, isNot(contains('₹')));
          expect(words, contains('of income kept'));
        }
        await t.tapAt(const Offset(370, 150));
        await t.pump();
      }
      expect(seen.toSet(), {'Your month in hours of work', 'Roast time', 'Your money personality this month', 'Share my Wrapped'});
    });
  });
}
