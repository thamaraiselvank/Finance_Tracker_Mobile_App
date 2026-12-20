import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../widgets/pieces.dart';

/// Four short pages saying what Fin2Life does. New users see them before the
/// setup questions; they can be opened again from "How Fin2Life works".
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onDone, this.doneLabel = 'Get started'});
  final VoidCallback onDone;
  final String doneLabel;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _texts = [
    ('Know what is safe to spend', 'See what came in, what went out and how much you can spend today without running short this month.'),
    ('Payments come in by themselves', 'Fin2Life finds payments in your bank SMS, UPI app notifications and screenshots. You check them and add them. It asks before reading anything.'),
    ('Plan what comes next', 'Set budgets, see bills before they are due, save for goals and keep everything you own and owe in one place.'),
    ('Your data stays on your phone', 'Everything is kept encrypted on this phone. No account, no ads, and no server that receives your money details.'),
  ];

  bool get _last => _page == _texts.length - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_last) return widget.onDone();
    reduceMotion(context)
        ? _pages.jumpToPage(_page + 1)
        : _pages.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    const pictures = [_SpendPicture(), _InboxPicture(), _PlanPicture(), _PrivacyPicture()];
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: SizedBox(height: 48, child: _last ? null : TextButton(onPressed: widget.onDone, child: const Text('Skip'))),
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (final (i, (title, line)) in _texts.indexed)
                  ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 16), children: [
                    ExcludeSemantics(
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 280),
                        padding: const EdgeInsets.all(20),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: look.hero, borderRadius: BorderRadius.circular(32)),
                        child: pictures[i],
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(title, style: figure(30, color: look.ink)),
                    const SizedBox(height: 12),
                    Text(line, style: TextStyle(fontSize: 16, height: 1.45, color: look.mute)),
                  ]),
              ],
            ),
          ),
          Semantics(
            label: 'Page ${_page + 1} of ${_texts.length}',
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _texts.length; i++)
                Container(
                  width: i == _page ? 24 : 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(color: i == _page ? look.brand : look.track, borderRadius: BorderRadius.circular(4)),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _next,
              child: Text(_last ? widget.doneLabel : 'Next'),
            ),
          ),
        ]),
      ),
    );
  }
}

// The pictures are small examples in the app's own colours, so they follow
// the theme and dark mode. The figures are made up.

class _SpendPicture extends StatelessWidget {
  const _SpendPicture();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Safe to spend today', style: TextStyle(color: Colors.white, fontSize: 16)),
      const SizedBox(height: 4),
      FittedBox(child: Text('₹850', style: figure(64, color: Colors.white))),
      const SizedBox(height: 16),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(value: 0.62, minHeight: 14, color: look.accent, backgroundColor: look.heroSoft),
      ),
      const SizedBox(height: 10),
      const Text('₹12,400 left this month', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
    ]);
  }
}

/// A card row with an icon, a title and something on the right.
class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.title, required this.note, required this.end});
  final IconData icon;
  final String title, note;
  final Widget end;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Block(
        padding: const EdgeInsets.all(12),
        radius: 18,
        child: Row(children: [
          CircleAvatar(radius: 19, backgroundColor: look.track, child: Icon(icon, size: 20, color: look.ink)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: look.ink)),
              Text(note, style: TextStyle(fontSize: 13, color: look.mute)),
            ]),
          ),
          const SizedBox(width: 8),
          end,
        ]),
      ),
    );
  }
}

class _InboxPicture extends StatelessWidget {
  const _InboxPicture();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Text amount(String text, Color color) => Text(text, style: figure(17, color: color));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Line(icon: Icons.sms_outlined, title: 'Salary', note: 'Bank SMS', end: amount('+₹45,000', look.income)),
      _Line(icon: Icons.notifications_outlined, title: 'Groceries', note: 'UPI app', end: amount('−₹640', look.expense)),
      _Line(icon: Icons.image_outlined, title: 'Dinner', note: 'Screenshot', end: amount('−₹1,200', look.expense)),
    ]);
  }
}

class _PlanPicture extends StatelessWidget {
  const _PlanPicture();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Text value(String text) => Text(text, style: figure(17, color: look.ink));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Line(icon: Icons.event_repeat, title: 'Rent', note: 'Due in 3 days', end: value('₹15,000')),
      _Line(icon: Icons.flag_outlined, title: 'Goa trip', note: 'Saved so far', end: value('60%')),
      _Line(icon: Icons.trending_up, title: 'Net worth', note: 'Own minus owe', end: value('₹8.4L')),
    ]);
  }
}

class _PrivacyPicture extends StatelessWidget {
  const _PrivacyPicture();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      CircleAvatar(radius: 52, backgroundColor: look.accent, child: Icon(Icons.lock_outline, size: 52, color: look.onAccent)),
      const SizedBox(height: 24),
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        for (final t in const ['Encrypted', 'No account', 'No ads', 'Works offline'])
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: look.heroSoft, borderRadius: BorderRadius.circular(20)),
            child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
      ]),
    ]);
  }
}
