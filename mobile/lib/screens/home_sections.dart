/// The parts of Home below the top block.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../services/services.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import 'feed_screen.dart';
import 'insights_screen.dart';
import 'trends_screen.dart' show changeOf;

/// A circle that fills to [value] (0..1), with something inside.
class Ring extends StatelessWidget {
  const Ring({super.key, required this.value, required this.color, required this.track, required this.child, this.size = 76, this.width = 9});
  final double value, size, width;
  final Color color, track;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
            duration: Duration(milliseconds: reduceMotion(context) ? 0 : 800),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => SizedBox.square(
              dimension: size - width,
              child: CircularProgressIndicator(value: v, strokeWidth: width, strokeCap: StrokeCap.round, color: color, backgroundColor: track),
            ),
          ),
          Padding(padding: EdgeInsets.all(width + 4), child: FittedBox(child: child)),
        ]),
      );
}

/// This month: earned, spent and kept.
class CashFlow extends StatelessWidget {
  const CashFlow({super.key, required this.income, required this.expense, required this.target, this.incomeNote, this.expenseNote, this.keptNote, this.lastRate, this.lastLabel});
  final double income, expense, target;
  final String? incomeNote, expenseNote, keptNote, lastLabel;
  final double? lastRate;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    String c(double v) => state.money.compact(v, hidden: state.hideAmounts);
    final kept = income - expense;
    final rate = income > 0 ? kept / income * 100 : 0.0;
    Widget half(String label, double v, String? note, IconData icon, Color bg, Color fg) => Expanded(
          child: Block(
            color: bg,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(label, style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w600))),
                Icon(icon, color: fg, size: 20),
              ]),
              const SizedBox(height: 12),
              FittedBox(fit: BoxFit.scaleDown, child: CountUp(value: v, text: c, style: figure(34, color: fg))),
              const SizedBox(height: 2),
              Text(note ?? ' ', style: TextStyle(color: fg, fontSize: 13)),
            ]),
          ),
        );
    return Column(children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          half('Earned', income, incomeNote, Icons.south_west, AppColors.brand, Colors.white),
          const SizedBox(width: 12),
          half('Spent', expense, expenseNote, Icons.north_east, Look.coral, Look.onCoral),
        ]),
      ),
      const SizedBox(height: 12),
      Block(
        child: Row(children: [
          Ring(
            value: rate / 100,
            color: rate >= target && rate > 0 ? AppColors.income : Look.sun,
            track: look.track,
            child: Text(income > 0 ? percent(rate, digits: 0) : '–', style: figure(22, color: look.ink)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(kept >= 0 ? 'Kept ${c(kept)}' : 'Short by ${c(-kept)}', style: figure(22, color: kept >= 0 ? look.ink : AppColors.expense)),
              const SizedBox(height: 2),
              if (keptNote != null) Text(keptNote!, style: TextStyle(color: look.mute, fontSize: 13)),
              Text(
                [if (lastRate != null) '$lastLabel ${percent(lastRate, digits: 0)}', 'target ${percent(target, digits: 0)}'].join(' · '),
                style: TextStyle(color: look.mute, fontSize: 13),
              ),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

/// The last months as pairs of bars. Tap one to read it.
class MonthBars extends StatefulWidget {
  const MonthBars({super.key, required this.months});

  /// Oldest first, with at least one month of data.
  final List<Json> months;

  @override
  State<MonthBars> createState() => _MonthBarsState();
}

class _MonthBarsState extends State<MonthBars> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final months = widget.months;
    final i = (_picked ?? months.length - 1).clamp(0, months.length - 1);
    final m = months[i];
    String c(dynamic v) => state.money.compact(v, hidden: state.hideAmounts);
    final most = months.fold<double>(1, (a, x) => math.max(a, math.max(toDouble(x['income']), toDouble(x['expense']))));
    final change = i > 0 ? changeOf(toDouble(m['expense']), toDouble(months[i - 1]['expense']), lowerIsGood: true) : null;
    Widget bar(double v, Color color, int k) => SizedBox(
          width: 26,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: v / most),
            duration: Duration(milliseconds: reduceMotion(context) ? 0 : 450 + k * 70),
            curve: Curves.easeOutCubic,
            builder: (_, t, _) => Container(
              height: math.max(6, 120 * t),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)),
            ),
          ),
        );
    Widget fact(String label, dynamic v, Color color) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: look.mute))),
            ]),
            FittedBox(fit: BoxFit.scaleDown, child: Text(c(v), style: figure(21, color: look.ink))),
          ]),
        );
    return Block(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (k, x) in months.indexed)
            Expanded(
              child: Pressable(
                label: '${x['label']}: earned ${c(x['income'])}, spent ${c(x['expense'])}',
                onTap: () => setState(() => _picked = k),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.fromLTRB(2, 8, 2, 6),
                  decoration: BoxDecoration(color: k == i ? look.track : Colors.transparent, borderRadius: BorderRadius.circular(14)),
                  child: Column(children: [
                    SizedBox(
                      height: 120,
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [bar(toDouble(x['income']), AppColors.brand, k), bar(toDouble(x['expense']), Look.coral, k)]),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(child: Text('${x['label']}', style: TextStyle(fontSize: 13, fontWeight: k == i ? FontWeight.w700 : FontWeight.w500))),
                  ]),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          fact('Earned', m['income'], AppColors.brand),
          fact('Spent', m['expense'], Look.coral),
          fact('Saved', m['saved'], toDouble(m['saved']) >= 0 ? AppColors.income : AppColors.expense),
        ]),
        if (change != null) ...[
          const SizedBox(height: 6),
          Text('Spending ${change.text} than ${months[i - 1]['label']}', style: TextStyle(fontSize: 13, color: change.color, fontWeight: FontWeight.w600)),
        ],
      ]),
    );
  }
}

