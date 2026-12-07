import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../export/export_data.dart' show ExportSection;
import '../services/services.dart';
import '../widgets/pieces.dart';
import 'export_screen.dart' show ExportButton;
import '../widgets/top_actions.dart';

/// Top of Wealth: net worth, and how it moved, as a line to drag along.
class WealthHero extends StatefulWidget {
  const WealthHero({super.key, required this.summary, required this.history});
  final Json summary;

  /// Net-worth readings, oldest first (phone-only version).
  final List<Json> history;

  @override
  State<WealthHero> createState() => _WealthHeroState();
}

class _WealthHeroState extends State<WealthHero> {
  static const _ranges = {'1M': 30, '3M': 91, '6M': 182, '1Y': 365, 'All': null};
  String? _range;
  int? _picked;

  /// Show what is owned and owed, not only the difference.
  bool _split = false;

  List<Json> _inRange(String range) {
    final h = widget.history;
    final days = _ranges[range];
    if (days == null || h.isEmpty) return h;
    final from = toDate(h.last['date'])!.subtract(Duration(days: days));
    return h.where((r) => !toDate(r['date'])!.isBefore(from)).toList();
  }

  /// The shortest time with a few readings, until the user chooses.
  String get _shownRange => _range ?? _ranges.keys.firstWhere((r) => _inRange(r).length >= 5, orElse: () => 'All');

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    String m(double v) => state.money.format(v, hidden: state.hideAmounts);
    final shown = _inRange(_shownRange);
    final chart = shown.length >= 2;
    final i = chart ? (_picked ?? shown.length - 1).clamp(0, shown.length - 1) : 0;
    final latest = !chart || i == shown.length - 1;
    final value = latest ? toDouble(widget.summary['net_worth']) : toDouble(shown[i]['net_worth']);
    final since = chart ? value - toDouble(shown.first['net_worth']) : 0.0;
    final when = latest ? 'Net worth today' : 'Net worth, ${displayDate(toDate(shown[i]['date']))}';
    final note = !chart
        ? (widget.history.isEmpty ? '' : 'A line of how it grows shows up here after a few days.')
        : i == 0
            ? 'Where this line starts'
            : '${since >= 0 ? 'Up' : 'Down'} ${m(since.abs())} since ${shortDate(toDate(shown.first['date']))}';
    final first = chart ? toDate(shown.first['date'])! : null;
    final days = chart ? toDate(shown.last['date'])!.difference(first!).inDays : 0;

    return HeroTop(
      color: look.wealth,
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTheme(
          data: const IconThemeData(color: Colors.white),
          child: Padding(
            padding: const EdgeInsets.only(left: 8, right: 20, top: 6),
            child: Row(children: [
              if (Navigator.canPop(context)) const BackButton(color: Colors.white) else const SizedBox(width: 12),
              Expanded(child: Text('Wealth', style: figure(26, color: Colors.white))),
              IconButtonTheme(data: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: Colors.white)), child: const ExportButton(sections: {ExportSection.holdings})),
              TopActions(onColour: true, soft: look.wealthSoft),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(when, style: TextStyle(color: look.wealthMute, fontSize: 15)),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(m(value), maxLines: 1, style: figure(46, color: Colors.white))),
            if (note.isNotEmpty) Text(note, style: const TextStyle(color: Look.sun, fontSize: 15, fontWeight: FontWeight.w600)),
          ]),
        ),
        if (chart) ...[
          ScrubLine(
            positions: [for (final h in shown) days == 0 ? 0.0 : toDate(h['date'])!.difference(first!).inDays / days],
            values: [for (final h in shown) toDouble(h['net_worth'])],
            selected: i,
            onSelect: (k) => setState(() => _picked = k),
            line: const Color(0xFF8FC7FF),
            fill: look.wealthSoft,
            extra: [
              if (_split) ...[
                (values: [for (final h in shown) toDouble(h['assets'])], color: const Color(0xFF8FE0C4)),
                (values: [for (final h in shown) toDouble(h['liabilities'])], color: Look.coral),
              ],
            ],
            semantics: '$when ${m(value)}. $note',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 14, 0),
            child: Row(children: [
              Expanded(
                child: !_split
                    ? const Text('Net worth only', style: TextStyle(color: Colors.white, fontSize: 14))
                    : Wrap(spacing: 14, runSpacing: 2, children: [
                        for (final (color, label) in [
                          (const Color(0xFF8FE0C4), 'Own ${state.money.compact(shown[i]['assets'], hidden: state.hideAmounts)}'),
                          (Look.coral, 'Owe ${state.money.compact(shown[i]['liabilities'], hidden: state.hideAmounts)}'),
                        ])
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                          ]),
                      ]),
              ),
              Flexible(
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: Look.sun),
                  onPressed: () => setState(() => _split = !_split),
                  child: Text(_split ? 'Net worth only' : 'Show own and owe'),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Row(children: [
              for (final r in _ranges.keys)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(40, 42),
                        backgroundColor: r == _shownRange ? Colors.white : look.wealthSoft,
                        foregroundColor: r == _shownRange ? Look.light.wealth : Colors.white,
                      ),
                      onPressed: () => setState(() {
                        _range = r;
                        _picked = null;
                      }),
                      child: Text(r),
                    ),
                  ),
                ),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// What you own as a ring, with a list of every kind below. Tap a slice
