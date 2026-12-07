import 'package:finance_tracker_mobile/core/app_state.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:finance_tracker_mobile/local/local_db.dart';
import 'package:finance_tracker_mobile/local/local_services.dart';
import 'package:finance_tracker_mobile/screens/categories_screen.dart';
import 'package:finance_tracker_mobile/screens/money_screen.dart';
import 'package:finance_tracker_mobile/services/errors.dart';
import 'package:finance_tracker_mobile/services/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const food = '00000000-0000-0000-0000-000000000011';

void main() {
  late LocalDb db;
  late Services s;
  setUp(() {
    db = LocalDb.inMemory();
    s = localServices(db);
  });
  tearDown(() => db.close());

  Future<Json> category(String id) async => (await s.categories.list()).firstWhere((c) => c['id'] == id);
  Matcher says(String text) => throwsA(isA<ServiceException>().having((e) => e.message, 'message', contains(text)));

  test('add, rename and use a category with subcategories', () async {
    final id = await s.categories.create(name: '  Pet   care ', type: 'EXPENSE', color: '#2F66C4');
    final sub = await s.categories.createSubcategory(id, 'Vet');
    var c = await category(id);
    expect([c['name'], c['is_system'], c['color']], ['Pet care', false, '#2F66C4']);
    expect([for (final x in c['subcategories'] as List) x['name']], ['Vet']);

    await s.accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 1000});
    final acc = (await s.accounts.list()).single['id'];
    await s.transactions.create({'account_id': acc, 'type': 'EXPENSE', 'amount': 300, 'date': '2026-11-02', 'description': 'Check', 'category_id': id, 'subcategory_id': sub});
    await s.budgets.setLimit(categoryId: id, monthlyLimit: 500, month: 11, year: 2026);
    expect((await s.budgets.forMonth(11, 2026)).firstWhere((b) => b['category_id'] == id)['spent'], 300);
    expect(await s.categories.usage(id), 1);

    await s.categories.update(id, name: 'Pets', color: '#E0674E');
    await s.categories.renameSubcategory(sub, 'Doctor');
    final t = (await s.transactions.list()).single;
    expect([t['category_name'], t['subcategory_name']], ['Pets', 'Doctor']);

    await s.categories.deleteSubcategory(sub);
    final after = (await s.transactions.list()).single;
    expect([after['category_name'], after['subcategory_name']], ['Pets', null]);
  });

  test('names must be given, short and new; built-in ones stay as they are', () async {
    expect(s.categories.create(name: ' ', type: 'EXPENSE', color: '#000000'), says('type a name'));
    expect(s.categories.create(name: 'x' * 41, type: 'EXPENSE', color: '#000000'), says('at most 40'));
    expect(s.categories.create(name: 'food & groceries', type: 'EXPENSE', color: '#000000'), says('already a category'));
    expect(s.categories.update(food, name: 'x', color: '#000000'), says('Built-in'));
    expect(s.categories.delete(food), says('Built-in'));
    final builtIn = ((await category(food))['subcategories'] as List).first['id'] as String;
    expect(s.categories.deleteSubcategory(builtIn), says('Built-in'));

    // The same name is fine for spending and for income.
    final id = await s.categories.create(name: 'Gifts', type: 'INCOME', color: '#000000');
    await s.categories.create(name: 'Gifts', type: 'EXPENSE', color: '#000000');
    await s.categories.update(id, name: 'GIFTS', color: '#000000'); // its own name
    // Subcategories can be added under built-in categories too.
    await s.categories.createSubcategory(food, 'Tiffin');
    expect(s.categories.createSubcategory(food, 'tiffin'), says('already a subcategory'));
  });

  test('deleting a category moves its payments, rules and bills to Other', () async {
    await s.accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 1000});
    final acc = (await s.accounts.list()).single['id'];
    final id = await s.categories.create(name: 'Pets', type: 'EXPENSE', color: '#000000');
    final sub = await s.categories.createSubcategory(id, 'Vet');
    await s.transactions.create({'account_id': acc, 'type': 'EXPENSE', 'amount': 300, 'date': '2026-11-02', 'description': 'Check', 'category_id': id, 'subcategory_id': sub});
    await s.schedules.create({'account_id': acc, 'category_id': id, 'flow_type': 'EXPENSE', 'source_type': 'BILL', 'description': 'Food box', 'amount': 99, 'frequency': 'MONTHLY', 'interval_count': 1, 'start_date': '2026-12-01'});
    await s.budgets.setLimit(categoryId: id, monthlyLimit: 500, month: 11, year: 2026);
    await s.capture!.ingest([CapturedMessage(source: 'UPI_NOTIFICATION', sender: 'GPAY', body: 'You paid ₹90.00 to Petshop', receivedAt: DateTime(2026, 11, 3))]);
    final p = (await s.capture!.pending()).single;
    await s.capture!.classify(p['id'] as String, {'type': 'EXPENSE', 'category_id': id, 'subcategory_id': sub, 'remember': true});

    await s.categories.delete(id);
    expect((await s.categories.list()).any((c) => c['id'] == id), isFalse);
    final t = (await s.transactions.list()).firstWhere((t) => t['description'] == 'Check');
    expect([t['category_name'], t['subcategory_id']], ['Other Expenses', null]);
    expect((await s.schedules.list()).single['category_name'], 'Other Expenses');
    expect((await s.capture!.rules()).single['category_name'], 'Other Expenses');
    expect((await s.capture!.pending()).single['category_name'], 'Other Expenses');
    expect(db.query('SELECT * FROM subcategories WHERE category_id = ?', [id]), isEmpty);
    expect(db.query('SELECT * FROM budgets'), isEmpty);
  });

  Future<void> show(WidgetTester t, Widget home, {required bool pro}) async {
    t.view.physicalSize = const Size(1400, 2800);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MultiProvider(
      providers: [
        Provider<Services>.value(value: s),
        ChangeNotifierProvider(create: (_) => AppState(s.auth)),
        ChangeNotifierProvider(create: (_) => ProStatus(forced: pro)),
      ],
      child: MaterialApp(theme: buildTheme(Brightness.light), home: home),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('free: 5 categories and 3 subcategories in each; Pro has no limit', (t) async {
    for (var i = 0; i < FreeLimits.customCategories - 1; i++) {
      await s.categories.create(name: 'Mine $i', type: i.isEven ? 'EXPENSE' : 'INCOME', color: '#2F66C4');
    }
    await show(t, const CategoriesScreen(), pro: false);
    await t.tap(find.widgetWithText(FloatingActionButton, 'Category'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Category name'), 'Last one');
    await t.tap(find.text('Add category'));
    await t.pumpAndSettle();
    expect(find.text('Last one'), findsOneWidget);
    expect(find.textContaining('5 of 5'), findsOneWidget);

    await t.tap(find.widgetWithText(FloatingActionButton, 'Category'));
    await t.pumpAndSettle();
    expect(find.text('Free version: up to 5 custom categories'), findsOneWidget);
    await t.tap(find.text('Not now'));
    await t.pumpAndSettle();

    // It opened by itself: add subcategories.
    for (var i = 0; i < FreeLimits.customSubcategories; i++) {
      await t.tap(find.widgetWithText(ActionChip, 'Subcategory'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Part $i');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('Part $i'), findsOneWidget);
    }
    await t.tap(find.widgetWithText(ActionChip, 'Subcategory'));
    await t.pumpAndSettle();
    expect(find.text('Free version: up to 3 custom subcategories in one category'), findsOneWidget);
    expect(t.takeException(), isNull);

    await t.pumpWidget(const SizedBox()); // a fresh start, now with Pro
    await show(t, const CategoriesScreen(), pro: true);
    await t.tap(find.widgetWithText(FloatingActionButton, 'Category'));
    await t.pumpAndSettle();
    expect(find.text('New category'), findsOneWidget);
  });

  testWidgets('a problem is shown in the sheet, and the sheet stays', (t) async {
    await show(t, const CategoriesScreen(), pro: true);
    await t.tap(find.widgetWithText(FloatingActionButton, 'Category'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Category name'), 'Food & Groceries');
    await t.tap(find.text('Add category'));
    await t.pumpAndSettle();
    expect(find.text('There is already a category called Food & Groceries.'), findsOneWidget);
    expect(find.text('New category'), findsOneWidget);
  });

  testWidgets('a category can be added while entering a payment', (t) async {
    await s.accounts.create({'name': 'HDFC', 'account_type': 'SAVINGS', 'balance': 1000});
    await show(t, const Scaffold(body: SingleChildScrollView(child: TransactionForm())), pro: false);
    await t.tap(find.text('New category'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Category name'), 'Pets');
    await t.tap(find.text('Add category'));
    await t.pumpAndSettle();
    expect(find.text('Pets'), findsOneWidget, reason: 'it is chosen');
    await t.tap(find.text('New subcategory'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'Vet');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Vet'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
