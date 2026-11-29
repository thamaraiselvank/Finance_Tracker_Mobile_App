import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../capture/sms_sync.dart';
import '../config.dart';
import '../core/app_state.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../insights/insight_alerts.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import 'ai_advisor_screen.dart';
import 'dashboard_screen.dart';
import 'goals_screen.dart';
import 'insights_screen.dart';
import 'money_screen.dart';
import 'more_screen.dart';
import 'review_inbox_screen.dart';
import 'wealth_screen.dart';

/// Main app shell with bottom navigation. Each tab keeps its state. The
/// middle button opens the inbox; More is behind the profile button on Home.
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

  @override
  void initState() {
    super.initState();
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

  /// 0 Home, 1 Money, 2 Wealth, 3 Goals, 4 More (a page of its own).
  void _goTo(int index) {
    if (index == 4) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const MoreScreen())).then((_) => _refresh());
      return;
    }
    if (index == _index) return;
    setState(() => _index = index);
    if (index == 0) _home.currentState?.reload();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() => _moneyVersion++);
    _home.currentState?.reload();
  }

  Future<void> _middle() async {
    if (context.services.capture != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewInboxScreen(cards: true)));
    } else {
      await showFormSheet<bool>(context, title: 'Add transaction', child: const TransactionForm());
    }
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(key: _home, onNavigate: _goTo, onInbox: _middle),
      MoneyScreen(key: ValueKey(_moneyVersion)),
      const ProGate(feature: ProFeature.wealth, child: WealthScreen()),
      const ProGate(feature: ProFeature.goals, child: GoalsScreen()),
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
      bottomNavigationBar: BottomTabs(
        index: _index,
        onSelect: _goTo,
        onMiddle: _middle,
        inbox: context.services.capture != null,
        waiting: context.watch<SmsSync?>()?.pendingCount ?? 0,
      ),
    );
  }
}

/// Home, Money, the big middle button, Wealth, Goals.
class BottomTabs extends StatelessWidget {
  const BottomTabs({super.key, required this.index, required this.onSelect, required this.onMiddle, required this.inbox, required this.waiting});
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onMiddle;

  /// The middle button is the inbox (else: add a transaction).
  final bool inbox;
  final int waiting;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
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
              AnimatedScale(scale: on ? 1.12 : 1, duration: const Duration(milliseconds: 180), curve: Curves.easeOutBack, child: Icon(on ? selectedIcon : icon, color: color, size: 25)),
              const SizedBox(height: 3),
              Text(label, style: TextStyle(fontSize: 12, fontWeight: on ? FontWeight.w700 : FontWeight.w600, color: color)),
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
          height: 72,
          child: Row(children: [
            tab(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
            tab(1, Icons.dashboard_outlined, Icons.dashboard_rounded, 'Money'),
            Pressable(
              onTap: onMiddle,
              label: inbox ? (waiting > 0 ? 'Inbox, $waiting payments waiting' : 'Inbox') : 'Add transaction',
              child: SizedBox(
                width: 76,
                child: Center(
                  child: Stack(clipBehavior: Clip.none, children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(color: look.inboxBg, shape: BoxShape.circle),
                      child: Icon(inbox ? Icons.inbox_rounded : Icons.add, color: look.inboxFg, size: 28),
                    ),
                    if (inbox && waiting > 0)
                      Positioned(
                        top: -2,
                        right: -4,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 23, minHeight: 23),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: const ShapeDecoration(color: Look.sun, shape: StadiumBorder()),
                          child: Text(waiting > 99 ? '99+' : '$waiting', style: const TextStyle(color: Look.onSun, fontWeight: FontWeight.w700, fontSize: 13)),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
            tab(2, Icons.trending_up, Icons.trending_up, 'Wealth'),
            tab(3, Icons.flag_outlined, Icons.flag_rounded, 'Goals'),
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
