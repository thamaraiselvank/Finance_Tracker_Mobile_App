import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../export/export_data.dart' show ExportSection;
import '../services/services.dart';
import '../widgets/pieces.dart';
import 'export_screen.dart' show ExportButton;
import 'home_shell.dart' show HideAmountsButton;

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
        IconButtonTheme(
          data: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: Colors.white)),
          child: Padding(
            padding: const EdgeInsets.only(left: 8, right: 8),
            child: Row(children: [
              if (Navigator.canPop(context)) const BackButton(color: Colors.white) else const SizedBox(width: 12),
              Expanded(child: Text('Wealth', style: figure(26, color: Colors.white))),
              const ExportButton(sections: {ExportSection.holdings}),
              const HideAmountsButton(),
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
            semantics: '$when ${m(value)}. $note',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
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

/// What you own as one strip: tap a part to read it.
class AllocationStrip extends StatefulWidget {
  const AllocationStrip({super.key, required this.parts});

  /// Largest first.
  final List<({String name, double value, double share, String note})> parts;

  @override
  State<AllocationStrip> createState() => _AllocationStripState();
}

class _AllocationStripState extends State<AllocationStrip> {
  int _picked = 0;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final parts = widget.parts;
    final i = _picked.clamp(0, parts.length - 1);
    final p = parts[i];
    final total = parts.fold<double>(0, (s, x) => s + x.value);
    return Column(children: [
      SizedBox(
        height: 60,
        child: LayoutBuilder(
          builder: (context, box) {
            // Small parts stay wide enough to tap.
            const gap = 4.0, least = 24.0;
            final room = box.maxWidth - gap * (parts.length - 1);
            final raw = [for (final x in parts) total <= 0 ? 1 / parts.length : x.value / total];
            final least01 = (least / room).clamp(0.0, 1 / parts.length);
            final lifted = [for (final r in raw) r < least01 ? least01 : r];
            final sum = lifted.fold<double>(0, (a, b) => a + b);
            return Row(children: [
              for (final (k, x) in parts.indexed) ...[
                if (k > 0) const SizedBox(width: gap),
                Pressable(
                  label: '${x.name}, ${percent(x.share, digits: 0)}',
                  onTap: () => setState(() => _picked = k),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: room * lifted[k] / sum,
                    margin: EdgeInsets.symmetric(vertical: k == i ? 0 : 7),
                    decoration: BoxDecoration(
                      color: blockColors[k % blockColors.length].$1,
                      borderRadius: BorderRadius.circular(14),
                      border: k == i ? Border.all(color: look.ink, width: 3) : null,
                    ),
                  ),
                ),
              ],
            ]);
          },
        ),
      ),
      const SizedBox(height: 10),
      Block(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(children: [
          Container(width: 14, height: 14, decoration: BoxDecoration(color: blockColors[i % blockColors.length].$1, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              Text(p.note, style: TextStyle(fontSize: 14, color: look.mute)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(state.money.compact(p.value, hidden: state.hideAmounts), style: figure(24, color: look.ink)),
            Text('${percent(p.share, digits: 0)} of the total', style: TextStyle(fontSize: 13, color: look.mute)),
          ]),
        ]),
      ),
    ]);
  }
}
