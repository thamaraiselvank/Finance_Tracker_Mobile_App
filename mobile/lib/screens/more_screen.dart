import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../core/app_state.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../core/ui_prefs.dart';
import '../insights/insight_alerts.dart';
import '../widgets/common.dart';
import 'ai_advisor_screen.dart';
import 'assessment_screen.dart';
import 'backup_screen.dart';
import 'calculators_screen.dart';
import 'capture_rules_screen.dart';
import 'categories_screen.dart';
import 'debts_screen.dart';
import 'essentials_screen.dart';
import 'export_screen.dart';
import 'guide_screen.dart';
import 'import_screen.dart';
import 'insights_screen.dart';
import 'insurance_screen.dart';
import 'learn_screen.dart';
import 'money_screen.dart';
import 'heatmap_screen.dart';
import 'impulse_jail_screen.dart';
import 'achievements_screen.dart';
import 'profile_screen.dart';
import 'review_inbox_screen.dart';
import 'schedules_screen.dart';
import 'tax_screen.dart';
import 'themes_screen.dart';
import 'trends_screen.dart';

/// One row of the Profile page.
typedef _Item = ({IconData icon, String title, String subtitle, Widget page, ProFeature? pro});

/// Profile: everything that is not a tab, in a few plain groups, with a
/// search box on top.
class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  String _query = '';

  static const _Item _guide =
      (icon: Icons.menu_book_outlined, title: 'How Fin2Life works', subtitle: 'Every feature, with short steps', page: GuideScreen(), pro: null);

  void _push(BuildContext context, Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  /// Opens the policy in the browser; if that fails, shows the address instead.
  Future<void> _openPrivacyPolicy(BuildContext context) async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(AppConfig.privacyPolicyUrl), mode: LaunchMode.externalApplication);
    } catch (_) {
      // No browser on this phone: handled below.
    }
    if (!opened && context.mounted) {
      context.showSnack('Could not open the browser. Read it at ${AppConfig.privacyPolicyUrl}', error: true);
    }
  }

  /// A menu row. With [pro], free users see a 🔒 PRO badge and a locked page.
  Widget _row(BuildContext context, _Item x) => ListTile(
        leading: Icon(x.icon),
        title: Text(x.title),
        subtitle: Text(x.subtitle),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (x.pro != null) const ProBadge(),
          const Icon(Icons.chevron_right),
        ]),
        onTap: () => _push(context, x.pro == null ? x.page : ProGate(feature: x.pro!, child: x.page)),
      );

  /// The groups, in the order a new user needs them.
  List<(String, String, List<_Item>)> _groups(BuildContext context) {
    final capture = context.services.capture != null;
    final insights = context.services.insights != null;
    final local = AppConfig.isLocal;
    return [
      ('Your money setup', 'Set these up once', [
        (icon: Icons.account_balance_outlined, title: 'Accounts', subtitle: 'Bank accounts, cards, cash and wallets', page: const MoneyScreen(initialTab: 2), pro: null),
        (icon: Icons.pie_chart_outline, title: 'Budgets', subtitle: 'How much each category may cost in a month', page: const MoneyScreen(initialTab: 1), pro: null),
        if (capture) (icon: Icons.label_outline, title: 'Categories', subtitle: 'Add your own categories and subcategories', page: const CategoriesScreen(), pro: null),
        (icon: Icons.event_repeat, title: 'Bills & recurring', subtitle: 'Rent, EMIs, subscriptions, salary', page: const SchedulesScreen(), pro: null),
      ]),
      if (capture)
        ('Automatic tracking', 'Payments come in by themselves', [
          (icon: Icons.inbox_outlined, title: 'Review inbox', subtitle: 'Payments from bank SMS, UPI apps and screenshots', page: const ReviewInboxScreen(), pro: null),
          (icon: Icons.auto_awesome_outlined, title: 'Auto-categorise rules', subtitle: 'What Fin2Life learned from your choices', page: const CaptureRulesScreen(), pro: ProFeature.rules),
        ]),
      ('Your data', 'Bring data in, take it out, keep it safe', [
        (icon: Icons.upload_file, title: 'Import', subtitle: 'Bank statements & broker holdings', page: const ImportScreen(), pro: ProFeature.import),
        if (context.services.backup != null)
          (icon: Icons.backup_outlined, title: 'Backup & export', subtitle: 'Google Drive, backup file, Excel / CSV / PDF', page: const BackupScreen(), pro: null)
        else
          (icon: Icons.table_view_outlined, title: 'Export', subtitle: 'Excel, CSV or PDF', page: const ExportScreen(), pro: null),
      ]),
      ('Understand & plan', 'See where you stand and what to do next', [
        if (insights) (icon: Icons.insights_outlined, title: 'Insights', subtitle: 'Budget alerts, unusual payments, bills due', page: const InsightsScreen(), pro: ProFeature.insights),
        if (insights) (icon: Icons.query_stats, title: 'Trends & comparisons', subtitle: 'Month by month, categories, wealth growth', page: const TrendsScreen(), pro: ProFeature.trends),
        if (local) (icon: Icons.calendar_month_outlined, title: 'Spending calendar', subtitle: 'Every day of the month, coloured by spending', page: const HeatmapScreen(), pro: null),
        if (context.services.impulse != null)
          (icon: Icons.lock_clock_outlined, title: 'Impulse Jail', subtitle: 'Make a want wait before you buy it', page: const ImpulseJailScreen(), pro: null),
        if (context.services.badges != null) (icon: Icons.emoji_events_outlined, title: 'Badges', subtitle: 'Small wins you have earned', page: const AchievementsScreen(), pro: null),
        // No AI chat in the phone-only version: nothing leaves the phone.
        if (!local) (icon: Icons.auto_awesome, title: 'AI advisor', subtitle: 'Ask about your finances', page: const AiAdvisorScreen(), pro: null),
        (icon: Icons.monitor_heart_outlined, title: 'Financial health', subtitle: 'Emergency fund, cover, debt ratio', page: const EssentialsScreen(), pro: ProFeature.health),
        (icon: Icons.fact_check_outlined, title: 'Financial check-up', subtitle: '15 questions, personalised next steps', page: const AssessmentScreen(), pro: ProFeature.checkup),
        (icon: Icons.credit_card_outlined, title: 'Debts & loans', subtitle: 'Balances and payoff plans', page: const DebtsScreen(), pro: ProFeature.debts),
        (icon: Icons.health_and_safety_outlined, title: 'Insurance', subtitle: 'Policies, cover and renewals', page: const InsuranceScreen(), pro: ProFeature.insurance),
        (icon: Icons.receipt_outlined, title: 'Income tax estimate', subtitle: 'Old vs new regime (India)', page: const TaxScreen(), pro: ProFeature.tax),
        (icon: Icons.calculate_outlined, title: 'Calculators', subtitle: 'SIP, EMI, FD, RD, FIRE and more', page: const CalculatorsScreen(), pro: null),
        (icon: Icons.school_outlined, title: 'Learn', subtitle: 'Money basics and glossary', page: const LearnScreen(), pro: null),
      ]),
    ];
  }

  Widget _group(BuildContext context, String title, String hint, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(title, hint: hint),
        Card(child: Column(children: rows)),
      ]);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final groups = _groups(context);
    final q = _query.toLowerCase();
    final found = q.isEmpty
        ? const <_Item>[]
        : [
            if (AppConfig.isLocal && 'help guide ${_guide.title} ${_guide.subtitle}'.toLowerCase().contains(q)) _guide,
            for (final g in groups)
              for (final x in g.$3)
                if ('${x.title} ${x.subtitle}'.toLowerCase().contains(q)) x,
          ];
    final prefs = context.watch<UiPrefs?>();
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          decoration: const InputDecoration(hintText: 'Search: budgets, backup, EMI…', prefixIcon: Icon(Icons.search), isDense: true),
          textInputAction: TextInputAction.search,
          onChanged: (v) => setState(() => _query = v.trim()),
        ),
        const SizedBox(height: 12),
        if (q.isNotEmpty) ...[
          if (found.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Nothing called “$_query”. Try another word.', textAlign: TextAlign.center, style: TextStyle(color: Look.of(context).mute)),
            )
          else
            Card(child: Column(children: [for (final x in found) _row(context, x)])),
        ] else ...[
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text(state.displayName.isNotEmpty ? state.displayName[0].toUpperCase() : '?')),
              title: Text(state.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              subtitle: Text(state.isLocal ? 'Name, income, savings target, app lock' : state.user?['email']?.toString() ?? ''),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _push(context, const ProfileScreen()),
            ),
          ),
          if (AppConfig.isLocal) ...[
            const SizedBox(height: 8),
            Card(
              color: context.isPro ? null : Theme.of(context).colorScheme.tertiaryContainer,
              child: ListTile(
                leading: const Icon(Icons.workspace_premium_outlined),
                title: Text(context.isPro ? 'Fin2Life Pro is on' : 'Upgrade to Fin2Life Pro', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(context.isPro ? 'Every feature unlocked' : 'Automatic tracking, wealth, insights, no limits'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openUpgrade(context),
              ),
            ),
          ],
          if (AppConfig.isLocal) ...[
            const SizedBox(height: 8),
            Card(child: _row(context, _guide)),
          ],
          for (final (title, hint, items) in groups)
            if (items.isNotEmpty) _group(context, title, hint, [for (final x in items) _row(context, x)]),
          _group(context, 'Settings', 'How the app looks and behaves', [
            if (context.watch<InsightAlerts?>() != null)
              _row(context, (icon: Icons.notifications_outlined, title: 'Notifications', subtitle: 'Alerts and reminders', page: const NotificationSettingsScreen(), pro: null)),
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Light or dark'),
              trailing: SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto, size: 18), tooltip: 'Same as phone'),
                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined, size: 18), tooltip: 'Light'),
                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined, size: 18), tooltip: 'Dark'),
                ],
                selected: {state.themeMode},
                onSelectionChanged: (s) => context.read<AppState>().setThemeMode(s.first),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.color_lens_outlined),
              title: const Text('Colour theme'),
              subtitle: Text(effectiveSkin(state.skinId, pro: context.watch<ProStatus?>()?.isPro ?? true).name),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _push(context, const ThemesScreen()),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_off_outlined),
              title: const Text('Hide amounts'),
              subtitle: const Text('Shows •••• instead of numbers'),
              value: state.hideAmounts,
              onChanged: (_) => context.read<AppState>().toggleHideAmounts(),
            ),
            if (prefs != null)
              ListTile(
                leading: const Icon(Icons.tips_and_updates_outlined),
                title: const Text('Show the tips again'),
                subtitle: const Text('Brings back Get started on Home and the story hints'),
                onTap: () async {
                  await prefs.resetTips();
                  if (context.mounted) context.showSnack('Tips are back. Open Home to see them.');
                },
              ),
            if (state.isLocal)
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy policy'),
                subtitle: const Text('What Fin2Life reads, and why it stays on your phone'),
                trailing: const Icon(Icons.open_in_new, size: 20),
                onTap: () => _openPrivacyPolicy(context),
              ),
            if (ProStatus.devTools && state.isLocal)
              _row(context, (icon: Icons.developer_mode_outlined, title: 'Developer', subtitle: 'Pretend Pro on / off (test builds only)', page: const DeveloperScreen(), pro: null)),
            if (!state.isLocal)
              ListTile(
                leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
                title: Text('Sign out', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                onTap: () async {
                  final ok = await confirmDialog(context, title: 'Sign out?', message: 'You will need to sign in again to use Fin2Life.', confirmLabel: 'Sign out');
                  if (ok && context.mounted) await context.read<AppState>().signOut();
                },
              ),
          ]),
          const SizedBox(height: 16),
          Text(
            state.isLocal ? 'Fin2Life mobile • offline, data stays on this phone' : 'Fin2Life mobile • ${Uri.parse(AppConfig.apiBaseUrl).host}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline),
          ),
        ],
      ]),
    );
  }
}
