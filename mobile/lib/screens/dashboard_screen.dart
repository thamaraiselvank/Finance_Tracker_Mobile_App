import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../capture/sms_sync.dart';
import '../core/app_state.dart';
import '../core/format.dart';
import '../core/month_math.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../core/ui_prefs.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import '../widgets/transaction_tile.dart';
import 'essentials_screen.dart';
import 'insights_screen.dart';
import 'trends_screen.dart';
import 'review_inbox_screen.dart';
import 'home_hero.dart';
import 'story_screen.dart';
import 'schedules_screen.dart';

/// Top 4 expense categories this month as labelled bars.
class _TopSpending extends StatelessWidget {
  const _TopSpending({required this.transactions, required this.total});
  final List<Map<String, dynamic>> transactions;
  final double total;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final byCat = <String, (double, String?)>{};
    for (final t in transactions) {
      final name = t['category_name']?.toString() ?? 'Uncategorised';
      final prev = byCat[name];
      byCat[name] = ((prev?.$1 ?? 0) + toDouble(t['amount']), t['category_color'] as String?);
    }
    final sorted = byCat.entries.toList()..sort((a, b) => b.value.$1.compareTo(a.value.$1));
    final sum = total > 0 ? total : sorted.fold<double>(0, (s, e) => s + e.value.$1);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          for (var i = 0; i < sorted.length && i < 4; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(sorted[i].key, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Text(state.money.format(sorted[i].value.$1, hidden: state.hideAmounts), style: const TextStyle(fontWeight: FontWeight.w600)),
                  SizedBox(width: 44, child: Text(percent(sum > 0 ? sorted[i].value.$1 / sum * 100 : 0, digits: 0), textAlign: TextAlign.right)),
                ]),
                const SizedBox(height: 4),
                ProgressBar(value: sum > 0 ? sorted[i].value.$1 / sum : 0, color: blockColors[i].$1),
              ]),
            ),
        ]),
      ),
    );
  }
}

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
  DashboardData(this.wealth, this.cashflow, this.goals, this.debts, this.insurance, this.monthTransactions, this.occurrences, this.health, this.insights, this.trends, this.lastMonth);
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.onNavigate, this.onInbox});
  final ValueChanged<int> onNavigate;

  /// Opens the inbox the way the middle button does.
  final VoidCallback? onInbox;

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
    return DashboardData(results[0], results[1], results[2], results[3], results[4], results[5], results[6], results[7],
        results.length > 9 ? results[9] as List<Map<String, dynamic>> : const [], results.length > 10 ? results[10] as Map<String, dynamic> : const {},
        results[8] as List<Map<String, dynamic>>);
  }

  /// Overdue (this month) and not-yet-done items in the next 7 days.
  List<Map<String, dynamic>> _dueSoon(List<Map<String, dynamic>> occ) {
    final last = DateTime.now().add(const Duration(days: 7));
    return occ.where((o) => (o['status'] == 'overdue' || o['status'] == 'upcoming') && !(toDate(o['occurrence_date'])?.isAfter(last) ?? false)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    return Scaffold(
      body: AsyncView<DashboardData>(
        key: _view,
        load: _load,
        builder: (context, d, reload) {
          final income = toDouble(d.cashflow['total_income']);
          final expense = toDouble(d.cashflow['total_expense']);
          final net = toDouble(d.cashflow['net_savings']);
          final savingsRate = income > 0 ? (net / income * 100) : 0.0;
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
          final bill = _dueSoon(d.occurrences).firstOrNull;

          final body = <Widget>[
            const SizedBox(height: 16),
            _CaptureBanner(onReturn: reload, onOpen: widget.onInbox),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (d.lastMonth.isNotEmpty) ...[
                  Expanded(child: _StoryTile(month: DateTime(now.year, now.month - 1), onReturn: reload)),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: challenge != null && challenge.isFor(now)
                      ? _ChallengeTile(challenge: challenge, pace: pace, expenses: d.monthTransactions)
                      : _NoSpendTile(days: pace.noSpendDays),
                ),
              ]),
            ),
            if (bill != null) ...[const SizedBox(height: 12), _BillTicket(bill: bill, onPaid: reload)],
            const SizedBox(height: 12),
            Pressable(onTap: () => widget.onNavigate(2), child: _NetWorthCard(wealth: d.wealth, trends: d.trends)),
            SectionHeader('This month', trailing: d.trends.isEmpty ? null : TextButton(onPressed: openTrends, child: const Text('Compare'))),
            StatGrid(children: [
              StatTile(label: 'Income', value: state.money.compact(income, hidden: state.hideAmounts), color: AppColors.income, icon: Icons.south_west, subtitle: vs('income', income)),
              StatTile(label: 'Expenses', value: state.money.compact(expense, hidden: state.hideAmounts), color: AppColors.expense, icon: Icons.north_east, subtitle: vs('expense', expense, lowerIsGood: true)),
              StatTile(label: 'Net savings', value: state.money.compact(net, hidden: state.hideAmounts), color: net >= 0 ? AppColors.income : AppColors.expense, icon: Icons.savings_outlined, subtitle: vs('saved', net)),
              StatTile(
                label: 'Savings rate',
                value: percent(savingsRate, digits: 0),
                icon: Icons.percent,
                subtitle: [
                  if (lastRate != null) '$lastLabel ${percent(lastRate, digits: 0)}',
                  'target ${percent(state.user?['target_savings_rate'], digits: 0)}',
                ].join(' · '),
              ),
            ]),
            InsightsCard(insights: d.insights, onChanged: reload),
            if (d.trends['months'] is List) _RecentMonths(months: (d.trends['months'] as List).cast<Map<String, dynamic>>(), onMore: openTrends),
            if (d.monthTransactions.isNotEmpty) ...[
              SectionHeader('Top spending this month', trailing: TextButton(onPressed: () => widget.onNavigate(1), child: const Text('Breakdown'))),
              _TopSpending(transactions: d.monthTransactions, total: expense),
            ],
            if (_dueSoon(d.occurrences).isNotEmpty) ...[
              SectionHeader(
                'Due in the next 7 days',
                trailing: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SchedulesScreen())), child: const Text('All bills')),
              ),
              Card(
                child: Column(children: [
                  for (final o in _dueSoon(d.occurrences).take(4))
                    ListTile(
                      dense: true,
                      leading: Icon(
                        o['status'] == 'overdue' ? Icons.error_outline : (o['flow_type'] == 'INCOME' ? Icons.south_west : Icons.event_outlined),
                        color: o['status'] == 'overdue' ? AppColors.expense : (o['flow_type'] == 'INCOME' ? AppColors.income : theme.colorScheme.primary),
                      ),
                      title: Text(o['description'].toString()),
                      subtitle: Text(o['status'] == 'overdue' ? 'Overdue since ${shortDate(toDate(o['occurrence_date']))}' : 'Due ${shortDate(toDate(o['occurrence_date']))}'),
                      trailing: MoneyText(o['amount'], style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                ]),
              ),
            ],
            const SectionHeader('Snapshot'),
            Card(
              child: Column(children: [
                if (d.health.isNotEmpty) ...[
                  _SnapshotRow(
                    icon: Icons.monitor_heart_outlined,
                    title: 'Financial health',
                    subtitle: '${d.health['health_score_status'] ?? '—'} • ${toDouble(d.health['emergency_runway_months']).toStringAsFixed(1)} months emergency runway',
                    trailing: '${toDouble(d.health['overall_health_score']).toStringAsFixed(1)}/10',
                    progress: toDouble(d.health['overall_health_score']) / 10,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProGate(feature: ProFeature.health, child: EssentialsScreen()))),
                  ),
                  const Divider(height: 1),
                ],
                _SnapshotRow(
                  icon: Icons.flag_outlined,
                  title: 'Goals',
                  subtitle: '${toInt(d.goals['active_goals'])} active • ${toInt(d.goals['completed_goals'])} completed',
                  trailing: goalTarget > 0 ? percent(goalCurrent / goalTarget * 100, digits: 0) : '—',
                  progress: goalTarget > 0 ? goalCurrent / goalTarget : null,
                  onTap: () => widget.onNavigate(3),
                ),
                const Divider(height: 1),
                _SnapshotRow(
                  icon: Icons.credit_card_outlined,
                  title: 'Debt outstanding',
                  subtitle: '${toInt(d.debts['number_of_debts'])} debts • EMI ${state.money.compact(d.debts['total_monthly_emi'], hidden: state.hideAmounts)}/mo',
                  trailing: state.money.compact(d.wealth['total_liabilities_outstanding'], hidden: state.hideAmounts),
                  onTap: () => widget.onNavigate(4),
                ),
                const Divider(height: 1),
                _SnapshotRow(
                  icon: Icons.health_and_safety_outlined,
                  title: 'Insurance',
                  subtitle: '${toInt(d.insurance['active_policies'])} active policies',
                  trailing: state.money.compact(d.insurance['total_sum_insured'], hidden: state.hideAmounts),
                  onTap: () => widget.onNavigate(4),
                ),
              ]),
            ),
            if (gaps.isNotEmpty) ...[
              const SectionHeader('Needs attention'),
              ...gaps.take(3).map((g) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(leading: const Icon(Icons.warning_amber_rounded, color: AppColors.warning), title: Text(g)),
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
            SpendHero(pace: pace, expenses: d.monthTransactions, onMore: () => widget.onNavigate(4)),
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
  const _CaptureBanner({required this.onReturn, this.onOpen});
  final VoidCallback onReturn;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SmsSync?>();
    if (sync == null) return const SizedBox.shrink();

    Future<void> open() async {
      if (onOpen != null) return onOpen!();
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewInboxScreen(cards: true)));
      onReturn();
    }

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
          'Let Finverse read bank SMS on this phone. No typing.',
        ),
      _ => (Icons.inbox_outlined, '', ''),
    };
    if (title.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Block(
        color: Look.sun,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        onTap: open,
        child: Row(children: [
          if (sync.pendingCount > 0) Text('${sync.pendingCount}', style: figure(40, color: Look.onSun)) else Icon(icon, color: Look.onSun, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: Look.onSun, fontWeight: FontWeight.w700, fontSize: 16)),
              Text(subtitle, style: const TextStyle(color: Look.onSun, fontSize: 13)),
            ]),
          ),
          const Icon(Icons.arrow_forward, color: Look.onSun),
        ]),
      ),
    );
  }
}

