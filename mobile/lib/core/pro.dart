import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import 'billing.dart';

/// Free vs Pro.
///
/// Everyone installs the same app; Pro features are locked until Pro is
/// bought. [ProBilling] (billing.dart) sets [purchased] from Google Play. In
/// test builds the "Pretend Pro" switch (Profile → Developer) also unlocks it.
///
/// The cloud build is not sold on the Play Store, so everything is open there.
class ProStatus extends ChangeNotifier {
  ProStatus({@visibleForTesting this.forced});

  /// Tests only: fixes [isPro] to this value.
  final bool? forced;

  static const _pretendKey = 'finverse_pretend_pro';
  static const _purchasedKey = 'finverse_pro_purchased';
  final _storage = const FlutterSecureStorage();

  /// Shows More → Developer. On in debug runs, and in an APK built with
  /// `--dart-define=FINVERSE_DEV=true`. Never in the Play Store build.
  static const bool devTools = kDebugMode || bool.fromEnvironment('FINVERSE_DEV');

  bool _pretendPro = false;
  bool get pretendPro => _pretendPro;

  String? _purchased;

  /// Id of the Pro product this user owns, as Google Play last said. Kept on
  /// the phone so Pro works without internet.
  String? get purchased => _purchased;

  bool get isPro => forced ?? (!AppConfig.isLocal || _purchased != null || (devTools && _pretendPro));

  Future<void> init() async {
    try {
      _purchased = await _storage.read(key: _purchasedKey);
      if (devTools) _pretendPro = await _storage.read(key: _pretendKey) == 'true';
    } catch (_) {
      _pretendPro = false;
    }
    notifyListeners();
  }

  Future<void> setPurchased(String? productId) async {
    if (productId == _purchased) return;
    _purchased = productId;
    notifyListeners();
    try {
      await _storage.write(key: _purchasedKey, value: productId);
    } catch (_) {
      // Google Play is asked again the next time the app opens.
    }
  }

  Future<void> setPretendPro(bool value) async {
    _pretendPro = value;
    notifyListeners();
    await _storage.write(key: _pretendKey, value: value.toString());
  }
}

/// How much the free version allows.
class FreeLimits {
  static const accounts = 3;
  static const budgets = 3;
  static const recurring = 5;

  /// Categories the user adds (spending and income together), and
  /// subcategories they add inside one category.
  static const customCategories = 5;
  static const customSubcategories = 3;

  /// Payments from SMS, UPI notifications and screenshots added to Money
  /// from the review inbox, per calendar month.
  static const capturedPerMonth = 30;

  /// Things waiting in Impulse Jail at the same time.
  static const jailed = 3;
}

/// A locked area: its name and the one line that sells it.
enum ProFeature {
  rules('Auto-categorise rules', 'Teach Finverse once and similar payments are sorted for you, even added automatically.'),
  insights('Insights', 'Budget alerts, unusual payments and bills due, worked out on your phone.'),
  trends('Trends & comparisons', 'Month by month, category by category, and how your wealth grows.'),
  import('Import', 'Bring in bank statements (CSV, Excel, PDF) and broker holdings in one go.'),
  tax('Income tax estimate', 'Old vs new regime from your own numbers.'),
  health('Financial health', 'Emergency fund, insurance cover and debt ratio at a glance.'),
  checkup('Financial check-up', '15 questions and personalised next steps.'),
  debts('Debts & loans', 'Every loan in one place, with payoff plans.'),
  insurance('Insurance', 'Policies, cover and renewal reminders.'),
  wealth('Wealth', 'Stocks, funds, gold and property with live prices and net worth.'),
  goals('Goals', 'Save for a house, a trip or retirement and track progress.'),
  calculators('All calculators', 'CAGR and FIRE (early retirement) calculators.'),
  exportFormats('Excel & PDF export', 'Spreadsheet and printable reports for any period.'),
  themes('All colour themes', 'Lavender Cloud, Graphite & Ice Blue, Royal Amethyst, Obsidian & Cyan and Cobalt & Butter Yellow, each in light and dark.'),
  heatmap('Full-year spending calendar', 'Every day of the past year in one picture, your longest no-spend run and your costliest weekday.'),
  autoBackup('Automatic backup', 'Encrypted backup to your Google Drive every day or week.'),
  unlimited('No limits', 'Unlimited accounts, budgets, bills, categories, Impulse Jail and automatic payments.');

