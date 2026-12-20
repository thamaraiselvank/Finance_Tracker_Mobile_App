import 'package:material_ui/material_ui.dart';

import '../core/pro.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../widgets/common.dart';
import '../widgets/top_actions.dart';
import 'achievements_screen.dart';
import 'assessment_screen.dart';
import 'backup_screen.dart';
import 'calculators_screen.dart';
import 'capture_rules_screen.dart';
import 'categories_screen.dart';
import 'debts_screen.dart';
import 'essentials_screen.dart';
import 'goals_screen.dart';
import 'heatmap_screen.dart';
import 'import_screen.dart';
import 'impulse_jail_screen.dart';
import 'insights_screen.dart';
import 'insurance_screen.dart';
import 'money_screen.dart';
import 'profile_screen.dart';
import 'review_inbox_screen.dart';
import 'schedules_screen.dart';
import 'tax_screen.dart';
import 'themes_screen.dart';
import 'trends_screen.dart';
import 'wealth_screen.dart';
import 'welcome_screen.dart';

/// One feature: what it is, how to use it, and the page it is on.
typedef GuideItem = ({IconData icon, String title, String what, List<String> how, Widget? page, ProFeature? pro});

/// Every feature of the phone app, in the order a new user meets them. Keep
/// `store/site-fin2life.html` (the website page) in step with this list.
List<(String, String, List<GuideItem>)> guideGroups(Services s) => [
      ('Every day', 'Where your money goes', [
        (
          icon: Icons.home_outlined,
          title: 'Safe to spend',
          what: 'Home shows what came in, what went out, and how much you can spend today.',
          how: ['Add your monthly income in Profile.', 'On Home, set the most you want to spend in a month.', 'Check the number before you buy something.'],
          page: null,
          pro: null,
        ),
        if (s.capture != null) ...[
          (
            icon: Icons.inbox_outlined,
            title: 'Automatic payments',
            what: 'Finds payments in bank SMS (UPI, card, NEFT, salary) and in UPI app notifications.',
            how: [
              'Open the inbox and allow SMS. Choose how far back to read.',
              'You can turn on UPI app notifications there too.',
              'Check each payment, then add it or ignore it.',
              'Pick the account once. Fin2Life remembers it for that bank account or card.',
              'The free version adds ${FreeLimits.capturedPerMonth} automatic payments a month.',
            ],
            page: const ReviewInboxScreen(),
            pro: null,
          ),
          (
            icon: Icons.image_outlined,
            title: 'Payment screenshots',
            what: 'Share a payment screenshot to Fin2Life and it reads the amount and name for you.',
            how: ['Open the screenshot in your gallery.', 'Tap Share and choose Fin2Life.', 'Check the payment in the inbox and add it.'],
            page: null,
            pro: null,
          ),
          (
            icon: Icons.auto_awesome_outlined,
            title: 'Auto-categorise rules',
            what: 'Remembers your choices, so similar payments get the same category next time.',
            how: ['Pick a category for a payment in the inbox.', 'See, change or remove what it learned here.'],
            page: const CaptureRulesScreen(),
            pro: ProFeature.rules,
          ),
        ],
        (
          icon: Icons.receipt_long_outlined,
          title: 'Income and expenses',
          what: 'Add payments yourself, search them, and see where the money went.',
          how: ['Open Money and tap Add.', 'Enter the amount, category and account.', 'Tap a payment to change or delete it.'],
          page: const MoneyScreen(),
          pro: null,
        ),
        (
          icon: Icons.account_balance_outlined,
          title: 'Accounts',
          what: 'Your bank accounts, cards, cash and wallets, with their balances.',
          how: ['Add each account with the balance it has today.', 'The balance changes as you add payments.'],
          page: const MoneyScreen(initialTab: 2),
          pro: null,
        ),
        (
          icon: Icons.label_outline,
          title: 'Categories',
          what: 'Groups like Food and Travel. Add your own, with an emoji, or hide ones you do not use.',
          how: ['Tap Category to add one.', 'Add subcategories inside it if you want more detail.'],
          page: const CategoriesScreen(),
          pro: null,
        ),
      ]),
      ('Stay in control', 'Spend less without much effort', [
        (
          icon: Icons.pie_chart_outline,
          title: 'Budgets',
          what: 'The most you want to spend on a category in a month.',
          how: ['Pick a category and an amount.', 'The bar fills up as you spend.'],
          page: const MoneyScreen(initialTab: 1),
          pro: null,
        ),
        (
          icon: Icons.event_repeat,
          title: 'Bills & recurring',
          what: 'Rent, EMIs, subscriptions and salary, with what is due soon.',
          how: ['Add each regular payment once.', 'Mark it paid when it happens, or choose auto debit.', 'A matching bank SMS is counted only once.'],
          page: const SchedulesScreen(),
          pro: null,
        ),
        (
          icon: Icons.calendar_month_outlined,
          title: 'Spending calendar',
          what: 'Every day of the month, coloured by how much you spent.',
          how: ['Green days had no spending. Red days cost the most.', 'Tap a day to see its payments.'],
          page: const HeatmapScreen(),
          pro: null,
        ),
        if (s.impulse != null)
          (
            icon: Icons.lock_clock_outlined,
            title: 'Impulse Jail',
            what: 'Makes something you want wait a day or more before you buy it.',
            how: ['Add the thing and its price.', 'Choose how long to wait.', 'When the time is up, buy it or let it go.'],
            page: const ImpulseJailScreen(),
            pro: null,
          ),
        if (s.badges != null)
          (
            icon: Icons.emoji_events_outlined,
            title: 'Badges',
            what: 'Small rewards for good money habits.',
            how: ['Keep using the app. You earn badges as you go.'],
            page: const AchievementsScreen(),
            pro: null,
          ),
      ]),
      ('See the big picture', 'What you own, owe and save for', [
        (
          icon: Icons.trending_up,
          title: 'Wealth',
          what: 'Stocks, funds, gold, property and more, with your net worth.',
          how: ['Add what you own and what it is worth.', 'Net worth = what you own minus what you owe.', 'Tap Live prices to update your stocks.'],
          page: const WealthScreen(),
          pro: ProFeature.wealth,
        ),
        (
          icon: Icons.flag_outlined,
          title: 'Goals',
          what: 'Save for a trip, a house or retirement and see when you will get there.',
          how: ['Choose a name, an amount and a date.', 'Put money in each month and watch it fill up.'],
          page: const GoalsScreen(),
          pro: ProFeature.goals,
        ),
        (
          icon: Icons.credit_card_outlined,
          title: 'Debts & loans',
          what: 'Every loan in one place, with plans to pay them off.',
          how: ['Enter the balance, rate and monthly payment.', 'Compare the payoff plans.'],
          page: const DebtsScreen(),
          pro: ProFeature.debts,
        ),
        (
          icon: Icons.health_and_safety_outlined,
          title: 'Insurance',
          what: 'Your policies, how much they cover and when to renew.',
          how: ['Copy the details from your policy papers.'],
          page: const InsuranceScreen(),
          pro: ProFeature.insurance,
        ),
      ]),
      ('Understand & plan', 'Simple answers from your own numbers', [
        if (s.insights != null) ...[
          (
            icon: Icons.insights_outlined,
            title: 'Insights',
            what: 'Points out unusual payments, budgets running out and bills due. Simple rules on your phone, no AI.',
            how: ['Use the app for a few weeks, so it has something to compare.', 'Open Insights, or turn on notifications.'],
            page: const InsightsScreen(),
            pro: ProFeature.insights,
          ),
          (
            icon: Icons.query_stats,
            title: 'Trends & comparisons',
            what: 'Compare months and see which categories went up or down.',
            how: ['See how each month differs from the one before.', 'Open a category to see what changed.'],
            page: const TrendsScreen(),
            pro: ProFeature.trends,
          ),
        ],
        (
          icon: Icons.monitor_heart_outlined,
          title: 'Financial health',
          what: 'Looks at your emergency fund, insurance cover and debts.',
          how: ['Fill in your profile, debts and insurance first.', 'Start with the weakest area.'],
          page: const EssentialsScreen(),
          pro: ProFeature.health,
        ),
        (
          icon: Icons.fact_check_outlined,
          title: 'Financial check-up',
          what: '15 questions, then a list of what to do next.',
          how: ['Answer as well as you can. You can do it again later.'],
          page: const AssessmentScreen(),
          pro: ProFeature.checkup,
        ),
        (
          icon: Icons.receipt_outlined,
          title: 'Income tax estimate',
          what: 'Compares the old and new tax regimes in India.',
          how: ['Enter your income and deductions.', 'It is an estimate, not tax advice.'],
          page: const TaxScreen(),
          pro: ProFeature.tax,
        ),
        (
          icon: Icons.calculate_outlined,
          title: 'Calculators',
          what: 'SIP, lumpsum, EMI, FD and RD. CAGR and FIRE are in Pro.',
          how: ['Try sample values first.', 'Results depend on what you enter.'],
          page: const CalculatorsScreen(),
          pro: null,
        ),
      ]),
      ('Your data', 'Keep it safe and make it yours', [
        (
          icon: Icons.upload_file,
          title: 'Import',
          what: 'Bring in bank statements (CSV, Excel, PDF) and broker holdings.',
          how: ['Choose the file.', 'Check the rows and untick any you do not want.', 'Import the rest.'],
          page: const ImportScreen(),
          pro: ProFeature.import,
        ),
        if (s.backup != null)
          (
            icon: Icons.backup_outlined,
            title: 'Backup & export',
            what: 'An encrypted backup, locked with your password, and reports to keep or print.',
            how: ['Make a backup before you change phones.', 'Remember the password. Nobody can recover it for you.', 'Export as CSV, or as Excel and PDF with Pro.'],
            page: const BackupScreen(),
            pro: null,
          ),
        (
          icon: Icons.fingerprint,
          title: 'App lock',
          what: 'Asks for your fingerprint, face or phone PIN when the app opens.',
          how: ['Turn on App lock in your profile.', 'The eye button at the top of each tab hides amounts.'],
          page: const ProfileScreen(),
          pro: null,
        ),
        (
          icon: Icons.color_lens_outlined,
          title: 'Colour themes',
          what: 'Seven looks, each in light and dark. Two are free.',
          how: ['Pick one and the whole app changes.'],
          page: const ThemesScreen(),
          pro: null,
        ),
      ]),
    ];

