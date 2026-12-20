import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../capture/sms_sync.dart';
import '../config.dart';
import '../core/app_state.dart';
import '../core/format.dart';
import '../core/month_math.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../core/ui_prefs.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import '../widgets/top_actions.dart';
import '../widgets/transaction_tile.dart';
import 'achievements_screen.dart';
import 'debts_screen.dart';
import 'essentials_screen.dart';
import 'guide_screen.dart';
import 'home_sections.dart';
import 'trends_screen.dart';
import 'heatmap_screen.dart';
import 'home_hero.dart';
import 'impulse_jail_screen.dart';
import 'story_screen.dart';
import 'insurance_screen.dart';
import 'profile_screen.dart';
import 'schedules_screen.dart';

class DashboardData {
  final Map<String, dynamic> wealth;
  final Map<String, dynamic> cashflow;
  final Map<String, dynamic> goals;
  final Map<String, dynamic> debts;
  final Map<String, dynamic> insurance;
  final List<Map<String, dynamic>> monthTransactions;
  final List<Map<String, dynamic>> occurrences;
  final Map<String, dynamic> health;
  final List<Map<String, dynamic>> insights;

  /// Comparisons (phone-only version; empty in the cloud version).
  final Map<String, dynamic> trends;

  /// Last month's transactions (is there a story to tell?).
  final List<Map<String, dynamic>> lastMonth;

  /// Impulse Jail totals (phone-only version; null in the cloud version).
  final Map<String, dynamic>? impulse;

  /// Things in Impulse Jail, waiting ones first.
  final List<Map<String, dynamic>> impulseItems;

  /// Badges (phone-only version; null in the cloud version).
  final List<Map<String, dynamic>>? badges;
  DashboardData(this.wealth, this.cashflow, this.goals, this.debts, this.insurance, this.monthTransactions, this.occurrences, this.health, this.insights, this.trends, this.lastMonth,
      {this.impulse, this.impulseItems = const [], this.badges});
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;

  @override
  State<DashboardScreen> createState() => DashboardScreenState();
}

class DashboardScreenState extends State<DashboardScreen> {
  final _view = GlobalKey<AsyncViewState<DashboardData>>();

  /// Reads everything again (payments were added on another screen).
  void reload() => _view.currentState?.reload();

  Future<DashboardData> _load() async {
    final s = context.services;
    // Each section degrades gracefully if it fails, like the web app.
    Future<Map<String, dynamic>> safe(Future<Map<String, dynamic>> f) async {
      try {
        return await f;
      } catch (_) {
        return {};
      }
    }

    Future<List<Map<String, dynamic>>> safeList(Future<List<Map<String, dynamic>>> f) async {
      try {
        return await f;
      } catch (_) {
        return [];
      }
    }

    final now = DateTime.now();
    final badges = s.badges == null ? null : safeList(loadBadges(context));
    final results = await Future.wait<dynamic>([
      s.assets.summary(), // required: surfaces errors
      safe(s.transactions.summary()),
      safe(s.goals.progressSummary()),
      safe(s.debts.summary()),
      safe(s.insurance.summary()),
      safeList(s.transactions.list(
        start: DateTime(now.year, now.month, 1),
        end: DateTime(now.year, now.month + 1, 0),
        type: 'EXPENSE',
        limit: 5000,
      )),
      safeList(s.schedules.occurrences(
        start: DateTime(now.year, now.month, 1),
        // To the end of the month (bills still to come), and at least a week.
        end: [now.add(const Duration(days: 7)), DateTime(now.year, now.month + 1, 0)].reduce((a, b) => a.isAfter(b) ? a : b),
      )),
      safe(s.essentials.healthCheck()),
      safeList(s.transactions.list(start: DateTime(now.year, now.month - 1), end: DateTime(now.year, now.month, 0), limit: 1)),
      if (s.insights != null) safeList(s.insights!.list()),
      if (s.insights != null) safe(s.insights!.trends()),
    ]);
    final impulse = s.impulse == null ? null : await safe(s.impulse!.summary());
    final impulseItems = s.impulse == null ? const <Map<String, dynamic>>[] : await safeList(s.impulse!.list());
    return DashboardData(results[0], results[1], results[2], results[3], results[4], results[5], results[6], results[7],
        results.length > 9 ? results[9] as List<Map<String, dynamic>> : const [], results.length > 10 ? results[10] as Map<String, dynamic> : const {},
        results[8] as List<Map<String, dynamic>>,
        impulse: impulse,
        impulseItems: impulseItems,
        badges: badges == null ? null : await badges);
  }

