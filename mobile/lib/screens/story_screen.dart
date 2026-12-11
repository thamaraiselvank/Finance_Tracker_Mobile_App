import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/month_math.dart';
import '../core/theme.dart';
import '../core/ui_prefs.dart';
import '../core/wrapped.dart';
import '../services/services.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import 'impulse_jail_screen.dart' show jailColor;

/// One full-screen page of a story.
class StoryPage {
  const StoryPage(this.bg, this.fg, this.build, {this.wait = false});
  final Color bg, fg;
  final WidgetBuilder build;

  /// Stays until the user moves on (it asks something).
  final bool wait;
}

/// A circle on Home that opens into a few pages.
class Story {
  const Story({required this.id, required this.label, required this.title, required this.icon, required this.color, required this.load});

  /// Changes when there is something new to see (a new day, week, month).
  final String id;
  final String label, title;
  final IconData icon;
  final Color color;
  final Future<List<StoryPage>> Function(Services) load;
}

String _ymd(DateTime d) => apiDate(d);

/// The stories there is something to tell for.
List<Story> buildStories({
  required DateTime now,
  required MonthPace pace,
  required List<Entry> monthExpenses,
  required List<Entry> dueSoon,
  required bool hasLastMonth,
  required bool hasAny,
  required bool pro,
  required bool hasGoals,
  required bool hasWealth,
  double? hourly,
  double hoursPerWeek = 48,
  Json? impulse,
}) {
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  final lastMonth = DateTime(now.year, now.month - 1);
  return [
    if (hasAny)
      Story(
        id: 'today-${_ymd(now)}',
        label: 'Today',
        title: 'Today',
        icon: Icons.wb_sunny_outlined,
        color: const Color(0xFFE8A317),
        load: (s) => _today(s, now, pace, dueSoon),
      ),
    if (hasAny)
      Story(
        id: 'week-${_ymd(monday)}',
        label: 'Last week',
        title: 'Last week',
        icon: Icons.calendar_view_week_outlined,
        color: Look.light.hero,
        load: (s) => _week(s, monday),
      ),
    if (hasLastMonth)
      Story(
        id: 'month-${lastMonth.year}-${lastMonth.month}',
        label: DateFormat('MMMM').format(lastMonth),
        title: 'Your ${DateFormat('MMMM').format(lastMonth)}, wrapped',
        icon: Icons.auto_stories_outlined,
        color: Look.blue,
        load: (s) => _month(s, lastMonth, now, hourly: hourly, hoursPerWeek: hoursPerWeek),
      ),
    if (impulse != null && (toInt(impulse['jailed']) > 0 || toDouble(impulse['kept']) > 0))
      Story(
        // New again when something is added, freed or decided.
        id: 'jail-${toInt(impulse['jailed'])}-${toInt(impulse['free'])}-${toInt(impulse['let_go'])}-${toInt(impulse['bought'])}',
        label: 'Jail',
        title: 'Impulse Jail',
        icon: Icons.lock_clock_outlined,
        color: jailColor,
        load: (s) => _jail(s, impulse, now),
      ),
    if (hasWealth && pro)
      Story(
        id: 'wealth-${_ymd(monday)}',
        label: 'Wealth',
        title: 'Your wealth',
        icon: Icons.trending_up,
        color: const Color(0xFF6A4BB0),
        load: _wealth,
      ),
    if (hasGoals && pro)
      Story(
        id: 'goals-${_ymd(monday)}',
        label: 'Goals',
        title: 'Your goals',
        icon: Icons.flag_outlined,
        color: const Color(0xFFB8462E),
        load: _goals,
      ),
    if (hasAny && pro && now.month > 1)
      Story(
        id: 'year-${now.year}-${now.month}',
        label: '${now.year}',
        title: '${now.year} so far',
        icon: Icons.star_outline_rounded,
        color: const Color(0xFF0E7490),
        load: (s) => _year(s, now),
      ),
  ];
}

// ---------------------------------------------------------------------------
// Pages
// ---------------------------------------------------------------------------

const _lead = TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.3);
const _body = TextStyle(fontSize: 19, height: 1.4);
const _purple = Color(0xFF43307A);
const _rust = Color(0xFF7A2C1B);

String _m(BuildContext c, double v, {bool compact = false}) {
  final s = c.watch<AppState>();
  return compact ? s.money.compact(v, hidden: s.hideAmounts) : s.money.format(v, hidden: s.hideAmounts);
}

Widget _col(List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: children);

/// A line, a big number, and a note or two.
StoryPage _numberPage(Color bg, {required String lead, required double value, List<String Function(BuildContext)> notes = const [], Color? number, String Function(BuildContext, double)? text}) {
  number ??= Look.sun;
  final fg = bg == Look.sun ? Look.onSun : (bg == Look.coral ? Look.onCoral : Colors.white);
  return StoryPage(
    bg,
    fg,
    (c) => _col([
      Text(lead, style: _lead),
      const SizedBox(height: 6),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: CountUp(value: value, text: (v) => text == null ? _m(c, v) : text(c, v), style: figure(78, color: fg == Colors.white ? number : fg)),
      ),
      for (final n in notes) ...[const SizedBox(height: 16), Text(n(c), style: _body)],
    ]),
  );
}