/// The top four categories this month.
class TopSpending extends StatelessWidget {
  const TopSpending({super.key, required this.transactions, required this.total, required this.onTap});
  final List<Json> transactions;
  final double total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final byCat = <String, double>{};
    for (final t in transactions) {
      final name = t['category_name']?.toString() ?? 'Uncategorised';
      byCat[name] = (byCat[name] ?? 0) + toDouble(t['amount']);
    }
    final sorted = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final sum = total > 0 ? total : byCat.values.fold<double>(0, (a, b) => a + b);
    final most = sorted.isEmpty ? 1.0 : math.max(1.0, sorted.first.value);
    return Block(
      onTap: onTap,
      child: Column(children: [
        for (var i = 0; i < sorted.length && i < 4; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 14),
            child: Row(children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: blockColors[i].$1,
                child: Padding(padding: const EdgeInsets.all(5), child: FittedBox(child: Text(percent(sum > 0 ? sorted[i].value / sum * 100 : 0, digits: 0), style: figure(15, color: blockColors[i].$2)))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(sorted[i].key, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15))),
                    const SizedBox(width: 8),
                    Text(state.money.format(sorted[i].value, hidden: state.hideAmounts), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ]),
                  const SizedBox(height: 7),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: sorted[i].value / most),
                    duration: Duration(milliseconds: reduceMotion(context) ? 0 : 500 + i * 120),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => Stack(children: [
                      Container(height: 14, decoration: BoxDecoration(color: look.track, borderRadius: BorderRadius.circular(7))),
                      FractionallySizedBox(widthFactor: math.max(0.04, v), child: Container(height: 14, decoration: BoxDecoration(color: blockColors[i].$1, borderRadius: BorderRadius.circular(7)))),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}

/// A coloured square with one fact, for the snapshot grid.
class FactTile extends StatelessWidget {
  const FactTile({super.key, required this.icon, required this.label, required this.value, required this.note, required this.bg, required this.fg, this.progress, this.onTap});
  final IconData icon;
  final String label, value, note;
  final Color bg, fg;
  final double? progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Block(
        color: bg,
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w600))),
            Icon(icon, color: fg, size: 21),
          ]),
          const SizedBox(height: 14),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: figure(30, color: fg))),
          const SizedBox(height: 2),
          Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 13)),
          if (progress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(minHeight: 8, value: progress!.clamp(0, 1).toDouble(), color: fg, backgroundColor: fg.withValues(alpha: 0.22)),
            ),
          ],
        ]),
      );
}

/// Two tiles side by side.
class TileRow extends StatelessWidget {
  const TileRow(this.left, this.right, {super.key});
  final Widget left, right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: left), const SizedBox(width: 12), Expanded(child: right)]),
      );
}

/// Insights as big cards to swipe through, and the full-screen feed.
class ForYou extends StatefulWidget {
  const ForYou({super.key, required this.insights, required this.onChanged});
  final List<Json> insights;
  final VoidCallback onChanged;

  @override
  State<ForYou> createState() => _ForYouState();
}

class _ForYouState extends State<ForYou> {
  final _pages = PageController(viewportFraction: 0.9);
  int _at = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.insights.take(8).toList();
    if (list.isEmpty) return const SizedBox.shrink();
    final look = Look.of(context);
    final at = _at.clamp(0, list.length - 1);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(
        'For you',
        hint: 'Things worth a look, worked out from your payments',
        trailing: TextButton(
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => FeedScreen(insights: widget.insights)));
            widget.onChanged();
          },
          child: const Text('Swipe through'),
        ),
      ),
      SizedBox(
        height: 150 + MediaQuery.textScalerOf(context).scale(24),
        child: PageView.builder(
          controller: _pages,
          padEnds: false,
          itemCount: list.length,
          onPageChanged: (i) {
            HapticFeedback.selectionClick();
            setState(() => _at = i);
          },
          itemBuilder: (context, i) {
            final (bg, fg) = insightColours(list[i]);
            return Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Block(
                color: bg,
                onTap: () async {
                  await openInsightTarget(context, list[i]['target'] as String?);
                  widget.onChanged();
                },
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(insightLook(context, list[i]).icon, color: fg, size: 26),
                  const Spacer(),
                  Text(maskAmounts(context, list[i]['title'] as String), maxLines: 2, overflow: TextOverflow.ellipsis, style: figure(21, color: fg)),
                  const SizedBox(height: 4),
                  Text(maskAmounts(context, list[i]['body'] as String), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 14, height: 1.3)),
                ]),
              ),
            );
          },
        ),
      ),
      if (list.length > 1) ...[
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < list.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: i == at ? 20 : 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(color: i == at ? look.navOn : look.track, borderRadius: BorderRadius.circular(4)),
            ),
        ]),
      ],
    ]);
  }
}