  /// Overdue (this month) and not-yet-done items in the next 7 days.
  List<Map<String, dynamic>> _dueSoon(List<Map<String, dynamic>> occ) {
    final last = DateTime.now().add(const Duration(days: 7));
    return occ.where((o) => (o['status'] == 'overdue' || o['status'] == 'upcoming') && !(toDate(o['occurrence_date'])?.isAfter(last) ?? false)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      body: AsyncView<DashboardData>(
        key: _view,
        load: _load,
        builder: (context, d, reload) {
          final income = toDouble(d.cashflow['total_income']);
          final expense = toDouble(d.cashflow['total_expense']);
          final net = toDouble(d.cashflow['net_savings']);
          final goalTarget = toDouble(d.goals['total_target_amount']);
          final goalCurrent = toDouble(d.goals['total_current_amount']);
          final recent = (d.cashflow['recent_transactions'] as List? ?? []).cast<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          final gaps = (d.insurance['critical_gaps'] as List? ?? []).map((e) => e.toString()).toList();
          // This month so far against the same days of last month.
          final compare = d.trends['compare'] as Map<String, dynamic>?;
          final before = compare?['last'] as Map<String, dynamic>?;
          final lastLabel = (d.trends['last_label'] as String?)?.substring(0, 3);
          String? vs(String key, double now, {bool lowerIsGood = false}) {
            if (before == null) return null;
            final change = changeOf(now, toDouble(before[key]), lowerIsGood: lowerIsGood);
            return change == null ? null : '${change.text} vs $lastLabel';
          }
          final lastRate = before != null && toDouble(before['income']) > 0 ? toDouble(before['saved']) / toDouble(before['income']) * 100 : null;
          void openTrends() => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProGate(feature: ProFeature.trends, child: TrendsScreen()))).then((_) => reload());

          final now = DateTime.now();
          final pace = MonthPace.of(now: now, expenses: d.monthTransactions, limit: monthlyLimit(context), occurrences: d.occurrences);
          final challenge = context.watch<UiPrefs?>()?.challenge;
          final due = _dueSoon(d.occurrences);
          final past = ((d.trends['months'] as List?) ?? const [])
              .cast<Map<String, dynamic>>()
              .where((m) => m['partial'] != true && (toDouble(m['income']) > 0 || toDouble(m['expense']) > 0))
              .toList();
          final stories = buildStories(
            now: now,
            pace: pace,
            monthExpenses: d.monthTransactions,
            dueSoon: due,
            hasLastMonth: d.lastMonth.isNotEmpty,
            hasAny: d.lastMonth.isNotEmpty || d.monthTransactions.isNotEmpty,
            pro: context.watch<ProStatus?>()?.isPro ?? true,
            hasGoals: toInt(d.goals['active_goals']) > 0,
            hasWealth: ((d.wealth['asset_classes'] as List?) ?? const []).isNotEmpty,
            hourly: hourlyPayOf(context),
            hoursPerWeek: context.watch<UiPrefs?>()?.workHours ?? 48,
            impulse: d.impulse,
          );

          final profileIncome = toDouble(state.user?['monthly_income']);
          final hasAny = d.lastMonth.isNotEmpty || d.monthTransactions.isNotEmpty || recent.isNotEmpty;
          // Something in Impulse Jail is ready: ask near the top.
          final jailReady = d.impulseItems.any((i) => i['status'] == 'JAILED' && i['free'] == true);
          final jail = d.impulse == null ? null : JailCard(summary: d.impulse!, items: d.impulseItems, onReturn: reload);
          final habits = IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: challenge != null && challenge.isFor(now)
                    ? _ChallengeTile(challenge: challenge, pace: pace, expenses: d.monthTransactions)
                    : _NoSpendTile(days: pace.noSpendDays),
              ),
              const SizedBox(width: 12),
              Expanded(child: _PaceTile(pace: pace)),
            ]),
          );

          // Read top to bottom like a story: what needs doing, where the
          // money went, which days were costly, what to watch, what is due,
          // habits, then the bigger picture.
          final body = <Widget>[
            const SizedBox(height: 16),
            const _CaptureBanner(),
            _GetStarted(hasIncome: profileIncome > 0, hasPayments: hasAny, pace: pace, onNavigate: widget.onNavigate, onReturn: reload),
            if (jailReady && jail != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: jail),
            if (d.monthTransactions.isNotEmpty) ...[
              SectionHeader('Where your money went',
                  hint: 'Your biggest spends this month, by category',
                  trailing: TextButton(onPressed: () => widget.onNavigate(1), child: const Text('Breakdown'))),
              TopSpending(transactions: d.monthTransactions, total: expense, onTap: () => widget.onNavigate(1)),
            ],
            const SectionHeader('Your spending days', hint: 'Darker days cost more. Green days had no spending.'),
            SpendCalendarCard(expenses: d.monthTransactions, now: now, onReturn: reload),
            ForYou(insights: d.insights, onChanged: reload),
            if (due.isNotEmpty) ...[
              SectionHeader('Due this week',
                  hint: 'Bills and EMIs coming up. Mark them paid when done.',
                  trailing: TextButton(onPressed: () => openPage(context, const SchedulesScreen()), child: const Text('All bills'))),
              for (final (i, o) in due.take(4).indexed) Padding(padding: EdgeInsets.only(bottom: i == due.length - 1 || i == 3 ? 0 : 10), child: _BillTicket(bill: o, onPaid: reload)),
            ],
            const SectionHeader('Your habits', hint: 'Small wins that keep the month on track'),
            habits,
            if (!jailReady && jail != null) ...[const SizedBox(height: 12), jail],
            if (d.badges != null && d.badges!.isNotEmpty) ...[const SizedBox(height: 12), BadgesCard(list: d.badges!, onReturn: reload)],
            SectionHeader('This month vs last',
                hint: 'What came in, what went out and what you kept',
                trailing: d.trends.isEmpty ? null : TextButton(onPressed: openTrends, child: const Text('Compare'))),
            CashFlow(
              income: income,
              expense: expense,
              target: toDouble(state.user?['target_savings_rate']),
              incomeNote: vs('income', income),
              expenseNote: vs('expense', expense, lowerIsGood: true),
              keptNote: vs('saved', net),
              lastRate: lastRate,
              lastLabel: lastLabel,
            ),
            if (past.isNotEmpty) ...[
              SectionHeader('Previous months', trailing: TextButton(onPressed: openTrends, child: const Text('Trends'))),
              MonthBars(months: past),
            ],
            const SectionHeader('Net worth', hint: 'Everything you own minus what you owe'),
            Pressable(onTap: () => widget.onNavigate(2), child: _NetWorthCard(wealth: d.wealth, trends: d.trends)),
            const SectionHeader('Snapshot'),
            TileRow(
              FactTile(
                icon: Icons.monitor_heart_outlined,
                label: 'Health',
                value: d.health.isEmpty ? '–' : '${toDouble(d.health['overall_health_score']).toStringAsFixed(1)}/10',
                note: '${d.health['health_score_status'] ?? 'Not worked out yet'}',
                bg: const Color(0xFF5B2A66),
                fg: Colors.white,
                progress: d.health.isEmpty ? null : toDouble(d.health['overall_health_score']) / 10,
                onTap: () => openPage(context, const EssentialsScreen(), pro: ProFeature.health),
              ),
              FactTile(
                icon: Icons.flag_outlined,
                label: 'Goals',
                value: goalTarget > 0 ? percent(goalCurrent / goalTarget * 100, digits: 0) : 'None yet',
                note: '${toInt(d.goals['active_goals'])} active · ${toInt(d.goals['completed_goals'])} done',
                bg: Look.of(context).hero,
                fg: Colors.white,
                progress: goalTarget > 0 ? goalCurrent / goalTarget : null,
                onTap: () => widget.onNavigate(3),
              ),
            ),
            const SizedBox(height: 12),
            TileRow(
              FactTile(
                icon: Icons.credit_card_outlined,
                label: 'Debt',
                value: state.money.compact(d.wealth['total_liabilities_outstanding'], hidden: state.hideAmounts),
                note: 'EMI ${state.money.compact(d.debts['total_monthly_emi'], hidden: state.hideAmounts)} a month',
                bg: Look.coral,
                fg: Look.onCoral,
                onTap: () => openPage(context, const DebtsScreen(), pro: ProFeature.debts),
              ),
              FactTile(
                icon: Icons.health_and_safety_outlined,
                label: 'Insurance',
                value: state.money.compact(d.insurance['total_sum_insured'], hidden: state.hideAmounts),
                note: '${toInt(d.insurance['active_policies'])} active polic${toInt(d.insurance['active_policies']) == 1 ? 'y' : 'ies'}',
                bg: Look.sun,
                fg: Look.onSun,
                onTap: () => openPage(context, const InsuranceScreen(), pro: ProFeature.insurance),
              ),
            ),
            if (gaps.isNotEmpty) ...[
              const SectionHeader('Needs attention'),
              ...gaps.take(3).map((g) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(leading: Icon(Icons.warning_amber_rounded, color: AppColors.warning), title: Text(g)),
                  )),
            ],
            SectionHeader('Recent activity', trailing: TextButton(onPressed: () => widget.onNavigate(1), child: const Text('See all'))),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: recent.isEmpty
                    ? const EmptyState(icon: Icons.receipt_long_outlined, title: 'No transactions yet', message: 'Add your first income or expense from the Money tab.')
                    : Column(children: recent.take(6).map((t) => TransactionTile(tx: t)).toList()),
              ),
            ),
            const SizedBox(height: 40),
          ];
          return ListView(padding: EdgeInsets.zero, children: [
            SpendHero(
              pace: pace,
              expenses: d.monthTransactions,
              stories: stories,
              onReturn: reload,
              income: income > 0 ? income : profileIncome,
              expectedIncome: income <= 0 && profileIncome > 0,
            ),
            for (final w in body) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: w),
          ]);
        },
      ),
    );
  }
}