/// Tall bars with a label under each.
StoryPage _barsPage(Color bg, Color fg, String lead, List<({String name, double value})> bars, List<Color> colors, {String Function(BuildContext)? note}) => StoryPage(bg, fg, (c) {
      final biggest = math.max(1.0, bars.fold<double>(0, (m, b) => math.max(m, b.value)));
      return _col([
        Text(lead, style: _lead),
        const SizedBox(height: 24),
        SizedBox(
          height: 290,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, b) in bars.indexed)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: bars.length > 6 ? 3 : 5),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    FittedBox(child: Text(_m(c, b.value, compact: true), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                    const SizedBox(height: 8),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: reduceMotion(c) ? 1 : 0, end: 1),
                      duration: Duration(milliseconds: 500 + i * 100),
                      curve: Curves.easeOutCubic,
                      builder: (_, t, _) => Container(
                        height: math.max(8, b.value / biggest * 205) * t,
                        decoration: BoxDecoration(color: colors[i % colors.length], borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(height: 32, child: Text(b.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.2))),
                  ]),
                ),
              ),
          ]),
        ),
        if (note != null) ...[const SizedBox(height: 18), Text(note(c), style: _body)],
      ]);
    });

/// Rows of "name ... amount" on soft blocks.
StoryPage _listPage(Color bg, Color fg, String lead, List<({String name, String note, double value})> rows, {Color? soft}) => StoryPage(
      bg,
      fg,
      (c) => _col([
        Text(lead, style: figure(40, color: fg)),
        const SizedBox(height: 22),
        for (final r in rows)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            decoration: BoxDecoration(color: soft ?? fg.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  Text(r.note, style: const TextStyle(fontSize: 14)),
                ]),
              ),
              const SizedBox(width: 10),
              Text(_m(c, r.value), style: figure(22, color: fg)),
            ]),
          ),
      ]),
    );

const _barColors = [Color(0xFF0B4F49), Color(0xFF17407F), Color(0xFFB8462E), Color(0xFF7A5A00), Color(0xFF4D6662)];
List<Color> get _lightBars => [Look.sun, Look.coral, Color(0xFF8FE0C4), Color(0xFF9FC3F5), Color(0xFFFFE8B0), Color(0xFFCDB9F2), Color(0xFFBFDDD1)];

Future<List<StoryPage>> _today(Services s, DateTime now, MonthPace pace, List<Entry> dueSoon) async {
  final y = DateTime(now.year, now.month, now.day - 1);
  final list = await s.transactions.list(start: y, end: y, type: 'EXPENSE', limit: 500);
  final spent = list.fold<double>(0, (a, t) => a + toDouble(t['amount']));
  list.sort((a, b) => toDouble(b['amount']).compareTo(toDouble(a['amount'])));
  final today = DateTime(now.year, now.month, now.day);
  return [
    if (spent > 0)
      _numberPage(Look.light.hero, lead: 'Yesterday you spent', value: spent, notes: [
        (c) => list.length == 1 ? 'All of it on ${list.first['description']}.' : 'Biggest: ${list.first['description']}, ${_m(c, toDouble(list.first['amount']))}.',
      ])
    else
      StoryPage(Look.light.hero, Colors.white, (c) => _col([
            Icon(Icons.spa_outlined, size: 72, color: Look.sun),
            const SizedBox(height: 18),
            Text('Nothing spent yesterday', style: figure(46, color: Colors.white)),
            const SizedBox(height: 14),
            Text('That is ${pace.noSpendDays} no-spend day${pace.noSpendDays == 1 ? '' : 's'} this month.', style: _body),
          ])),
    if (pace.safeToday != null)
      if (pace.left! >= 0 && pace.safeToday! >= 0)
        _numberPage(Look.sun, lead: 'Safe to spend today', value: pace.safeToday!, notes: [(c) => '${_m(c, pace.left!)} left for ${pace.daysLeft} day${pace.daysLeft == 1 ? '' : 's'}, with bills kept aside.'])
      else
        _numberPage(Look.coral, lead: pace.left! < 0 ? 'Over this month’s limit by' : 'Over today’s share by', value: (pace.left! < 0 ? pace.left! : pace.safeToday!).abs(), notes: [(_) => 'A quiet day or two brings it back.']),
    if (dueSoon.isNotEmpty)
      _listPage(Look.light.wealth, Colors.white, 'Coming up', [
        for (final o in dueSoon.take(5))
          (
            name: o['description'].toString(),
            note: switch (toDate(o['occurrence_date'])?.difference(today).inDays ?? 0) { < 0 => 'Overdue', 0 => 'Today', 1 => 'Tomorrow', final n => 'In $n days' },
            value: toDouble(o['amount']),
          ),
      ], soft: Look.light.wealthSoft),
  ];
}