/// Earned / spent / saved for the last three full months, on the Home screen.
class _RecentMonths extends StatelessWidget {
  const _RecentMonths({required this.months, required this.onMore});
  final List<Map<String, dynamic>> months;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    // Newest first: the month before it is the next item.
    final past = months.where((m) => m['partial'] != true && (toDouble(m['income']) > 0 || toDouble(m['expense']) > 0)).toList().reversed.toList();
    if (past.isEmpty) return const SizedBox.shrink();
    String c(dynamic v) => state.money.compact(v, hidden: state.hideAmounts);
    final muted = theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader('Previous months', trailing: TextButton(onPressed: onMore, child: const Text('Trends'))),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(children: [
            Row(children: [
              Expanded(flex: 3, child: Text('Month', style: muted)),
              Expanded(flex: 3, child: Text('Earned', style: muted, textAlign: TextAlign.right)),
              Expanded(flex: 3, child: Text('Spent', style: muted, textAlign: TextAlign.right)),
              Expanded(flex: 3, child: Text('Saved', style: muted, textAlign: TextAlign.right)),
            ]),
            for (var i = 0; i < past.length && i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Expanded(flex: 3, child: Text(past[i]['label'] as String, style: const TextStyle(fontWeight: FontWeight.w600))),
                  Expanded(flex: 3, child: Text(c(past[i]['income']), textAlign: TextAlign.right)),
                  Expanded(
                    flex: 3,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(c(past[i]['expense'])),
                      // Against the month before it.
                      if (i + 1 < past.length)
                        if (changeOf(toDouble(past[i]['expense']), toDouble(past[i + 1]['expense']), lowerIsGood: true) case final ch?)
                          Text(ch.text, style: TextStyle(fontSize: 11, color: ch.color, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      c(past[i]['saved']),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontWeight: FontWeight.w700, color: toDouble(past[i]['saved']) >= 0 ? AppColors.income : AppColors.expense),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    ]);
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
            Text(growth, style: const TextStyle(color: Look.sun, fontWeight: FontWeight.w600, fontSize: 13)),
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

class _SnapshotRow extends StatelessWidget {
  const _SnapshotRow({required this.icon, required this.title, required this.subtitle, required this.trailing, this.progress, this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final String trailing;
  final double? progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
        if (progress != null) ...[const SizedBox(height: 6), ProgressBar(value: progress!)],
      ]),
      trailing: Text(trailing, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}

/// Last month, told in a few pages.
class _StoryTile extends StatelessWidget {
  const _StoryTile({required this.month, required this.onReturn});
  final DateTime month;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) => Block(
        color: Look.blue,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StoryScreen(month: month))).then((_) => onReturn()),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Icon(Icons.auto_stories_outlined, color: Look.sun, size: 28),
          const SizedBox(height: 14),
          Text('Your ${DateFormat('MMMM').format(month)} story', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600, height: 1.3)),
        ]),
      );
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
            Text(DateFormat('EEE').format(date).toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.expense)),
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