/// Phone-only version: "N payments to review", or an invitation to turn on
/// reading bank SMS. Hidden in the cloud version.
class _CaptureBanner extends StatelessWidget {
  const _CaptureBanner();

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SmsSync?>();
    if (sync == null) return const SizedBox.shrink();

    final (IconData icon, String title, String subtitle) = switch (sync) {
      _ when sync.pendingCount > 0 => (
          Icons.inbox,
          'new payment${sync.pendingCount == 1 ? '' : 's'} to sort',
          'Swipe through ${sync.pendingCount == 1 ? 'it' : 'them'} in seconds',
        ),
      _ when sync.scanning => (Icons.sms_outlined, 'Reading bank SMS…', 'New payments will appear for review'),
      _ when sync.supported && !sync.granted => (
          Icons.sms_outlined,
          'Record payments automatically',
          'Let Fin2Life read bank SMS on this phone. No typing.',
        ),
      _ => (Icons.inbox_outlined, '', ''),
    };
    if (title.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Block(
        color: Look.sun,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        onTap: () => openInbox(context),
        child: Row(children: [
          if (sync.pendingCount > 0) Text('${sync.pendingCount}', style: figure(40, color: Look.onSun)) else Icon(icon, color: Look.onSun, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(color: Look.onSun, fontWeight: FontWeight.w700, fontSize: 16)),
              Text(subtitle, style: TextStyle(color: Look.onSun, fontSize: 13)),
            ]),
          ),
          Icon(Icons.arrow_forward, color: Look.onSun),
        ]),
      ),
    );
  }
}