Future<List<StoryPage>> _jail(Services s, Json summary, DateTime now) async {
  final items = await s.impulse?.list() ?? const <Json>[];
  final waiting = items.where((i) => i['status'] == 'JAILED').toList();
  final kept = toDouble(summary['kept']);
  final best = summary['best'] as Map?;
  String left(Json i) {
    if (i['free'] == true) return 'Ready: still want it?';
    final release = i['release_at'] as DateTime;
    final hours = release.difference(now).inHours;
    return hours >= 48 ? 'Free in ${(hours / 24).round()} days' : (hours >= 1 ? 'Free in $hours hours' : 'Free soon');
  }

  return [
    if (kept > 0)
      _numberPage(jailColor, lead: 'Letting go has kept', value: kept, notes: [
        (_) => '${toInt(summary['let_go'])} thing${toInt(summary['let_go']) == 1 ? '' : 's'} you did not buy after waiting.',
        if (best != null) (c) => 'Biggest: ${best['name']}, ${_m(c, toDouble(best['amount']))}.',
      ]),
    if (waiting.isNotEmpty)
      _listPage(jailColor, Colors.white, 'Still in jail', [
        for (final i in waiting.take(5)) (name: i['name'].toString(), note: left(i), value: toDouble(i['amount'])),
      ]),
    if (waiting.any((i) => i['free'] == true))
      StoryPage(Look.sun, Look.onSun, (c) => _col([
            Icon(Icons.lock_open_rounded, size: 64, color: Look.onSun),
            const SizedBox(height: 16),
            Text('Time to decide', style: figure(46, color: Look.onSun)),
            const SizedBox(height: 12),
            const Text('Open Impulse Jail and choose: buy it, or let it go and keep the money.', style: _body),
          ])),
  ];
}

Future<List<StoryPage>> _week(Services s, DateTime monday) async {
  final start = DateTime(monday.year, monday.month, monday.day - 7);
  final end = DateTime(monday.year, monday.month, monday.day - 1);
  final r = await Future.wait([
    s.transactions.list(start: start, end: end, type: 'EXPENSE', limit: 5000),
    s.transactions.list(start: DateTime(start.year, start.month, start.day - 7), end: DateTime(start.year, start.month, start.day - 1), type: 'EXPENSE', limit: 5000),
  ]);
  final w = WeekStory(start: start, expenses: r[0], before: r[1]);
  final when = '${shortDate(start)} to ${shortDate(end)}';
  if (w.spent <= 0) {
    return [
      StoryPage(Look.light.hero, Colors.white, (c) => _col([Text('A quiet week', style: figure(50, color: Colors.white)), const SizedBox(height: 14), Text('No spending noted from $when.', style: _body)])),
    ];
  }
  final diff = w.spent - w.spentBefore;
  return [
    _numberPage(Look.light.hero, lead: 'Last week you spent', value: w.spent, notes: [
      (_) => when,
      if (w.spentBefore > 0) (c) => diff.abs() < w.spentBefore * 0.02 ? 'About the same as the week before.' : '${_m(c, diff.abs())} ${diff > 0 ? 'more' : 'less'} than the week before.',
    ]),
    _barsPage(Look.sun, Look.onSun, '${DateFormat('EEEE').format(start.add(Duration(days: w.biggestDay)))} was the big one',
        [for (final (i, v) in w.days.indexed) (name: DateFormat('E').format(start.add(Duration(days: i))), value: v)], _barColors.take(1).toList(),
        note: (_) => switch (w.quietDays) { 0 => 'You spent something every day.', 1 => 'One day with nothing spent.', final n => '$n days with nothing spent.' }),
    if (w.top.isNotEmpty) _listPage(Look.coral, Look.onCoral, 'Biggest payments', [for (final t in w.top) (name: t.name, note: DateFormat('EEEE').format(t.date), value: t.amount)], soft: const Color(0xFFFFD9CF)),
  ];
}

Future<List<StoryPage>> _month(Services s, DateTime month, DateTime now, {double? hourly, double hoursPerWeek = 48}) async {
  final r = await Future.wait([
    s.transactions.list(start: month, end: DateTime(month.year, month.month + 1, 0), limit: 10000),
    s.transactions.list(start: DateTime(month.year, month.month - 1), end: DateTime(month.year, month.month, 0), type: 'EXPENSE', limit: 10000),
  ]);
  return monthPages(MonthStory(month: month, transactions: r[0], before: r[1]), now, hourly: hourly, hoursPerWeek: hoursPerWeek);
}