  const ProFeature(this.title, this.pitch);
  final String title;
  final String pitch;
}

extension ProContext on BuildContext {
  bool get isPro => watch<ProStatus>().isPro;
  bool get isProNow => read<ProStatus>().isPro;
}

/// Shows [child] to Pro users and a locked page to everyone else. Rebuilds
/// when Pro changes, so flipping the developer switch takes effect at once.
class ProGate extends StatelessWidget {
  const ProGate({super.key, required this.feature, required this.child, this.actions});
  final ProFeature feature;
  final Widget child;

  /// Top-right buttons of the locked page (on a tab).
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => context.isPro ? child : LockedFeatureScreen(feature: feature, actions: actions);
}

/// The 🔒 shown next to a Pro item for free users (nothing for Pro users).
class ProBadge extends StatelessWidget {
  const ProBadge({super.key});

  @override
  Widget build(BuildContext context) {
    if (context.isPro) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: scheme.tertiaryContainer, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.lock, size: 12, color: scheme.onTertiaryContainer),
        const SizedBox(width: 3),
        Text('PRO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.onTertiaryContainer)),
      ]),
    );
  }
}

/// What a free user sees in place of a Pro screen.
class LockedFeatureScreen extends StatelessWidget {
  const LockedFeatureScreen({super.key, required this.feature, this.actions});
  final ProFeature feature;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(feature.title), actions: actions),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(radius: 36, backgroundColor: scheme.tertiaryContainer, child: Icon(Icons.lock_outline, size: 36, color: scheme.onTertiaryContainer)),
            const SizedBox(height: 20),
            Text('${feature.title} is in Finverse Pro', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(feature.pitch, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => openUpgrade(context),
              icon: const Icon(Icons.workspace_premium_outlined),
              label: const Text('See Finverse Pro'),
            ),
          ]),
        ),
      ),
    );
  }
}

Future<void> openUpgrade(BuildContext context, {String? reason}) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => UpgradeScreen(reason: reason)));

/// For free limits: true when the user may add [adding] more (Pro, or the
/// total stays within [limit]); otherwise explains, offers Pro, returns false.
Future<bool> checkFreeLimit(BuildContext context, {required int current, int adding = 1, required int limit, required String what}) async {
  if (context.isProNow || current + adding <= limit) return true;
  final upgrade = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.lock_outline),
      title: Text('Free version: up to $limit $what'),
      content: Text(adding == 1
          ? 'You have $current $what. Finverse Pro has no limits.'
          : 'You have $current, and this would add $adding more. Finverse Pro has no limits.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('See Pro')),
      ],
    ),
  );
  if (upgrade == true && context.mounted) await openUpgrade(context, reason: 'Free version: up to $limit $what.');
  return false;
}

/// Free vs Pro, with prices from Google Play, buying and restoring.
class UpgradeScreen extends StatefulWidget {
  const UpgradeScreen({super.key, this.reason});
  final String? reason;

  @override
  State<UpgradeScreen> createState() => _UpgradeScreenState();
}

class _UpgradeScreenState extends State<UpgradeScreen> {
  ProBilling? _billing;

  @override
  void initState() {
    super.initState();
    _billing = context.read<ProBilling?>();
    _billing?.addListener(_showMessage);
    WidgetsBinding.instance.addPostFrameCallback((_) => _billing?.loadPrices());
  }

  @override
  void dispose() {
    _billing?.removeListener(_showMessage);
    super.dispose();
  }

