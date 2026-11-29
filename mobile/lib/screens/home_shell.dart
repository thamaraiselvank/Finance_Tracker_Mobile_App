import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../core/app_state.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../insights/insight_alerts.dart';
import '../widgets/top_actions.dart';
import 'ai_advisor_screen.dart';
import 'dashboard_screen.dart';
import 'goals_screen.dart';
import 'insights_screen.dart';
import 'money_screen.dart';
import 'plan_screen.dart';
import 'wealth_screen.dart';

/// Main app shell with bottom navigation. Each tab keeps its state. The
/// inbox and the profile are at the top of every tab.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// Goes up when payments were added elsewhere, so Money reads them again.
  int _moneyVersion = 0;
  final _home = GlobalKey<DashboardScreenState>();
  final _plan = GlobalKey<PlanScreenState>();

  @override
  void initState() {
    super.initState();
    dataVersion.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final alerts = context.read<InsightAlerts?>();
      if (alerts == null) return;
      // Opened by tapping a notification: go where it points.
      final target = alerts.takeLaunchTarget();
      if (target != null) openInsightTarget(context, target);
      alerts.askOnce();
    });
  }

  @override
  void dispose() {
    dataVersion.removeListener(_refresh);
    super.dispose();
  }

  /// 0 Home, 1 Money, 2 Wealth, 3 Goals, 4 Plan.
  void _goTo(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    if (index == 0) _home.currentState?.reload();
    if (index == 4) _plan.currentState?.reload();
  }

  /// Something changed on another page.
  void _refresh() {
    if (!mounted) return;
    setState(() => _moneyVersion++);
    _home.currentState?.reload();
    _plan.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(key: _home, onNavigate: _goTo),
      MoneyScreen(key: ValueKey(_moneyVersion)),
      const ProGate(feature: ProFeature.wealth, actions: [TopActions(), SizedBox(width: 12)], child: WealthScreen()),
      const ProGate(feature: ProFeature.goals, actions: [TopActions(), SizedBox(width: 12)], child: GoalsScreen()),
      PlanScreen(key: _plan),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      // The AI advisor is only in the cloud version (the phone-only version
      // sends nothing anywhere); insights are on the Home screen instead.
      floatingActionButton: _index == 0 && !AppConfig.isLocal
          ? FloatingActionButton(heroTag: null,
              tooltip: 'AI advisor',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiAdvisorScreen())),
              child: const Icon(Icons.auto_awesome),
            )
          : null,
      bottomNavigationBar: BottomTabs(index: _index, onSelect: _goTo),
    );
  }
}

class BottomTabs extends StatelessWidget {
  const BottomTabs({super.key, required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget tab(int i, IconData icon, IconData selectedIcon, String label) {
      final on = i == index;
      final color = on ? look.navOn : look.mute;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          child: InkResponse(
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(i);
            },
            radius: 36,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.symmetric(horizontal: on ? 18 : 10, vertical: 4),
                decoration: ShapeDecoration(color: on ? (dark ? look.heroSoft : const Color(0xFFCFE8DF)) : Colors.transparent, shape: const StadiumBorder()),
                child: Icon(on ? selectedIcon : icon, color: color, size: 24),
              ),
              const SizedBox(height: 3),
              Text(label, maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: on ? FontWeight.w700 : FontWeight.w600, color: color)),
            ]),
          ),
        ),
      );
    }

    return Material(
      color: look.nav,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 54 + MediaQuery.textScalerOf(context).scale(16),
          child: Row(children: [
            tab(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
            tab(1, Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded, 'Money'),
            tab(2, Icons.trending_up, Icons.trending_up, 'Wealth'),
            tab(3, Icons.flag_outlined, Icons.flag_rounded, 'Goals'),
            tab(4, Icons.shield_outlined, Icons.shield_rounded, 'Plan'),
          ]),
        ),
      ),
    );
  }
}

/// Eye icon that hides/shows all money amounts in the app.
class HideAmountsButton extends StatelessWidget {
  const HideAmountsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final hidden = context.select<AppState, bool>((s) => s.hideAmounts);
    return IconButton(
      tooltip: hidden ? 'Show amounts' : 'Hide amounts',
      icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
      onPressed: () => context.read<AppState>().toggleHideAmounts(),
    );
  }
}