/// The pages of a month's story ("wrapped"). [hourly] is pay for an hour of
/// work, when known; it adds the "hours of work" page.
List<StoryPage> monthPages(MonthStory story, DateTime now, {double? hourly, double hoursPerWeek = 48}) {
  final income = story.income, saved = story.saved, diff = story.spent - story.spentBefore;
  final favourite = story.favourite;
  return [
    _numberPage(
      Look.light.hero,
      lead: income <= 0 ? 'You spent' : (saved >= 0 ? 'You kept' : 'You spent more than you earned by'),
      value: income <= 0 ? story.spent : saved.abs(),
      number: income > 0 && saved < 0 ? Look.coral : Look.sun,
      notes: [
        (c) => income <= 0
            ? 'No income was noted in ${DateFormat('MMMM').format(story.month)}, so savings can’t be worked out.'
            : saved >= 0
                ? 'That is ${(saved / income * 100).round()}% of what you earned.'
                : 'Income ${_m(c, income)}, spending ${_m(c, story.spent)}.',
        if (story.spentBefore > 0)
          (c) => diff.abs() < story.spentBefore * 0.01 ? 'You spent about the same as the month before.' : 'You spent ${_m(c, diff.abs())} ${diff > 0 ? 'more' : 'less'} than the month before.',
      ],
    ),
    if (story.categories.isNotEmpty)
      _barsPage(
        Look.sun,
        Look.onSun,
        '${story.categories.first.name} took the biggest slice',
        [for (final c in story.categories.take(5)) (name: c.name.split(RegExp(r' & | / ')).first, value: c.amount)],
        _barColors,
        note: favourite == null ? null : (c) => '${favourite.times} payments to ${favourite.name}, ${_m(c, favourite.amount)} in all.',
      ),
    StoryPage(Look.light.wealth, Colors.white, (c) {
      final free = story.noSpendDays;
      final weekday = DateTime(story.month.year, story.month.month).weekday;
      return _col([
        Text(
          switch (free.length) { 0 => 'You spent something every day', 1 => '1 day with nothing spent', final n => '$n days with nothing spent' },
          style: figure(44, color: Colors.white),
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
            for (final d in ['M', 'T', 'W', 'T', 'F', 'S', 'S']) Center(child: Text(d, style: const TextStyle(color: Color(0xFFC9DAF5), fontWeight: FontWeight.w600))),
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
    }),
    if (hourly != null && story.spent > 0) _hoursPage(story, hourly, hoursPerWeek),
    if (story.spent > 0) _roastPage(story),
    if (story.spent > 0) _personalityPage(personalityOf(story)),
    if (story.spent > 0) StoryPage(Look.light.hero, Colors.white, (c) => _SharePage(story: story), wait: true),
    StoryPage(Look.coral, Look.onCoral, (c) => _ChallengePage(story: story, now: now), wait: true),
  ];
}

/// What the month cost in hours of work.
StoryPage _hoursPage(MonthStory story, double hourly, double hoursPerWeek) {
  final hours = story.spent / hourly;
  final big = story.biggest;
  return StoryPage(_purple, Colors.white, (c) => _col([
        const Text('Your month in hours of work', style: _lead),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: CountUp(value: hours, text: (v) => '${v.round()} hrs', style: figure(78, color: Look.sun)),
        ),
        const SizedBox(height: 16),
        Text('That is what your spending cost, at about ${_m(c, hourly)} for each hour you work.', style: _body),
        if (big != null) ...[
          const SizedBox(height: 16),
          Text('${big.name} alone took ${workTime(big.amount, hourly, hoursPerWeek: hoursPerWeek)} of work.', style: _body),
        ],
        const SizedBox(height: 16),
        Text('Change your work hours in Profile.', style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.75))),
      ]));
}

/// A few playful lines about the month.
StoryPage _roastPage(MonthStory story) => StoryPage(_rust, Colors.white, (c) {
      final lines = roastLines(story, (v) => _m(c, v));
      return _col([
        Row(children: [
          Icon(Icons.local_fire_department, color: Look.sun, size: 34),
          SizedBox(width: 8),
          Text('Roast time', style: _lead),
        ]),
        const SizedBox(height: 20),
        for (final (i, line) in lines.indexed)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduceMotion(c) ? 1 : 0, end: 1),
            duration: Duration(milliseconds: 400 + i * 700),
            curve: Curves.easeOut,
            builder: (_, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child)),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(22)),
              child: Text(line, style: const TextStyle(fontSize: 18, height: 1.35, fontWeight: FontWeight.w600)),
            ),
          ),
        const SizedBox(height: 6),
        Text('All in good fun. Only you can see this.', style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.75))),
      ]);
    });

/// The month's money personality.
StoryPage _personalityPage(MoneyPersonality p) => StoryPage(p.color, Colors.white, (c) => _col([
      const Text('Your money personality this month', style: _lead),
      const SizedBox(height: 26),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: reduceMotion(c) ? 1 : 0.4, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.elasticOut,
        builder: (_, t, child) => Transform.scale(scale: t, alignment: Alignment.centerLeft, child: child),
        child: CircleAvatar(radius: 44, backgroundColor: Look.sun, child: Icon(p.icon, size: 46, color: Look.onSun)),
      ),
      const SizedBox(height: 20),
      Text(p.name, style: figure(46, color: Colors.white)),
      const SizedBox(height: 10),
      Text(p.tagline, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, height: 1.3)),
      const SizedBox(height: 16),
      Text(p.reason, style: _body),
    ]));

