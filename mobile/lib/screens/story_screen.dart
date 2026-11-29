import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/month_math.dart';
import '../core/theme.dart';
import '../core/ui_prefs.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';

/// Last month in a few pages, ending with one thing to try this month.
class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key, required this.month});
  final DateTime month;

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  late final Future<MonthStory> _story = _load();
  DateTime get month => widget.month;

  Future<MonthStory> _load() async {
    final tx = context.services.transactions;
    final r = await Future.wait([
      tx.list(start: month, end: DateTime(month.year, month.month + 1, 0), limit: 10000),
      tx.list(start: DateTime(month.year, month.month - 1), end: DateTime(month.year, month.month, 0), type: 'EXPENSE', limit: 10000),
    ]);
    return MonthStory(month: month, transactions: r[0], before: r[1]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Look.light.hero,
        body: FutureBuilder<MonthStory>(
          future: _story,
          builder: (context, s) {
            if (s.hasError) return ErrorView(message: 'Could not read this month. Please go back and try again.', onRetry: () => Navigator.maybePop(context));
            if (!s.hasData) return const Center(child: CircularProgressIndicator(color: Look.sun));
            return StoryPages(story: s.data!);
          },
        ),
      );
}

class StoryPages extends StatefulWidget {
  const StoryPages({super.key, required this.story});
  final MonthStory story;

  @override
  State<StoryPages> createState() => _StoryPagesState();
}

class _StoryPagesState extends State<StoryPages> {
  int _page = 0;
  late final List<({Color bg, Color fg, Widget Function(BuildContext, Color fg) build})> _pages;

  MonthStory get story => widget.story;

  @override
  void initState() {
    super.initState();
    _pages = [
      (bg: Look.light.hero, fg: Colors.white, build: _saved),
      if (story.categories.isNotEmpty) (bg: Look.sun, fg: Look.onSun, build: _categories),
      (bg: Look.light.wealth, fg: Colors.white, build: _days),
      (bg: Look.coral, fg: Look.onCoral, build: _challenge),
    ];
  }

  void _go(int by) {
    HapticFeedback.selectionClick();
    final next = _page + by;
    if (next < 0) return;
    if (next >= _pages.length) {
      Navigator.maybePop(context);
      return;
    }
    setState(() => _page = next);
  }

  String _money(BuildContext context, double v, {bool compact = false}) {
    final state = context.watch<AppState>();
    return compact ? state.money.compact(v, hidden: state.hideAmounts) : state.money.format(v, hidden: state.hideAmounts);
  }