/// "How Fin2Life works": every feature with short steps and a way to open it.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('How Fin2Life works')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Tap a feature to see how to use it.', style: TextStyle(fontSize: 15, color: Look.of(context).mute)),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.waving_hand_outlined),
              title: const Text('See the welcome screens'),
              subtitle: const Text('The four main ideas, in under a minute'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (ctx) => WelcomeScreen(doneLabel: 'Done', onDone: () => Navigator.pop(ctx))),
              ),
            ),
          ),
          for (final (title, hint, items) in guideGroups(context.services)) ...[
            SectionHeader(title, hint: hint),
            Card(clipBehavior: Clip.antiAlias, child: Column(children: [for (final x in items) _GuideTile(x)])),
          ],
          const SizedBox(height: 24),
        ]),
      );
}

class _GuideTile extends StatelessWidget {
  const _GuideTile(this.item);
  final GuideItem item;

  @override
  Widget build(BuildContext context) {
    final page = item.page;
    return ExpansionTile(
      leading: Icon(item.icon),
      title: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        if (item.pro != null) const ProBadge(),
      ]),
      subtitle: Text(item.what),
      shape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, step) in item.how.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(right: 8), child: Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w700, height: 1.35))),
              Expanded(child: Text(step, style: const TextStyle(height: 1.35))),
            ]),
          ),
        if (page != null) OutlinedButton(onPressed: () => openPage(context, page, pro: item.pro), child: Text('Open ${item.title}')),
      ],
    );
  }
}