/// The card people can share: a personality and a few numbers, but no
/// amounts, so nothing private ends up on someone else's phone.
class WrappedCard extends StatelessWidget {
  const WrappedCard({super.key, required this.story});
  final MonthStory story;

  @override
  Widget build(BuildContext context) {
    final p = personalityOf(story);
    final top = story.categories.firstOrNull;
    final quiet = story.noSpendDays.length;
    final stats = <(String, String)>[
      if (story.income > 0 && story.saved >= 0) ('${(story.saved / story.income * 100).round()}%', 'of income kept'),
      if (top != null && story.spent > 0) ('${(top.amount / story.spent * 100).round()}%', 'went on ${top.name}'),
      ('$quiet', quiet == 1 ? 'day with nothing spent' : 'days with nothing spent'),
      if (story.income <= 0) ('${story.payments}', story.payments == 1 ? 'payment' : 'payments'),
    ].take(3).toList();
    // A picture to share: the same size for everyone, whatever the phone's text size.
    return MediaQuery.withNoTextScaling(
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(28)),
          child: DefaultTextStyle(
            style: const TextStyle(color: Colors.white, fontFamily: bodyFont),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('MY ${DateFormat('MMMM').format(story.month).toUpperCase()}, WRAPPED', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1.4)),
              const Spacer(),
              Row(children: [
                CircleAvatar(radius: 26, backgroundColor: Look.sun, child: Icon(p.icon, size: 28, color: Look.onSun)),
                const SizedBox(width: 14),
                Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(p.name, style: figure(30, color: Colors.white)))),
              ]),
              const SizedBox(height: 8),
              Text(p.tagline, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const Spacer(),
              for (final (value, label) in stats)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    SizedBox(width: 78, child: Text(value, style: figure(26, color: Look.sun))),
                    Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15))),
                  ]),
                ),
              const Spacer(),
              Text('Finverse · my money data stays on my phone', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.8))),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SharePage extends StatefulWidget {
  const _SharePage({required this.story});
  final MonthStory story;

  @override
  State<_SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<_SharePage> {
  final _card = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final box = _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('${(await getTemporaryDirectory()).path}${Platform.pathSeparator}finverse-wrapped.png');
      await file.writeAsBytes(data!.buffer.asUint8List());
      final name = personalityOf(widget.story).name;
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'image/png')], text: 'My money personality this month: $name. Made with Finverse.'));
    } catch (_) {
      if (mounted) context.showSnack('Could not make the picture. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _col([
        const Text('Show it off', style: _lead),
        const SizedBox(height: 4),
        const Text('No amounts on the card, just your vibe.', style: TextStyle(fontSize: 15)),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: RepaintBoundary(key: _card, child: WrappedCard(story: widget.story)),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Look.sun, foregroundColor: Look.onSun, padding: const EdgeInsets.symmetric(vertical: 16)),
            onPressed: _busy ? null : _share,
            icon: _busy ? SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Look.onSun)) : const Icon(Icons.ios_share),
            label: const Text('Share my Wrapped', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ),
      ]);
}

class _ChallengePage extends StatelessWidget {
  const _ChallengePage({required this.story, required this.now});
  final MonthStory story;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final prefs = context.watch<UiPrefs?>();
    final options = story.challengesFor(now);
    final chosen = prefs?.challenge;
    bool isChosen(Challenge c) => chosen != null && chosen.isFor(now) && chosen.kind == c.kind;
    return _col([
      Text('Pick one thing for ${DateFormat('MMMM').format(now)}', style: figure(42, color: Look.onCoral)),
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
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: isChosen(c) ? Colors.white : Look.onCoral),
                ),
              ),
              if (isChosen(c)) Icon(Icons.check_circle, color: Look.sun),
            ]),
          ),
        ),
      SizedBox(height: 30, child: Text(options.any(isChosen) ? 'Set. You can follow it on Home.' : '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
    ]);
  }
}

