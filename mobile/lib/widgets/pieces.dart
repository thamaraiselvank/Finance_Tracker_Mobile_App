/// The moving parts of the design: numbers that count up, the bars you can
/// drag along, blocks that press in when tapped.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// A number that counts to [value] when it appears or changes.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.text, required this.style});
  final double value;
  final String Function(double) text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: Duration(milliseconds: reduceMotion(context) ? 0 : 650),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Text(text(v), maxLines: 1, style: style),
      );
}

/// Sinks a little while pressed.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.label});
  final Widget child;
  final VoidCallback? onTap;

  /// For screen readers, when the child's own text is not enough.
  final String? label;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: widget.onTap != null,
        label: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  widget.onTap!();
                },
          onTapDown: widget.onTap == null ? null : (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          child: AnimatedScale(scale: _down ? 0.97 : 1, duration: const Duration(milliseconds: 110), child: widget.child),
        ),
      );
}

/// A solid, rounded block.
class Block extends StatelessWidget {
  const Block({super.key, required this.child, this.color, this.onTap, this.padding = const EdgeInsets.all(16), this.radius = 22, this.label});
  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double radius;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(color: color ?? Look.of(context).card, borderRadius: BorderRadius.circular(radius)),
      child: child,
    );
    return onTap == null ? box : Pressable(onTap: onTap, label: label, child: box);
  }
}

/// The coloured top of a screen, running under the status bar.
class HeroTop extends StatelessWidget {
  const HeroTop({super.key, required this.color, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 18)});
  final Color color;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Container(
          width: double.infinity,
          padding: padding.copyWith(top: padding.top + MediaQuery.paddingOf(context).top),
          decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32))),
          child: child,
        ),
      );
}

/// A round button on a coloured block.
class RoundIcon extends StatelessWidget {
  const RoundIcon({super.key, required this.icon, required this.tooltip, required this.onPressed, required this.background, this.foreground = Colors.white});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color background, foreground;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(backgroundColor: background, foregroundColor: foreground, fixedSize: const Size(44, 44)),
        icon: Icon(icon, size: 21),
      );
}

/// Bars you drag along with a finger. [heights] are 0..1.
class ScrubBars extends StatelessWidget {
  const ScrubBars({super.key, required this.heights, required this.colors, required this.selected, required this.onSelect, required this.semantics, this.height = 96});
  final List<double> heights;
  final List<Color> colors;
  final int selected;
  final ValueChanged<int> onSelect;

  /// What the chosen bar says, for screen readers.
  final String semantics;
  final double height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          void pick(double x) {
            final i = (x / box.maxWidth * heights.length).floor().clamp(0, heights.length - 1);
            if (i == selected) return;
            HapticFeedback.selectionClick();
            onSelect(i);
          }

          return Semantics(
            slider: true,
            label: 'Day of the month',
            value: semantics,
            increasedValue: 'Next day',
            decreasedValue: 'Previous day',
            onIncrease: () => onSelect(math.min(heights.length - 1, selected + 1)),
            onDecrease: () => onSelect(math.max(0, selected - 1)),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => pick(d.localPosition.dx),
              onHorizontalDragStart: (d) => pick(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => pick(d.localPosition.dx),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: reduceMotion(context) ? 1 : 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, t, _) => CustomPaint(size: Size(box.maxWidth, height), painter: _BarsPainter(heights, colors, selected, t)),
              ),
            ),
          );
        },
      );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.heights, this.colors, this.selected, this.t);
  final List<double> heights;
  final List<Color> colors;
  final int selected;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / heights.length;
    final gap = math.min(4.0, slot * 0.35);
    for (var i = 0; i < heights.length; i++) {
      // Bars rise one after another, left to right.
      final delay = i / heights.length * 0.4;
      final rise = ((t - delay) / 0.6).clamp(0.0, 1.0);
      final h = math.max(6.0, heights[i].clamp(0.0, 1.0) * size.height) * rise;
      final rect = Rect.fromLTWH(i * slot + gap / 2, size.height - h, slot - gap, h);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = i == selected ? Look.sun : colors[i]);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.t != t || old.selected != selected || old.heights != heights || old.colors != colors;
}