  static const _lead = TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.3);
  static const _body = TextStyle(fontSize: 19, height: 1.4);

  Widget _saved(BuildContext context, Color fg) {
    final income = story.income, saved = story.saved;
    final (String lead, double n, String note) = income <= 0
        ? ('You spent', story.spent, 'No income was noted in ${DateFormat('MMMM').format(story.month)}, so savings can’t be worked out.')
        : saved >= 0
            ? ('You kept', saved, 'That is ${(saved / income * 100).round()}% of what you earned.')
            : ('You spent more than you earned by', -saved, 'Income ${_money(context, income)}, spending ${_money(context, story.spent)}.');
    final diff = story.spent - story.spentBefore;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(lead, style: _lead),
      const SizedBox(height: 6),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: CountUp(value: n, text: (v) => _money(context, v), style: figure(80, color: saved < 0 && income > 0 ? Look.coral : Look.sun)),
      ),
      const SizedBox(height: 20),
      Text(note, style: _body),
      if (story.spentBefore > 0) ...[
        const SizedBox(height: 14),
        Text(
          diff.abs() < story.spentBefore * 0.01 ? 'You spent about the same as the month before.' : 'You spent ${_money(context, diff.abs())} ${diff > 0 ? 'more' : 'less'} than the month before.',
          style: _body,
        ),
      ],
    ]);
  }

  Widget _categories(BuildContext context, Color fg) {
    final top = story.categories.take(5).toList();
    final biggest = top.first.amount;
    const colors = [Color(0xFF0B4F49), Color(0xFF17407F), Color(0xFFB8462E), Color(0xFF7A5A00), Color(0xFF4D6662)];
    final favourite = story.favourite;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text('${top.first.name} took the biggest slice', style: _lead),
      const SizedBox(height: 24),
      SizedBox(
        height: 290,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, c) in top.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  FittedBox(child: Text(_money(context, c.amount, compact: true), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: reduceMotion(context) ? 1 : 0, end: 1),
                    duration: Duration(milliseconds: 500 + i * 120),
                    curve: Curves.easeOutCubic,
                    builder: (_, t, _) => Container(
                      height: math.max(10, c.amount / biggest * 205) * t,
                      decoration: BoxDecoration(color: colors[i], borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 32,
                    child: Text(c.name.split(RegExp(r' & | / ')).first, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.2)),
                  ),
                ]),
              ),
            ),
        ]),
      ),
      if (favourite != null) ...[
        const SizedBox(height: 18),
        Text('${favourite.times} payments to ${favourite.name}, ${_money(context, favourite.amount)} in all.', style: _body),
      ],
    ]);
  }

  Widget _days(BuildContext context, Color fg) {
    final free = story.noSpendDays;
    final weekday = DateTime(story.month.year, story.month.month).weekday;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(
        switch (free.length) { 0 => 'You spent something every day', 1 => '1 day with nothing spent', final n => '$n days with nothing spent' },
        style: figure(44, color: fg),
      ),
      const SizedBox(height: 24),
      GridView.count(
        crossAxisCount: 7,
        mainAxisSpacing: 7,
        crossAxisSpacing: 7,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final d in ['M', 'T', 'W', 'T', 'F', 'S', 'S']) Center(child: Text(d, style: TextStyle(color: fg.withValues(alpha: 0.75), fontWeight: FontWeight.w600))),
          for (var i = 1; i < weekday; i++) const SizedBox(),
          for (var d = 1; d <= story.days.length; d++)
            Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(color: free.contains(d) ? Look.sun : Look.light.wealthSoft, borderRadius: BorderRadius.circular(12)),
              child: Text('$d', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: free.contains(d) ? Look.onSun : Colors.white)),
            ),
        ],
      ),
    ]);
  }

  Widget _challenge(BuildContext context, Color fg) {
    final state = context.watch<AppState>();
    final prefs = context.watch<UiPrefs?>();
    final now = DateTime.now();
    final options = story.challengesFor(now);
    final chosen = prefs?.challenge;
    bool isChosen(Challenge c) => chosen != null && chosen.isFor(now) && chosen.kind == c.kind;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text('Pick one thing for ${DateFormat('MMMM').format(now)}', style: figure(42, color: fg)),
      const SizedBox(height: 22),
      for (final c in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Block(
            color: isChosen(c) ? Look.onCoral : const Color(0xFFFFD9CF),
            radius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
            onTap: () async {
              try {
                await prefs?.setChallenge(isChosen(c) ? null : c);
              } catch (_) {
                if (context.mounted) context.showSnack('Could not save your choice.', error: true);
              }
            },
            child: Row(children: [
              Expanded(
                child: Text(
                  c.kind == 'no_spend' ? '${c.target.round()} days with nothing spent' : c.title(state.money, hidden: state.hideAmounts),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: isChosen(c) ? Colors.white : fg),
                ),
              ),
              if (isChosen(c)) const Icon(Icons.check_circle, color: Look.sun),
            ]),
          ),
        ),
      SizedBox(height: 26, child: Text(options.any(isChosen) ? 'Set. You can follow it on Home.' : '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final p = _pages[_page];
    final last = _page == _pages.length - 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.fg == Colors.white ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -200 && !last) _go(1);
          if (v > 200 && _page > 0) _go(-1);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          color: p.bg,
          child: SafeArea(
            child: DefaultTextStyle.merge(
              style: TextStyle(color: p.fg, fontFamily: bodyFont),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
                  child: Column(children: [
                    Row(children: [
                      for (var i = 0; i < _pages.length; i++)
                        Expanded(
                          child: Container(
                            height: 5,
                            margin: const EdgeInsets.only(right: 5),
                            decoration: BoxDecoration(color: p.fg.withValues(alpha: i <= _page ? 1 : 0.35), borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                    ]),
                    Row(children: [
                      Expanded(child: Text('Your ${DateFormat('MMMM').format(story.month)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                      IconButton(tooltip: 'Close', color: p.fg, onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.close)),
                    ]),
                  ]),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      key: ValueKey(_page),
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight, minWidth: double.infinity), child: p.build(context, p.fg)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  child: Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: p.fg, side: BorderSide(color: p.fg, width: 2), minimumSize: const Size(64, 54)),
                        onPressed: _page == 0 ? () => Navigator.maybePop(context) : () => _go(-1),
                        child: Text(_page == 0 ? 'Close' : 'Back'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: p.fg, foregroundColor: p.bg, minimumSize: const Size(64, 54)),
                        onPressed: () => _go(1),
                        child: Text(last ? 'Done' : 'Next'),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
