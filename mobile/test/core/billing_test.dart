import 'dart:async';

import 'package:finance_tracker_mobile/core/billing.dart';
import 'package:finance_tracker_mobile/core/pro.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeStore implements ProStore {
  final controller = StreamController<List<StorePurchase>>.broadcast();
  List<StorePurchase> has = [];
  bool offline = false;
  bool sheetOpens = true;
  Completer<void>? slow;
  Map<ProPlan, String> priceList = {ProPlan.yearly: '₹399.00', ProPlan.monthly: '₹49.00', ProPlan.lifetime: '₹999.00'};
  final bought = <ProPlan>[];

  @override
  Stream<List<StorePurchase>> get updates => controller.stream;

  @override
  Future<List<StorePurchase>> owned() async {
    final answer = has;
    await slow?.future;
    if (offline) throw StateError('offline');
    return answer;
  }

  @override
  Future<Map<ProPlan, String>> prices() async => offline ? throw StateError('offline') : priceList;

  @override
  Future<bool> buy(ProPlan plan) async {
    bought.add(plan);
    return sheetOpens;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeStore store;
  late ProStatus pro;
  late ProBilling billing;

  Future<void> start({Map<String, String> saved = const {}}) async {
    FlutterSecureStorage.setMockInitialValues({...saved});
    pro = ProStatus();
    await pro.init();
    billing = ProBilling(pro, store);
    await billing.init();
  }

  setUp(() => store = FakeStore());
  tearDown(() => billing.dispose());

  test('free without a purchase; a purchase unlocks Pro, is acknowledged and is remembered', () async {
    await start();
    expect(pro.isPro, isFalse);
    var acknowledged = 0;
    store.controller.add([StorePurchase('pro_yearly', BuyState.bought, finish: () async => acknowledged++)]);
    await pumpEventQueue();
    expect(pro.isPro, isTrue);
    expect(acknowledged, 1);

    final again = ProStatus();
    await again.init();
    expect(again.purchased, 'pro_yearly');
  });

  test('a promo code redeemed in the Play Store unlocks Pro when the app comes back', () async {
    await start();
    store.has = [const StorePurchase('pro_lifetime', BuyState.bought)];
    billing.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(pro.purchased, 'pro_lifetime');
  });

  test('Pro stays on when Google Play cannot be reached', () async {
    store.offline = true;
    await start(saved: {'finverse_pro_purchased': 'pro_monthly'});
    expect(pro.isPro, isTrue);
  });

  test('an ended or refunded purchase turns Pro off', () async {
    await start(saved: {'finverse_pro_purchased': 'pro_monthly'});
    expect(pro.isPro, isFalse);
  });

  test('a pending payment does not unlock Pro and is not acknowledged', () async {
    await start();
    var acknowledged = 0;
    final waiting = StorePurchase('pro_yearly', BuyState.pending, finish: () async => acknowledged++);
    store.has = [waiting];
    store.controller.add([waiting]);
    await pumpEventQueue();
    await billing.refresh();
    expect(pro.isPro, isFalse);
    expect(billing.pending, isTrue);
    expect(acknowledged, 0);
  });

  test('cancelled, failed and unknown purchases do not unlock Pro', () async {
    await start();
    store.controller.add([const StorePurchase('', BuyState.cancelled)]);
    await pumpEventQueue();
    expect(billing.message, isNull);
    store.controller.add([const StorePurchase('', BuyState.failed)]);
    await pumpEventQueue();
    expect(billing.message, contains('did not go through'));
    store.controller.add([const StorePurchase('something_else', BuyState.bought)]);
    await pumpEventQueue();
    expect(pro.isPro, isFalse);
  });

  test('a slow check started before a purchase cannot turn Pro off again', () async {
    await start();
    store.slow = Completer();
    final check = billing.refresh();
    store.controller.add([const StorePurchase('pro_yearly', BuyState.bought)]);
    await pumpEventQueue();
    store.slow!.complete();
    await check;
    expect(pro.isPro, isTrue);
  });

  test('if acknowledging fails, the next check tries again', () async {
    await start();
    var tries = 0;
    store.has = [
      StorePurchase('pro_yearly', BuyState.bought, finish: () async {
        if (++tries == 1) throw StateError('offline');
      }),
    ];
    await billing.refresh();
    expect(pro.isPro, isTrue);
    await billing.refresh();
    expect(tries, 2);
  });

  test('restore explains what it found', () async {
    await start();
    await billing.restore();
    expect(billing.message, contains('No Pro purchase found'));
    store.offline = true;
    await billing.restore();
    expect(billing.message, contains('Could not reach Google Play'));
    store
      ..offline = false
      ..has = [const StorePurchase('pro_lifetime', BuyState.bought)];
    await billing.restore();
    expect(billing.message, contains('Pro is back on'));
    expect(billing.busy, isFalse);
  });

  testWidgets('upgrade screen: Google prices, buying, then Pro is on', (tester) async {
    tester.view.physicalSize = const Size(400, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await start();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ProStatus>.value(value: pro),
        ChangeNotifierProvider<ProBilling>.value(value: billing),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.4)), child: child!),
        home: const UpgradeScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('₹999.00 once'), findsOneWidget);
    expect(find.text('Restore purchases'), findsOneWidget);

    await tester.tap(find.text('Lifetime'));
    await tester.pumpAndSettle();
    expect(store.bought, [ProPlan.lifetime]);

    store.controller.add([const StorePurchase('pro_lifetime', BuyState.bought)]);
    await tester.pumpAndSettle();
    expect(find.text('Pro is on'), findsOneWidget);
    expect(find.text('Restore purchases'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