class _NetWorthCard extends StatelessWidget {
  const _NetWorthCard({required this.wealth, this.trends = const {}});
  final Map<String, dynamic> wealth;

  /// For "▲ ₹12K since 12 Oct" (phone-only version).
  final Map<String, dynamic> trends;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final pnl = toDouble(wealth['total_assets_pnl']);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: Look.of(context).wealth,
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Net worth', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(state.money.format(wealth['net_worth'], hidden: state.hideAmounts),
                style: figure(32, color: Colors.white)),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _mini('Assets', state.money.compact(wealth['total_assets_current'], hidden: state.hideAmounts))),
            Expanded(child: _mini('Liabilities', state.money.compact(wealth['total_liabilities_outstanding'], hidden: state.hideAmounts))),
            Expanded(child: _mini('Returns', '${pnl >= 0 ? '+' : ''}${percent(wealth['total_assets_pnl_pct'])}')),
          ]),
          if (_growth(state) case final growth?) ...[
            const SizedBox(height: 12),
            Text(growth, style: TextStyle(color: Look.sun, fontWeight: FontWeight.w600, fontSize: 13)),
          ],
        ]),
      ),
    );
  }

  /// Change since about a month ago (or the first net-worth reading).
  String? _growth(AppState state) {
    final w = trends['wealth'] as Map<String, dynamic>?;
    final now = w?['now'] as Map<String, dynamic>?;
    final then = (w?['month_ago'] ?? w?['first']) as Map<String, dynamic>?;
    if (now == null || then == null || then['date'] == now['date']) return null;
    final change = toDouble(now['net_worth']) - toDouble(then['net_worth']);
    final money = state.money.compact(change.abs(), hidden: state.hideAmounts);
    return '${change >= 0 ? '▲' : '▼'} $money since ${shortDate(toDate(then['date']))}';
  }

  Widget _mini(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
      ]);
}

