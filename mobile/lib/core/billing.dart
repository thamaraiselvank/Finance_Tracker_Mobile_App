import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'pro.dart';

/// The three ways to buy Pro. The ids must match the products made in Play
/// Console exactly, and can't be changed or reused there once created.
enum ProPlan {
  yearly('pro_yearly', 'Yearly', '₹399', ' / year', 'Best value'),
  monthly('pro_monthly', 'Monthly', '₹49', ' / month', null),
  lifetime('pro_lifetime', 'Lifetime', '₹999', ' once', 'Pay once, Pro forever');

  const ProPlan(this.id, this.title, this.listPrice, this.per, this.note);
  final String id;
  final String title;

  /// Shown only until Google Play sends the real price.
  final String listPrice;
  final String per;
  final String? note;

  static ProPlan? byId(String id) => values.where((p) => p.id == id).firstOrNull;
}

enum BuyState { bought, pending, cancelled, failed }

/// One purchase as Google Play reports it.
class StorePurchase {
  const StorePurchase(this.productId, this.state, {this.finish});
  final String productId;
  final BuyState state;

  /// Tells Google Play that Pro was given. Without it Google refunds the
  /// purchase after 3 days. Null when that is already done.
  final Future<void> Function()? finish;
}

/// What the app needs from a store, so tests can use a pretend one.
abstract class ProStore {
  Stream<List<StorePurchase>> get updates;

  /// Prices by plan; plans the store doesn't know are left out.
  Future<Map<ProPlan, String>> prices();

  /// What this Google account owns now. Throws if the store can't say.
  Future<List<StorePurchase>> owned();

  /// Opens the store's payment sheet. The result arrives in [updates].
  Future<bool> buy(ProPlan plan);
}

class GooglePlayStore implements ProStore {
  final _iap = InAppPurchase.instance;
  final _products = <ProPlan, ProductDetails>{};

  static const _timeout = Duration(seconds: 20);

  @override
  Stream<List<StorePurchase>> get updates => _iap.purchaseStream.map((list) => [for (final p in list) _convert(p)]);

  StorePurchase _convert(PurchaseDetails p) => StorePurchase(
        p.productID,
        switch (p.status) {
          PurchaseStatus.purchased || PurchaseStatus.restored => BuyState.bought,
          PurchaseStatus.pending => BuyState.pending,
          PurchaseStatus.canceled => BuyState.cancelled,
          PurchaseStatus.error => BuyState.failed,
        },
        finish: p.pendingCompletePurchase ? () => _iap.completePurchase(p) : null,
      );

  @override
  Future<Map<ProPlan, String>> prices() async {
    final response = await _iap.queryProductDetails({for (final p in ProPlan.values) p.id}).timeout(_timeout);
    _products.clear();
    for (final d in response.productDetails) {
      final plan = ProPlan.byId(d.id);
      if (plan == null) continue;
      // A subscription comes once per offer. Use the plain plan, not a
      // trial or discount, whose first price isn't the normal one.
      if (d is GooglePlayProductDetails && d.subscriptionIndex != null) {
        final offer = d.productDetails.subscriptionOfferDetails![d.subscriptionIndex!];
        if (offer.offerId != null) continue;
      }
      _products[plan] = d;
    }
    return {for (final e in _products.entries) e.key: e.value.price};
  }

  @override
  Future<List<StorePurchase>> owned() async {
    final play = _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final response = await play.queryPastPurchases().timeout(_timeout);
    if (response.error != null) throw StateError(response.error!.message);
    return [for (final p in response.pastPurchases) _convert(p)];
  }

  @override
  Future<bool> buy(ProPlan plan) async {
    final product = _products[plan];
    if (product == null) return false;
    return _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));
  }
}

/// Buying Pro, and keeping [ProStatus] the same as what Google Play says.
///
/// Ownership is checked when the app opens and each time it comes back to the
/// front, so promo codes, refunds and ended subscriptions are noticed. If
/// Google Play can't answer (no internet, no Play Store), the last known
/// answer stays.
class ProBilling extends ChangeNotifier with WidgetsBindingObserver {
  ProBilling(this.pro, this.store);

