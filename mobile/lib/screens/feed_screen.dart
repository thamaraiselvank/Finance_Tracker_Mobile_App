import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../services/services.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import 'insights_screen.dart';

/// Colours for an insight: background and text.
(Color, Color) insightColours(Json insight) => switch (insight['severity']) {
      'alert' => (const Color(0xFF8E2F1C), Colors.white),
      'warning' => (Look.sun, Look.onSun),
      'good' => (const Color(0xFF0B5B4F), Colors.white),
      _ => switch (insight['kind']) {
          'wealth' || 'income' => (const Color(0xFF17407F), Colors.white),
          'bill' => (Look.coral, Look.onCoral),
          _ => (const Color(0xFF43307A), Colors.white),
        },
    };

/// Insights one at a time, full screen: swipe up for the next.
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key, required this.insights});
  final List<Json> insights;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _pages = PageController();
  late final List<Json> _items = [...widget.insights];
  int _at = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _hide(Json item) async {
    try {
      await context.services.insights!.dismiss(item['key'] as String);
      if (!mounted) return;
      setState(() {
        _items.remove(item);
        _at = _at.clamp(0, _items.length);
      });
    } catch (_) {
      if (mounted) context.showSnack('Could not hide this. Please try again.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = _at < _items.length ? insightColours(_items[_at]).$2 : Colors.white;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: fg == Colors.white ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Look.light.hero,
        body: Stack(children: [
          PageView.builder(
            controller: _pages,
            scrollDirection: Axis.vertical,
            itemCount: _items.length + 1,
            onPageChanged: (i) {
              HapticFeedback.selectionClick();
              setState(() => _at = i);
            },
            itemBuilder: (context, i) => i < _items.length ? _page(context, _items[i], i) : _end(context),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
              child: Row(children: [
                Expanded(child: Text(_at < _items.length ? '${_at + 1} of ${_items.length}' : '', style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 15))),
                IconButton(tooltip: 'Close', color: fg, onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.close)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _page(BuildContext context, Json item, int i) {
    final (bg, fg) = insightColours(item);
    return ColoredBox(
      color: bg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 60, 24, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                      TweenAnimationBuilder<double>(
                        key: ValueKey(item['key']),
                        tween: Tween(begin: reduceMotion(context) ? 1 : 0.6, end: 1),
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOutBack,
                        builder: (_, v, child) => Transform.scale(scale: v, alignment: Alignment.centerLeft, child: child),
                        child: CircleAvatar(radius: 42, backgroundColor: fg.withValues(alpha: 0.16), child: Icon(insightLook(context, item).icon, color: fg, size: 42)),
                      ),
                      const SizedBox(height: 26),
                      Text(maskAmounts(context, item['title'] as String), style: figure(42, color: fg)),
                      const SizedBox(height: 16),
                      Text(maskAmounts(context, item['body'] as String), style: TextStyle(color: fg, fontSize: 19, height: 1.42)),
                    ]),
                  ),
                ),
              ),
            ),
            Row(children: [
              Expanded(
                flex: 2,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: fg, foregroundColor: bg, minimumSize: const Size(64, 54)),
                  onPressed: () => openInsightTarget(context, item['target'] as String?),
                  child: const Text('Open'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: fg, side: BorderSide(color: fg, width: 2), minimumSize: const Size(64, 54)),
                  onPressed: () => _hide(item),
                  child: const Text('Hide'),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Center(child: Column(children: [Icon(Icons.keyboard_arrow_up, color: fg), Text('Swipe up', style: TextStyle(color: fg, fontSize: 13))])),
          ]),
        ),
      ),
    );
  }

  Widget _end(BuildContext context) => ColoredBox(
        color: Look.light.hero,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircleAvatar(radius: 38, backgroundColor: Look.sun, child: Icon(Icons.check_rounded, size: 44, color: Look.onSun)),
              const SizedBox(height: 22),
              Text('You’re up to date', textAlign: TextAlign.center, style: figure(38, color: Colors.white)),
              const SizedBox(height: 24),
              FilledButton(style: FilledButton.styleFrom(backgroundColor: Look.sun, foregroundColor: Look.onSun), onPressed: () => Navigator.maybePop(context), child: const Text('Back to Home')),
            ]),
          ),
        ),
      );
}