Future<List<StoryPage>> _wealth(Services s) async {
  final summary = await s.assets.summary();
  final o = await s.insights?.wealthOverview();
  final worth = toDouble(summary['net_worth']);
  final change = (o?['changes'] as Map?)?['month'] as Map?;
  final diff = change == null ? null : toDouble(change['to']) - toDouble(change['from']);
  final gainers = ((o?['gainers'] as List?) ?? const []).cast<Entry>(), losers = ((o?['losers'] as List?) ?? const []).cast<Entry>();
  final classes = ((summary['asset_classes'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList()
    ..sort((a, b) => toDouble(b['total_current_value']).compareTo(toDouble(a['total_current_value'])));
  return [
    _numberPage(_purple, lead: 'You are worth', value: worth, notes: [
      if (change != null && diff != null && diff.abs() >= 1) (c) => '${diff > 0 ? 'Up' : 'Down'} ${_m(c, diff.abs())} since ${shortDate(toDate(change['date']))}.',
    ]),
    if (gainers.isNotEmpty || losers.isNotEmpty)
      _listPage(Look.light.hero, Colors.white, gainers.isNotEmpty ? 'Doing best' : 'Down so far', [
        for (final h in (gainers.isNotEmpty ? gainers : losers).take(4)) (name: h['name'].toString(), note: '${toDouble(h['pnl_pct']) >= 0 ? 'Up' : 'Down'} ${toDouble(h['pnl_pct']).abs().toStringAsFixed(1)}%', value: toDouble(h['pnl']).abs()),
      ], soft: Look.light.heroSoft),
    if (classes.length > 1)
      _barsPage(_purple, Colors.white, 'What you own', [for (final c in classes.take(5)) (name: humanize(c['asset_class'] as String?).split(' ').last, value: toDouble(c['total_current_value']))], _lightBars),
  ];
}

Future<List<StoryPage>> _goals(Services s) async {
  final goals = (await s.goals.list()).where((g) => (g['status'] ?? 'ACTIVE') != 'COMPLETED').take(5).toList();
  const colors = [Color(0xFF0B4F49), Color(0xFF17407F), _rust, _purple, Color(0xFF0E5566)];
  return [
    for (final (i, g) in goals.indexed)
      _numberPage(
        colors[i % colors.length],
        lead: g['goal_name'].toString(),
        value: toDouble(g['target_amount']) <= 0 ? 0 : (toDouble(g['current_amount']) / toDouble(g['target_amount']) * 100).clamp(0, 100),
        text: (_, v) => '${v.round()}%',
        notes: [
          (c) => '${_m(c, toDouble(g['current_amount']))} of ${_m(c, toDouble(g['target_amount']))}.',
          if (toDouble((g['saving_history'] as Map?)?['left_this_month']) > 0) (c) => '${_m(c, toDouble((g['saving_history'] as Map)['left_this_month']))} more this month keeps it on track.',
        ],
      ),
  ];
}

Future<List<StoryPage>> _year(Services s, DateTime now) async {
  final list = await s.transactions.list(start: DateTime(now.year), end: now, limit: 50000);
  final y = YearStory(year: now.year, months: now.month, transactions: list);
  // From the first month with spending, and only as many as fit.
  final all = [for (final (i, v) in y.spentByMonth.indexed) (name: DateFormat('MMM').format(DateTime(now.year, i + 1)), value: v)].skipWhile((m) => m.value == 0).toList();
  final recent = all.length > 6 ? all.sublist(all.length - 6) : all;
  return [
    _numberPage(const Color(0xFF0E5566), lead: '${now.year} so far: you spent', value: y.spent, notes: [
      if (y.income > 0) (c) => 'You earned ${_m(c, y.income)} and kept ${_m(c, math.max(0, y.income - y.spent))}.',
    ]),
    _barsPage(Look.sun, Look.onSun, 'Month by month', recent, _barColors.take(1).toList(),
        note: y.best == null ? null : (c) => 'Best month: ${DateFormat('MMMM').format(DateTime(now.year, y.best!.month))}, ${_m(c, y.best!.saved)} kept.'),
    if (y.categories.isNotEmpty)
      _listPage(_rust, Colors.white, 'Where it went', [
        for (final c in y.categories.take(5)) (name: c.name, note: '${(c.amount / y.spent * 100).round()}% of your spending', value: c.amount),
      ]),
  ];
}

// ---------------------------------------------------------------------------
// The circles on Home
// ---------------------------------------------------------------------------

/// A row of circles. A yellow ring means there is something new.
class StoryRow extends StatelessWidget {
  const StoryRow({super.key, required this.stories, this.onReturn});
  final List<Story> stories;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final seen = context.watch<UiPrefs?>()?.seen ?? const <String>{};
    // New ones first, each group in its own order.
    final order = [...stories.where((s) => !seen.contains(s.id)), ...stories.where((s) => seen.contains(s.id))];
    return SizedBox(
      height: 70 + MediaQuery.textScalerOf(context).scale(24),
      child: ListView(scrollDirection: Axis.horizontal, children: [
        for (final (i, s) in order.indexed)
          Pressable(
            label: '${s.title} story${seen.contains(s.id) ? '' : ', new'}',
            onTap: () => Navigator.push(context, PageRouteBuilder<void>(pageBuilder: (_, _, _) => StoryViewer(stories: order, index: i), transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child)))
                .then((_) => onReturn?.call()),
            child: SizedBox(
              width: 78,
              child: Column(children: [
                StoryRing(
                  fresh: !seen.contains(s.id),
                  gap: look.hero,
                  seenColor: look.heroSoft,
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color.lerp(s.color, Colors.white, 0.25)!, s.color, Color.lerp(s.color, Colors.black, 0.25)!],
                      ),
                    ),
                    child: Icon(s.icon, color: Colors.white, size: 25),
                  ),
                ),
                const SizedBox(height: 4),
                Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// The ring around a story circle: a bright sweep of colours while there
/// is something new (it turns once when it appears), a thin quiet ring once
/// seen.
class StoryRing extends StatefulWidget {
  const StoryRing({super.key, required this.fresh, required this.gap, required this.seenColor, required this.child});
  final bool fresh;
  final Color gap, seenColor;
  final Widget child;

  static const colors = [Color(0xFFFFD166), Color(0xFFFF8A3D), Color(0xFFFF4F7B), Color(0xFFB45CFF), Color(0xFF5AC8FA), Color(0xFFFFD166)];

  @override
  State<StoryRing> createState() => _StoryRingState();
}

class _StoryRingState extends State<StoryRing> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  bool _turned = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StoryRing old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (_turned || !widget.fresh || reduceMotion(context)) return;
    _turned = true;
    _turn.forward(from: 0);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inner = Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(shape: BoxShape.circle, color: widget.gap),
      child: widget.child,
    );
    if (!widget.fresh) {
      return Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(shape: BoxShape.circle, color: widget.seenColor),
        child: Padding(padding: const EdgeInsets.all(1), child: inner),
      );
    }
    return AnimatedBuilder(
      animation: _turn,
      child: inner,
      builder: (_, child) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(colors: StoryRing.colors, transform: GradientRotation(Curves.easeOutCubic.transform(_turn.value) * 2 * math.pi)),
        ),
        child: child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The viewer
// ---------------------------------------------------------------------------

/// Full-screen stories: tap right for the next page, left to go back, hold
/// to pause, swipe sideways for another story, swipe down to close.
class StoryViewer extends StatefulWidget {
  const StoryViewer({super.key, required this.stories, this.index = 0});
  final List<Story> stories;
  final int index;

  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<StoryViewer> with SingleTickerProviderStateMixin {
  static const _pageTime = Duration(seconds: 7);
  late final AnimationController _time = AnimationController(vsync: this, duration: _pageTime)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _next();
    });
  late int _story = widget.index;
  int _page = 0;

  /// 1 when the last move went to the next story, -1 when it went back.
  int _dir = 1;

  /// Held down: paused, and the bars and buttons step aside.
  bool _holding = false;

  /// "Tap left / tap right" is only explained the first few times.
  late final UiPrefs? _prefs = context.read<UiPrefs?>();
  late final bool _showTapHint = !(_prefs?.done.contains('story-tap-hint') ?? false);
  List<StoryPage>? _pages;
  bool _failed = false;

  Story get story => widget.stories[_story];

  @override
  void initState() {
    super.initState();
    // Read before it is marked, so this first visit still shows the hint.
    if (_showTapHint) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _prefs?.markDone('story-tap-hint'));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _open(_story));
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }


  Future<void> _open(int index, {bool atEnd = false}) async {
    _dir = index >= _story ? 1 : -1;
    final services = context.read<Services>();
    final prefs = context.read<UiPrefs?>();
    _time.stop();
    setState(() {
      _story = index;
      _pages = null;
      _failed = false;
    });
    final opened = story;
    try {
      final pages = await opened.load(services);
      if (!mounted || story.id != opened.id) return;
      prefs?.markSeen(opened.id);
      setState(() {
        _pages = pages.isEmpty
            ? [StoryPage(Look.light.hero, Colors.white, (_) => _col([Text('Nothing to show yet', style: figure(44, color: Colors.white)), const SizedBox(height: 14), const Text('Add a few payments and come back.', style: _body)]))]
            : pages;
        _page = atEnd ? _pages!.length - 1 : 0;
      });
      _run();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Moves on by itself, unless the phone asks for less motion, a screen
  /// reader is on, or the page is asking something.
  void _run() {
    _time.reset();
    if (reduceMotion(context) || MediaQuery.accessibleNavigationOf(context) || _pages![_page].wait) return;
    _time.forward();
  }

  void _next() {
    if (!mounted || _pages == null) return;
    if (_page + 1 < _pages!.length) {
      setState(() => _page++);
      _run();
    } else {
      _shift(1);
    }
  }

  void _back() {
    if (_pages == null) return;
    if (_page > 0) {
      setState(() => _page--);
      _run();
    } else if (_story > 0) {
      _open(_story - 1, atEnd: true);
    } else {
      _run();
    }
  }

  void _shift(int by) {
    final to = _story + by;
    if (to < 0) return _run();
    if (to >= widget.stories.length) {
      Navigator.maybePop(context);
      return;
    }
    _open(to);
  }

  /// The next story slides in from the side while this one falls back.
  Widget _slide(Widget child, Animation<double> anim) {
    final incoming = child.key == ValueKey(story.id);
    return AnimatedBuilder(
      animation: anim,
      child: child,
      builder: (context, child) {
        final t = 1 - Curves.easeOutCubic.transform(anim.value);
        final width = MediaQuery.sizeOf(context).width;
        if (incoming) return Transform.translate(offset: Offset(_dir * t * width, 0), child: child);
        // Going out: shrinks a little and darkens, like stepping back.
        return Transform.translate(
          offset: Offset(-_dir * t * width * 0.3, 0),
          child: Transform.scale(scale: 1 - 0.08 * t, child: Opacity(opacity: (1 - t * 0.6).clamp(0, 1), child: child)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    final p = pages?[_page];
    final still = reduceMotion(context);
    final Widget frame;
    if (pages == null || p == null) {
      frame = ColoredBox(
        color: Look.light.hero,
        child: SafeArea(
          child: Stack(children: [
            Center(child: _failed ? const Text('Could not open this story.', style: TextStyle(color: Colors.white, fontSize: 17)) : CircularProgressIndicator(color: Look.sun)),
            Align(alignment: Alignment.topRight, child: IconButton(tooltip: 'Close', color: Colors.white, onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.close))),
          ]),
        ),
      );
    } else {
      frame = _pageFrame(context, pages, p, still);
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p == null || p.fg == Colors.white ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: AnimatedSwitcher(
          duration: Duration(milliseconds: still ? 0 : 340),
          transitionBuilder: _slide,
          layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
          child: KeyedSubtree(key: ValueKey(story.id), child: frame),
        ),
      ),
    );
  }

  Widget _pageFrame(BuildContext context, List<StoryPage> pages, StoryPage p, bool still) {
    final chrome = Duration(milliseconds: still ? 0 : 180);
    return Semantics(
      label: 'Page ${_page + 1} of ${pages.length}',
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Next page'): _next,
        const CustomSemanticsAction(label: 'Previous page'): _back,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          HapticFeedback.selectionClick();
          d.globalPosition.dx < MediaQuery.sizeOf(context).width * 0.4 ? _back() : _next();
        },
        onLongPressStart: (_) {
          _time.stop();
          setState(() => _holding = true);
        },
        onLongPressEnd: (_) {
          setState(() => _holding = false);
          if (!p.wait && !reduceMotion(context)) _time.forward();
        },
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v.abs() > 250) _shift(v < 0 ? 1 : -1);
        },
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) > 350) Navigator.maybePop(context);
        },
        child: DecoratedBox(
          // A soft light from the top, like a photo, instead of a flat colour.
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(p.bg, Colors.white, 0.10)!, p.bg, Color.lerp(p.bg, Colors.black, 0.22)!],
              stops: const [0, 0.45, 1],
            ),
          ),
          child: SafeArea(
            child: DefaultTextStyle.merge(
              style: TextStyle(color: p.fg, fontFamily: bodyFont),
              child: Column(children: [
                AnimatedOpacity(
                  opacity: _holding ? 0 : 1,
                  duration: chrome,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
                    child: Column(children: [
                      AnimatedBuilder(
                        animation: _time,
                        builder: (_, _) => Row(children: [
                          for (var i = 0; i < pages.length; i++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 5),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: LinearProgressIndicator(
                                    minHeight: 3.5,
                                    value: i < _page ? 1 : (i > _page ? 0 : (_time.isAnimating || _time.value > 0 ? _time.value : 1)),
                                    color: p.fg,
                                    backgroundColor: p.fg.withValues(alpha: 0.3),
                                  ),
                                ),
                              ),
                            ),
                        ]),
                      ),
                      const SizedBox(height: 4),
                      Row(children: [
                        CircleAvatar(radius: 15, backgroundColor: p.fg.withValues(alpha: 0.16), child: Icon(story.icon, size: 17, color: p.fg)),
                        const SizedBox(width: 9),
                        Expanded(child: Text(story.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                        IconButton(tooltip: 'Close', color: p.fg, onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.close)),
                      ]),
                    ]),
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: Duration(milliseconds: still ? 0 : 260),
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(a), child: child),
                    ),
                    child: LayoutBuilder(
                      key: ValueKey('${story.id}-$_page'),
                      builder: (context, box) => SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight, minWidth: double.infinity), child: p.build(context)),
                      ),
                    ),
                  ),
                ),
                AnimatedOpacity(
                  opacity: _holding ? 0 : 1,
                  duration: chrome,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                    child: _showTapHint
                        ? Row(children: [
                            Icon(Icons.chevron_left, size: 18, color: p.fg),
                            Text('Tap left to go back', style: TextStyle(fontSize: 13, color: p.fg)),
                            const Spacer(),
                            Text('Tap right for next', style: TextStyle(fontSize: 13, color: p.fg)),
                            Icon(Icons.chevron_right, size: 18, color: p.fg),
                          ])
                        : Text('Hold to pause · swipe down to close', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: p.fg.withValues(alpha: 0.75))),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