  final ProStatus pro;
  final ProStore store;
  StreamSubscription<List<StorePurchase>>? _updates;

  Map<ProPlan, String> prices = const {};
  bool loading = false;

  /// The payment sheet is open, or a restore is running.
  bool busy = false;

  /// Paid by a slow method (some UPI or cash payments): Google is waiting.
  bool pending = false;

  /// Something to tell the user once; the upgrade screen shows and clears it.
  String? message;

  /// Goes up with each purchase, so an older, slower check can't undo it.
  int _bought = 0;

  static const _noStore = 'Could not reach Google Play. Check your internet and that you are signed in to the Play Store.';

  String priceOf(ProPlan plan) => '${prices[plan] ?? plan.listPrice}${plan.per}';

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    _updates = store.updates.listen(_onUpdates, onError: (_) => _finish(_noStore));
    await refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _updates?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  /// Asks Google Play what is owned. False if it couldn't answer.
  Future<bool> refresh() async {
    final before = _bought;
    try {
      final owned = await store.owned();
      final bought = [for (final p in owned) if (p.state == BuyState.bought && ProPlan.byId(p.productId) != null) p];
      if (bought.isNotEmpty) {
        await _give(bought);
      } else if (before == _bought) {
        await pro.setPurchased(null);
      }
      pending = owned.any((p) => p.state == BuyState.pending && ProPlan.byId(p.productId) != null);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> loadPrices() async {
    if (loading) return;
    loading = true;
    notifyListeners();
    try {
      prices = await store.prices();
    } catch (_) {
      // Keep the prices we have; buying explains the problem.
    }
    loading = false;
    notifyListeners();
  }

  Future<void> buy(ProPlan plan) async {
    if (busy) return;
    busy = true;
    message = null;
    notifyListeners();
    try {
      if (!prices.containsKey(plan)) await loadPrices();
      if (!prices.containsKey(plan)) {
        _finish('$_noStore Pro can be bought only in the app installed from the Play Store.');
        return;
      }
      if (await store.buy(plan)) {
        // The sheet is open; _onUpdates brings the result.
        busy = false;
        notifyListeners();
        return;
      }
      // Often "you already own this": check before calling it a failure.
      await refresh();
      _finish(pro.isPro ? 'Pro is on.' : 'The payment could not be started. Please try again.');
    } catch (_) {
      _finish(_noStore);
    }
  }

  Future<void> restore() async {
    if (busy) return;
    busy = true;
    message = null;
    notifyListeners();
    final answered = await refresh();
    _finish(!answered
        ? _noStore
        : pro.purchased != null
            ? 'Pro is back on. Thank you!'
            : pending
                ? 'Your payment is still being processed by Google.'
                : 'No Pro purchase found for this Google account. Check that the Play Store uses the account you bought it with.');
  }

  void clearMessage() => message = null;

  Future<void> _onUpdates(List<StorePurchase> list) async {
    final ours = [for (final p in list) if (ProPlan.byId(p.productId) != null) p];
    final bought = [for (final p in ours) if (p.state == BuyState.bought) p];
    if (bought.isNotEmpty) {
      _bought++;
      pending = false;
      await _give(bought);
      _finish('Pro is on. Thank you!');
    } else if (ours.any((p) => p.state == BuyState.pending)) {
      pending = true;
      _finish('Payment started. Pro turns on when Google confirms it.');
    } else if (list.any((p) => p.state == BuyState.failed)) {
      _finish('The payment did not go through. You can try again.');
    } else {
      _finish(null);
    }
  }

  /// Turns Pro on first, then tells Google. If telling fails, the next
  /// [refresh] tries again.
  Future<void> _give(List<StorePurchase> bought) async {
    final best = bought.where((p) => p.productId == ProPlan.lifetime.id).firstOrNull ?? bought.first;
    await pro.setPurchased(best.productId);
    for (final p in bought) {
      try {
        await p.finish?.call();
      } catch (_) {}
    }
  }

  void _finish(String? text) {
    busy = false;
    message = text;
    notifyListeners();
  }
}