class _NoSpendTile extends StatelessWidget {
  const _NoSpendTile({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) => Block(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('$days', style: figure(34, color: Look.of(context).ink)),
          const SizedBox(height: 10),
          Text('no-spend day${days == 1 ? '' : 's'} this month', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.3)),
        ]),
      );
}

/// What the user chose to try this month, and how it is going.
class _ChallengeTile extends StatelessWidget {
  const _ChallengeTile({required this.challenge, required this.pace, required this.expenses});
  final Challenge challenge;
  final MonthPace pace;
  final List<Map<String, dynamic>> expenses;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final p = challenge.progress(pace, expenses);
    final days = challenge.kind == 'no_spend';
    final done = days && p.value >= challenge.target;
    final String note = done
        ? 'Done. Well played!'
        : days
            ? '${p.value.round()} of ${challenge.target.round()} so far'
            : p.ok
                ? '${state.money.compact(p.value, hidden: state.hideAmounts)} so far'
                : 'Over by ${state.money.compact(p.value - challenge.target, hidden: state.hideAmounts)}';
    final color = done ? AppColors.income : (p.ok ? AppColors.brand : AppColors.expense);
    return Block(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(challenge.title(state.money, hidden: state.hideAmounts), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.3)),
        const SizedBox(height: 10),
        ProgressBar(value: p.fraction, color: color),
        const SizedBox(height: 6),
        Text(note, style: TextStyle(fontSize: 13, color: look.mute)),
      ]),
    );
  }
}

/// The next bill, like a ticket, with its button.
class _BillTicket extends StatelessWidget {
  const _BillTicket({required this.bill, required this.onPaid});
  final Map<String, dynamic> bill;
  final VoidCallback onPaid;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final date = toDate(bill['occurrence_date']) ?? DateTime.now();
    final income = bill['flow_type'] == 'INCOME';
    final now = DateTime.now();
    final days = DateTime(date.year, date.month, date.day).difference(DateTime(now.year, now.month, now.day)).inDays;
    final when = days < 0 ? 'overdue' : (days == 0 ? 'due today' : (days == 1 ? 'due tomorrow' : 'due in $days days'));
    return Block(
      padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
      child: Row(children: [
        SizedBox(
          width: 48,
          child: Column(children: [
            Text(DateFormat('EEE').format(date).toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.expense)),
            Text('${date.day}', style: figure(26, color: look.ink)),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(bill['description'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            Text('${state.money.format(bill['amount'], hidden: state.hideAmounts)} $when', style: TextStyle(fontSize: 13, color: look.mute)),
          ]),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: () async {
            if (await markOccurrenceDone(context, bill)) onPaid();
          },
          child: Text(income ? 'Received' : 'Mark paid'),
        ),
      ]),
    );
  }
}