/// A line you drag along. [values] left to right.
class ScrubLine extends StatelessWidget {
  const ScrubLine({super.key, required this.positions, required this.values, required this.selected, required this.onSelect, required this.line, required this.fill, required this.semantics, this.height = 150});

  /// Where each value sits, 0..1 (readings are not always a day apart).
  final List<double> positions;
  final List<double> values;
  final int selected;
  final ValueChanged<int> onSelect;
  final Color line, fill;
  final String semantics;
  final double height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          void pick(double x) {
            final at = (x - 12) / (box.maxWidth - 24);
            var best = 0;
            for (var i = 1; i < positions.length; i++) {
              if ((positions[i] - at).abs() < (positions[best] - at).abs()) best = i;
            }
            if (best == selected) return;
            HapticFeedback.selectionClick();
            onSelect(best);
          }

          return Semantics(
            slider: true,
            label: 'Net worth over time',
            value: semantics,
            increasedValue: 'Later',
            decreasedValue: 'Earlier',
            onIncrease: () => onSelect(math.min(values.length - 1, selected + 1)),
            onDecrease: () => onSelect(math.max(0, selected - 1)),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => pick(d.localPosition.dx),
              onHorizontalDragStart: (d) => pick(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => pick(d.localPosition.dx),
              child: CustomPaint(size: Size(box.maxWidth, height), painter: _LinePainter(positions, values, selected, line, fill)),
            ),
          );
        },
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.positions, this.values, this.selected, this.line, this.fill);
  final List<double> positions, values;
  final int selected;
  final Color line, fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    final span = hi - lo < 1 ? 1.0 : hi - lo;
    Offset at(int i) => Offset(12 + positions[i] * (size.width - 24), size.height - 22 - (values[i] - lo) / span * (size.height - 44));
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    final area = Path.from(path)
      ..lineTo(at(values.length - 1).dx, size.height)
      ..lineTo(at(0).dx, size.height)
      ..close();
    canvas
      ..drawPath(area, Paint()..color = fill)
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    final p = at(selected.clamp(0, values.length - 1));
    final mark = Paint()
      ..color = Look.sun
      ..strokeWidth = 2;
    for (var y = 6.0; y < size.height; y += 8) {
      canvas.drawLine(Offset(p.dx, y), Offset(p.dx, math.min(y + 3, size.height)), mark);
    }
    canvas
      ..drawCircle(p, 11, Paint()..color = fill)
      ..drawCircle(p, 8, Paint()..color = Look.sun);
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.selected != selected || old.values != values || old.fill != fill;
}

/// Splits a rectangle into areas in proportion to [values] (largest first),
/// keeping the pieces as square as it can.
List<Rect> treemap(List<double> values, Rect area) {
  final out = <Rect>[];
  final total = values.fold<double>(0, (a, b) => a + b);
  if (total <= 0 || area.isEmpty) return [for (final _ in values) Rect.zero];
  final scaled = [for (final v in values) v / total * area.width * area.height];
  var rest = area;
  var i = 0;
  double worst(List<double> row, double side) {
    final sum = row.fold<double>(0, (a, b) => a + b);
    final big = row.reduce(math.max), small = row.reduce(math.min);
    return math.max(side * side * big / (sum * sum), sum * sum / (side * side * small));
  }

  while (i < scaled.length) {
    final side = math.min(rest.width, rest.height);
    final row = <double>[scaled[i++]];
    while (i < scaled.length && worst([...row, scaled[i]], side) <= worst(row, side)) {
      row.add(scaled[i++]);
    }
    final sum = row.fold<double>(0, (a, b) => a + b);
    if (rest.width >= rest.height) {
      final w = i >= scaled.length ? rest.width : sum / rest.height;
      var y = rest.top;
      for (final v in row) {
        final h = v / sum * rest.height;
        out.add(Rect.fromLTWH(rest.left, y, w, h));
        y += h;
      }
      rest = Rect.fromLTRB(rest.left + w, rest.top, rest.right, rest.bottom);
    } else {
      final h = i >= scaled.length ? rest.height : sum / rest.width;
      var x = rest.left;
      for (final v in row) {
        final w = v / sum * rest.width;
        out.add(Rect.fromLTWH(x, rest.top, w, h));
        x += w;
      }
      rest = Rect.fromLTRB(rest.left, rest.top + h, rest.right, rest.bottom);
    }
  }
  return out;
}
