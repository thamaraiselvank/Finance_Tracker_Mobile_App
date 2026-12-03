import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import '../widgets/top_actions.dart';
import 'achievements_screen.dart';
import 'assessment_screen.dart';
import 'calculators_screen.dart';
import 'debts_screen.dart';
import 'essentials_screen.dart';
import 'heatmap_screen.dart';
import 'home_sections.dart';
import 'impulse_jail_screen.dart';
import 'insurance_screen.dart';
import 'learn_screen.dart';
import 'schedules_screen.dart';
import 'tax_screen.dart';

/// Last tab: how safe the user is, and the tools to plan ahead.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => PlanScreenState();
}

class PlanScreenState extends State<PlanScreen> {
  final _view = GlobalKey<AsyncViewState<({Json health, Json insurance, Json debts})>>();
  void reload() => _view.currentState?.reload();

  Future<({Json health, Json insurance, Json debts})> _load() async {
    final s = context.services;
    Future<Json> safe(Future<Json> f) => f.catchError((_) => <String, dynamic>{});
    final r = await Future.wait([safe(s.essentials.healthCheck()), safe(s.insurance.summary()), safe(s.debts.summary())]);
    return (health: r[0], insurance: r[1], debts: r[2]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AsyncView(
          key: _view,
          load: _load,
          builder: (context, d, reload) {
            final state = context.watch<AppState>();
            final look = Look.of(context);
            String c(dynamic v) => state.money.compact(v, hidden: state.hideAmounts);
            final h = d.health, ins = d.insurance;
            final score = toDouble(h['overall_health_score']);
            final policies = toInt(ins['active_policies']), debts = toInt(d.debts['number_of_debts']);
            final renewal = toDate(ins['next_renewal_date']);
            final gaps = ((ins['critical_gaps'] as List?) ?? const []).map((e) => e.toString()).toList();
            final runway = toDouble(h['emergency_runway_months']);
            const bg = Color(0xFF5B2A66), soft = Color(0xFF74407F);
            void open(Widget page, {ProFeature? pro}) => openPage(context, page, pro: pro);

            final body = <Widget>[
              const SizedBox(height: 16),
              TileRow(
                FactTile(
                  icon: Icons.health_and_safety_outlined,
                  label: 'Insurance',
                  value: policies == 0 ? 'None yet' : c(ins['total_sum_insured']),
                  note: policies == 0
                      ? 'Add your policies'
                      : [
                          '$policies polic${policies == 1 ? 'y' : 'ies'}',
                          if (renewal != null) 'renews ${shortDate(renewal)}',
                        ].join(' · '),
                  bg: Look.sun,
                  fg: Look.onSun,
                  onTap: () => open(const InsuranceScreen(), pro: ProFeature.insurance),
                ),
                FactTile(
                  icon: Icons.credit_card_outlined,
                  label: 'Debts & loans',
                  value: debts == 0 ? 'None' : c(d.debts['total_outstanding']),
                  note: debts == 0 ? 'Nothing owed' : '$debts loan${debts == 1 ? '' : 's'} · EMI ${c(d.debts['total_monthly_emi'])}',
                  bg: Look.coral,
                  fg: Look.onCoral,
                  onTap: () => open(const DebtsScreen(), pro: ProFeature.debts),
                ),
              ),
              const SizedBox(height: 12),
              TileRow(
                FactTile(
                  icon: Icons.savings_outlined,
                  label: 'Emergency fund',
                  value: h.isEmpty ? '–' : '${runway.toStringAsFixed(1)} months',
                  note: 'Aim for 6 months of expenses',
                  bg: const Color(0xFF0B5B4F),
                  fg: Colors.white,
                  progress: h.isEmpty ? null : runway / 6,
                  onTap: () => open(const EssentialsScreen(), pro: ProFeature.health),
                ),
                FactTile(
                  icon: Icons.event_repeat,
                  label: 'Bills & recurring',
                  value: 'See all',
                  note: 'Rent, EMIs, subscriptions, salary',
                  bg: Look.blue,
                  fg: Colors.white,
                  onTap: () => open(const SchedulesScreen()),
                ),
              ),
              if (gaps.isNotEmpty) ...[
                const SectionHeader('Needs attention'),
                for (final g in gaps.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Block(
                      onTap: () => open(const InsuranceScreen(), pro: ProFeature.insurance),
                      child: Row(children: [
                        const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
                        const SizedBox(width: 12),
                        Expanded(child: Text(g, style: const TextStyle(fontSize: 15))),
                      ]),
                    ),
                  ),
              ],
              const SectionHeader('Tools'),
              for (final (icon, title, note, page, pro) in <(IconData, String, String, Widget, ProFeature?)>[
                if (context.services.impulse != null) (Icons.lock_clock_outlined, 'Impulse Jail', 'Wait before you buy, keep what you let go', const ImpulseJailScreen(), null),
                if (context.services.badges != null) (Icons.emoji_events_outlined, 'Badges', 'No-Spend Warrior, Budget Ninja and more', const AchievementsScreen(), null),
                (Icons.calendar_month_outlined, 'Spending calendar', 'Every day coloured by what went out', const HeatmapScreen(), null),
                (Icons.fact_check_outlined, 'Financial check-up', '15 questions, personalised next steps', const AssessmentScreen(), ProFeature.checkup),
                (Icons.receipt_outlined, 'Income tax estimate', 'Old vs new regime', const TaxScreen(), ProFeature.tax),
                (Icons.calculate_outlined, 'Calculators', 'SIP, EMI, FIRE and more', const CalculatorsScreen(), null),
                (Icons.school_outlined, 'Learn', 'Money basics and glossary', const LearnScreen(), null),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Block(
                    onTap: () => open(page, pro: pro),
                    child: Row(children: [
                      CircleAvatar(radius: 22, backgroundColor: look.track, child: Icon(icon, color: look.navOn)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          Text(note, style: TextStyle(fontSize: 13, color: look.mute)),
                        ]),
                      ),
                      if (pro != null) const ProBadge(),
                      const Icon(Icons.chevron_right),
                    ]),
                  ),
                ),
              const SizedBox(height: 40),
            ];

            return ListView(padding: EdgeInsets.zero, children: [
              HeroTop(
                color: bg,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Expanded(child: Text('Plan', style: figure(26, color: Colors.white))), const TopActions(onColour: true, soft: soft)]),
                  const SizedBox(height: 18),
                  Pressable(
                    onTap: () => open(const EssentialsScreen(), pro: ProFeature.health),
                    child: Row(children: [
                      Ring(
                        value: score / 10,
                        size: 112,
                        width: 13,
                        color: Look.sun,
                        track: soft,
                        child: Text(h.isEmpty ? '–' : score.toStringAsFixed(1), style: figure(34, color: Colors.white)),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Financial health, out of 10', style: TextStyle(color: Color(0xFFE5D3EC), fontSize: 14)),
                          Text(h['health_score_status']?.toString() ?? 'Not worked out yet', style: figure(26, color: Colors.white)),
                          const SizedBox(height: 4),
                          const Text('Tap to see what makes it up', style: TextStyle(color: Colors.white, fontSize: 14)),
                        ]),
                      ),
                    ]),
                  ),
                ]),
              ),
              for (final w in body) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: w),
            ]);
          },
        ),
      );
}