/// How the month is going against the limit: spending so far, and how much
/// of the month has passed.
class _PaceTile extends StatelessWidget {
  const _PaceTile({required this.pace});
  final MonthPace pace;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final limit = pace.limit;
    if (limit == null) {
      return Block(
        onTap: () => showLimitSheet(context, pace),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Icon(Icons.speed_outlined, size: 28, color: AppColors.brand),
          SizedBox(height: 10),
          Text('Set a monthly limit', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.3)),
        ]),
      );
    }
    final used = pace.spent / limit, passed = pace.today / pace.days.length;
    final ahead = used > passed + 0.05;
    return Block(
      onTap: () => showLimitSheet(context, pace),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('${(used * 100).round()}%', style: figure(34, color: ahead ? AppColors.expense : look.ink)),
        const SizedBox(height: 8),
        ProgressBar(value: used, color: ahead ? AppColors.expense : AppColors.brand),
        const SizedBox(height: 6),
        Text('of the limit, ${(passed * 100).round()}% of the month', style: TextStyle(fontSize: 13, color: look.mute, height: 1.3)),
      ]),
    );
  }
}

/// For new users: a few steps that make Home useful, ticked off as they are
/// done. Goes away when all are done or the user closes it.
class _GetStarted extends StatelessWidget {
  const _GetStarted({required this.hasIncome, required this.hasPayments, required this.pace, required this.onNavigate, required this.onReturn});
  final bool hasIncome, hasPayments;
  final MonthPace pace;
  final ValueChanged<int> onNavigate;
  final VoidCallback onReturn;

  static const closedId = 'start-closed';
  static const limitId = 'start-limit';

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<UiPrefs?>();
    if (prefs == null || prefs.done.contains(closedId)) return const SizedBox.shrink();
    final sync = context.watch<SmsSync?>();
    final look = Look.of(context);
    final steps = <({String title, String note, bool done, VoidCallback onTap})>[
      (
        title: 'Add your monthly income',
        note: 'Your salary lets Fin2Life work out what is safe to spend.',
        done: hasIncome,
        onTap: () => openPage(context, const ProfileScreen()).then((_) => onReturn()),
      ),
      if (sync != null && sync.supported)
        (
          title: 'Let Fin2Life read bank SMS',
          note: 'Payments then come in by themselves. Nothing leaves your phone.',
          done: sync.granted,
          onTap: () => openInbox(context).then((_) => onReturn()),
        ),
      (
        title: 'Add your first payment',
        note: 'Type one in, or sort one from the inbox.',
        done: hasPayments,
        onTap: () => onNavigate(1),
      ),
      (
        title: 'Check your monthly limit',
        note: 'The most you want to spend in a month, bills included.',
        done: prefs.done.contains(limitId),
        onTap: () {
          prefs.markDone(limitId);
          showLimitSheet(context, pace);
        },
      ),
    ];
    final left = steps.where((x) => !x.done).length;
    if (left == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Block(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Get started', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text('${steps.length - left} of ${steps.length} done', style: TextStyle(fontSize: 13, color: look.mute)),
              ]),
            ),
            IconButton(tooltip: 'Hide these steps', onPressed: () => prefs.markDone(closedId), icon: const Icon(Icons.close)),
          ]),
          const SizedBox(height: 6),
          ProgressBar(value: (steps.length - left) / steps.length, color: AppColors.brand),
          const SizedBox(height: 6),
          for (final x in steps)
            Pressable(
              onTap: x.done ? null : x.onTap,
              label: '${x.title}. ${x.done ? 'Done' : x.note}',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Icon(x.done ? Icons.check_circle : Icons.radio_button_unchecked, color: x.done ? AppColors.income : look.mute),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(x.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            decoration: x.done ? TextDecoration.lineThrough : null,
                            color: x.done ? look.mute : null,
                          )),
                      if (!x.done) Text(x.note, style: TextStyle(fontSize: 13, color: look.mute, height: 1.3)),
                    ]),
                  ),
                  if (!x.done) Icon(Icons.chevron_right, color: look.mute),
                ]),
              ),
            ),
          if (AppConfig.isLocal)
            TextButton.icon(
              onPressed: () => openPage(context, const GuideScreen()),
              icon: const Icon(Icons.menu_book_outlined, size: 20),
              label: const Text('How Fin2Life works'),
            ),
        ]),
      ),
    );
  }
}
