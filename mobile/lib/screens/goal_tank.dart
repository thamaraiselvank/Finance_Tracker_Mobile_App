import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../widgets/pieces.dart';

/// Top of Goals: one goal as a tank that fills up, and a slider to see when
/// it would be ready.
class GoalTank extends StatefulWidget {
  const GoalTank({super.key, required this.goals, required this.onAdd});

  /// Active goals.
  final List<Json> goals;
  final ValueChanged<Json> onAdd;

  @override
  State<GoalTank> createState() => _GoalTankState();
}

class _GoalTankState extends State<GoalTank> {
  String? _id;

  /// What-if saving a month, by goal.
  final _rate = <String, double>{};

  static const _colors = [Color(0xFF0B7A68), Color(0xFF1F4FA3), Color(0xFFA63A22)];

  /// Rounded to something a person would say.
  static double _nice(double v) {
    final step = v >= 20000 ? 1000.0 : (v >= 2000 ? 500.0 : 100.0);
    return math.max(step, (v / step).round() * step);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final goals = widget.goals;
    if (goals.isEmpty) return const SizedBox.shrink();
    final index = math.max(0, goals.indexWhere((g) => g['id'].toString() == _id));
    final goal = goals[index];
    final id = goal['id'].toString();
    final target = toDouble(goal['target_amount']), saved = toDouble(goal['current_amount']);
    final fraction = target > 0 ? (saved / target).clamp(0.0, 1.0) : 0.0;
    final left = math.max(0.0, target - saved);
    final color = _colors[index % _colors.length];
    String m(double v) => state.money.format(v, hidden: state.hideAmounts);

    final plan = toDouble((goal['saving_history'] as Map?)?['plan']);
    final suggested = toDouble(goal['suggested_monthly_savings']);
    final base = _nice(plan > 0 ? plan : (suggested > 0 ? suggested : left / 12));
    final low = _nice(base * 0.3), high = math.max(low * 2, _nice(base * 3));
    final rate = (_rate[id] ?? base).clamp(low, high);
    int months(double r) => (left / r).ceil();
    final need = months(rate), usual = months(base);
    final now = DateTime.now();
    final ready = DateTime(now.year, now.month + need);
    final gap = usual - need;
    String count(int n) => n == 1 ? '1 month' : '$n months';

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (goals.length > 1)
        SizedBox(
          height: 56,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.only(bottom: 10), children: [
            for (final g in goals)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(g['goal_name'].toString(), style: TextStyle(color: g == goal ? Colors.white : look.ink)),
                  selected: g == goal,
                  onSelected: (_) => setState(() => _id = g['id'].toString()),
                ),
              ),
          ]),
        ),
      ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: SizedBox(
          height: 262,
          child: LayoutBuilder(
            builder: (context, box) => Stack(children: [
              Positioned.fill(child: ColoredBox(color: look.track)),
              TweenAnimationBuilder<double>(
                key: ValueKey(id),
                tween: Tween(begin: 0, end: fraction),
                duration: Duration(milliseconds: reduceMotion(context) ? 0 : 800),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: box.maxHeight * v,
                  child: DecoratedBox(decoration: BoxDecoration(color: color, border: v > 0 ? const Border(top: BorderSide(color: Look.sun, width: 4)) : null)),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                top: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(20)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(goal['goal_name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        Text('${m(saved)} of ${m(target)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: look.mute)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    CountUp(value: fraction * 100, text: (v) => '${v.round()}%', style: figure(38, color: look.ink)),
                  ]),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 14,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Look.sun, foregroundColor: Look.onSun, minimumSize: const Size(64, 54), textStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w700, fontSize: 17)),
                  onPressed: () => widget.onAdd(goal),
                  child: const Text('Put money in'),
                ),
              ),
            ]),
          ),
        ),
      ),
      if (left > 0) ...[
        const SizedBox(height: 12),
        Block(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: Text('If you save each month', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
              Text(m(rate), style: figure(25, color: look.ink)),
            ]),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(activeTrackColor: color),
              child: Slider(
                value: rate,
                min: low,
                max: high,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                label: m(rate),
                semanticFormatterCallback: (v) => m(v),
                onChanged: (v) => setState(() => _rate[id] = _nice(v).clamp(low, high)),
              ),
            ),
            Text('Ready by ${DateFormat('MMMM yyyy').format(ready)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              gap > 0
                  ? '${count(gap)} sooner than ${m(base)} a month'
                  : gap < 0
                      ? '${count(-gap)} later than ${m(base)} a month'
                      : '${count(need)} of saving to go',
              style: TextStyle(fontSize: 15, color: look.mute),
            ),
            if (math.max(need, usual) <= 48) ...[
              const SizedBox(height: 12),
              ExcludeSemantics(
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (var k = 0; k < math.max(need, usual); k++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: k < need ? color : Look.sun),
                    ),
                ]),
              ),
            ],
          ]),
        ),
      ],
    ]);
  }
}