  void _showMessage() {
    final message = _billing?.message;
    if (message == null || !mounted) return;
    _billing!.clearMessage();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  static const _free = [
    'Add income and expenses, search and edit',
    'Up to ${FreeLimits.accounts} accounts and ${FreeLimits.budgets} budgets',
    'Up to ${FreeLimits.recurring} bills & recurring items',
    'Up to ${FreeLimits.customCategories} categories of your own, with ${FreeLimits.customSubcategories} subcategories in each',
    '${FreeLimits.capturedPerMonth} automatic payments a month (SMS, UPI, screenshots)',
    'Monthly summary and reports',
    'Spending calendar for the last 3 months',
    'Impulse Jail, ${FreeLimits.jailed} things at a time',
    'SIP, lumpsum, EMI, FD and RD calculators',
    'App lock, encrypted data, backup & restore',
    'CSV export',
    'Two colour themes: Midnight & Electric Lime and Swiss Monochrome',
  ];

  @override
  Widget build(BuildContext context) {
    final pro = context.isPro;
    final plan = ProPlan.byId(context.watch<ProStatus>().purchased ?? '');
    final billing = context.watch<ProBilling?>();
    final busy = billing?.busy ?? false;
    final reason = widget.reason;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Finverse Pro')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (pro)
          Card(
            color: scheme.primaryContainer,
            child: ListTile(
              leading: Icon(Icons.verified, color: scheme.onPrimaryContainer),
              title: Text('Pro is on', style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onPrimaryContainer)),
              subtitle: Text(
                  switch (plan) {
                    null => 'Every feature is unlocked.',
                    ProPlan.lifetime => 'Lifetime: every feature is unlocked, for good.',
                    _ => '${plan.title} plan: every feature is unlocked. To change or cancel it, open the Play Store → your picture → Payments & subscriptions.',
                  },
                  style: TextStyle(color: scheme.onPrimaryContainer)),
            ),
          )
        else if (reason != null)
          Card(child: ListTile(leading: const Icon(Icons.info_outline), title: Text(reason))),
        if (!pro && (billing?.pending ?? false))
          const Card(child: ListTile(leading: Icon(Icons.hourglass_top), title: Text('Payment in progress'), subtitle: Text('Pro turns on when Google confirms your payment.'))),
        const SizedBox(height: 8),
        Text('Pro: Finverse does it for you', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Card(
          child: Column(children: [
            for (final f in ProFeature.values)
              ListTile(
                dense: true,
                leading: Icon(Icons.check_circle, color: scheme.primary),
                title: Text(f.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(f.pitch),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        Text('Free, always', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Card(
          child: Column(children: [
            for (final f in _free) ListTile(dense: true, leading: const Icon(Icons.check), title: Text(f)),
          ]),
        ),
        if (!pro) ...[
          const SizedBox(height: 16),
          for (final p in ProPlan.values)
            Card(
              child: ListTile(
                title: Text(p.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: p.note == null ? null : Text(p.note!),
                trailing: Text(billing?.priceOf(p) ?? '${p.listPrice}${p.per}', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                onTap: busy ? null : () => _buy(p),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: busy ? null : () => _buy(ProPlan.yearly),
            icon: const Icon(Icons.workspace_premium_outlined),
            label: const Text('Get yearly Pro'),
          ),
          if (billing != null) TextButton(onPressed: busy ? null : billing.restore, child: const Text('Restore purchases')),
          const SizedBox(height: 4),
          Text(
            'Yearly and Monthly renew by themselves until you cancel in the Play Store. Lifetime is paid once. '
            'Google Play takes the payment; we never see your card or UPI details.',
            style: text.bodySmall,
          ),
        ],
        const SizedBox(height: 24),
      ]),
    );
  }

  void _buy(ProPlan plan) {
    final billing = _billing;
    // Test builds not installed from the Play Store get no prices.
    if (billing != null && (!ProStatus.devTools || billing.prices.containsKey(plan))) {
      billing.buy(plan);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('This is a test build, so buying does not work here. To test Pro, turn on Profile → Developer → Pretend Pro.'),
    ));
  }
}

/// More → Developer (test builds only).
class DeveloperScreen extends StatelessWidget {
  const DeveloperScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<ProStatus>();
    return Scaffold(
      appBar: AppBar(title: const Text('Developer')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.workspace_premium_outlined),
            title: const Text('Pretend Pro'),
            subtitle: Text(pro.isPro ? 'On: every feature is unlocked' : 'Off: you see the free version, with 🔒 on Pro features'),
            value: pro.pretendPro,
            onChanged: AppConfig.isLocal ? (v) => context.read<ProStatus>().setPretendPro(v) : null,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Only in test builds; never shown in the Play Store version. '
            'Your data is never touched: turning Pro off only locks screens again.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ]),
    );
  }
}