/// or a row to read it in the middle; tap again for the total.
class AllocationStrip extends StatefulWidget {
  const AllocationStrip({super.key, required this.parts});

  /// Largest first.
  final List<({String name, double value, double share, String note})> parts;

  @override
  State<AllocationStrip> createState() => _AllocationStripState();
}

class _AllocationStripState extends State<AllocationStrip> {
  int? _picked;

  void _pick(int k) => setState(() => _picked = _picked == k ? null : k);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final parts = widget.parts;
    final picked = _picked != null && _picked! < parts.length ? _picked : null;
    final total = parts.fold<double>(0, (s, x) => s + x.value);
    final shares = [for (final x in parts) total <= 0 ? 1 / parts.length : x.value / total];
    Color colorOf(int k) => blockColors[k % blockColors.length].$1;
    String m(double v) => state.money.compact(v, hidden: state.hideAmounts);
    final centre = picked == null
        ? (title: 'Total', value: m(total), note: parts.length == 1 ? '1 kind' : '${parts.length} kinds')
        : (title: parts[picked].name, value: m(parts[picked].value), note: percent(shares[picked] * 100, digits: 0));

    return Block(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Column(children: [
        LayoutBuilder(builder: (context, box) {
          final size = box.maxWidth.clamp(0.0, 230.0);
          return SizedBox.square(
            dimension: size,
            child: GestureDetector(
              onTapUp: (d) {
                final k = _AllocationPainter.hit(d.localPosition, Size.square(size), shares);
                if (k != null) _pick(k);
              },
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: reduceMotion(context) ? 0 : 900),
                curve: Curves.easeOutCubic,
                builder: (_, t, child) => CustomPaint(
                  painter: _AllocationPainter(shares: shares, colors: [for (var k = 0; k < parts.length; k++) colorOf(k)], picked: picked, progress: t, track: look.track),
                  child: child,
                ),
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(size * 0.24),
                    child: Semantics(
                      liveRegion: true,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(centre.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: look.mute)),
                        FittedBox(fit: BoxFit.scaleDown, child: Text(centre.value, style: figure(26, color: look.ink))),
                        Text(centre.note, style: TextStyle(fontSize: 13, color: look.mute, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 16),
        for (final (k, x) in parts.indexed)
          Pressable(
            label: '${x.name}, ${m(x.value)}, ${percent(shares[k] * 100, digits: 0)} of what you own. ${x.note}',
            onTap: () => _pick(k),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: picked == k ? colorOf(k).withValues(alpha: 0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(children: [
                Row(children: [
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: colorOf(k), borderRadius: BorderRadius.circular(4))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: x.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: '  ${x.note}', style: TextStyle(fontSize: 13, color: look.mute)),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  Text(m(x.value), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  SizedBox(
                    width: 48,
                    child: Text(percent(shares[k] * 100, digits: 0), textAlign: TextAlign.right, style: TextStyle(fontSize: 14, color: look.mute, fontWeight: FontWeight.w600)),
                  ),
                ]),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 22),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(value: shares[k], minHeight: 4, color: colorOf(k), backgroundColor: look.track),
                  ),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// The ring: one arc per kind, with a small gap between them; the chosen
/// one is drawn thicker.
class _AllocationPainter extends CustomPainter {
  _AllocationPainter({required this.shares, required this.colors, required this.picked, required this.progress, required this.track});
  final List<double> shares;
  final List<Color> colors;
  final int? picked;
  final double progress;
  final Color track;

  static const _start = -math.pi / 2;

  /// Which slice a tap at [p] landed on (null for the middle or outside).
  static int? hit(Offset p, Size size, List<double> shares) {
    final c = size.center(Offset.zero);
    final d = p - c;
    final r = size.shortestSide / 2;
    if (d.distance < r * 0.55 || d.distance > r * 1.05) return null;
    var a = math.atan2(d.dy, d.dx) - _start;
    while (a < 0) {
      a += 2 * math.pi;
    }
    var at = 0.0;
    for (final (k, s) in shares.indexed) {
      at += s * 2 * math.pi;
      if (a <= at) return k;
    }
    return shares.length - 1;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final thick = r * 0.2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r - thick * 0.75);
    canvas.drawArc(rect, 0, 2 * math.pi, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thick
      ..color = track);
    // A gap of about 2 px between slices (none for a single slice).
    final gap = shares.length > 1 ? 2.5 / rect.width * 2 : 0.0;
    var at = _start;
    final sweepAll = 2 * math.pi * progress;
    for (final (k, s) in shares.indexed) {
      final full = s * 2 * math.pi;
      final sweep = math.min(full, math.max(0.0, _start + sweepAll - at));
      if (sweep > gap) {
        canvas.drawArc(rect, at + gap / 2, sweep - gap, false, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = k == picked ? thick * 1.45 : thick
          ..color = picked == null || picked == k ? colors[k] : colors[k].withValues(alpha: 0.35));
      }
      at += full;
    }
  }

  @override
  bool shouldRepaint(_AllocationPainter old) => old.progress != progress || old.picked != picked || old.shares != shares || old.track != track;
}
