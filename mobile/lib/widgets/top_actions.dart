/// What every tab has at the top right: inbox, hide amounts, profile. And
/// the row of shortcuts that puts each tool next to what it is about.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../capture/sms_sync.dart';
import '../core/app_state.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../screens/more_screen.dart';
import '../screens/review_inbox_screen.dart';
import '../services/services.dart';
import 'pieces.dart';

/// Goes up when money data may have changed on a pushed screen (the inbox,
/// an import, a restore), so the tabs read it again.
final dataVersion = ValueNotifier<int>(0);

Future<void> openPage(BuildContext context, Widget page, {ProFeature? pro}) async {
  await Navigator.push(context, MaterialPageRoute(builder: (_) => pro == null ? page : ProGate(feature: pro, child: page)));
  dataVersion.value++;
}

Future<void> openInbox(BuildContext context) => openPage(context, const ReviewInboxScreen(cards: true));

class TopActions extends StatelessWidget {
  const TopActions({super.key, this.onColour = false, this.soft});

  /// On a coloured block (white icons).
  final bool onColour;
  final Color? soft;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final state = context.watch<AppState>();
    final waiting = context.watch<SmsSync?>()?.pendingCount ?? 0;
    final fg = onColour ? Colors.white : look.ink;
    final bg = soft ?? (onColour ? look.heroSoft : look.card);
    final letter = state.displayName.isEmpty ? '?' : state.displayName[0].toUpperCase();
    Widget round(IconData icon, String tip, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: RoundIcon(icon: icon, tooltip: tip, onPressed: onTap, background: bg, foreground: fg),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (context.read<Services>().capture != null)
        Stack(clipBehavior: Clip.none, children: [
          round(Icons.inbox_outlined, waiting > 0 ? 'Inbox, $waiting waiting' : 'Inbox', () => openInbox(context)),
          if (waiting > 0)
            Positioned(
              right: -2,
              top: -2,
              child: IgnorePointer(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: const ShapeDecoration(color: Look.sun, shape: StadiumBorder()),
                  child: Text(waiting > 99 ? '99+' : '$waiting', style: const TextStyle(color: Look.onSun, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              ),
            ),
        ]),
      round(state.hideAmounts ? Icons.visibility_off_outlined : Icons.visibility_outlined, state.hideAmounts ? 'Show amounts' : 'Hide amounts', context.read<AppState>().toggleHideAmounts),
      Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Tooltip(
          message: 'Profile',
          child: Pressable(
            label: 'Profile',
            onTap: () => openPage(context, const MoreScreen()),
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Look.sun, shape: BoxShape.circle),
              child: ExcludeSemantics(child: Text(letter, style: figure(20, color: Look.onSun))),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// One shortcut.
typedef Shortcut = ({IconData icon, String label, Widget page, ProFeature? pro});

/// Shortcuts in a row, to slide sideways.
class QuickLinks extends StatelessWidget {
  const QuickLinks(this.items, {super.key});
  final List<Shortcut> items;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final isPro = context.watch<ProStatus?>()?.isPro ?? true;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final s in items)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Block(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              label: s.label,
              onTap: () => openPage(context, s.page, pro: s.pro),
              child: Row(children: [
                Icon(s.icon, size: 20, color: look.navOn),
                const SizedBox(width: 8),
                Text(s.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                if (s.pro != null && !isPro) ...[const SizedBox(width: 6), Icon(Icons.lock, size: 14, color: look.mute)],
              ]),
            ),
          ),
      ]),
    );
  }
}
