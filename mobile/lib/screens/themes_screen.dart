import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/pro.dart';
import '../core/theme.dart';
import '../widgets/pieces.dart';

/// Profile → Colour themes ("Finverse Skins"). Each card is a small picture
/// of Home in that theme, in the light or dark mode now on screen. Two are
/// free; the rest need Pro but can still be looked at.
class ThemesScreen extends StatelessWidget {
  const ThemesScreen({super.key});

  Future<void> _pick(BuildContext context, Skin skin) async {
    if (!skin.free && !context.read<ProStatus>().isPro) {
      final see = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(skin.name),
          content: const Text('This colour theme is part of Finverse Pro. Free includes Midnight & Electric Lime and Swiss Monochrome.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('See Pro')),
          ],
        ),
      );
      if (see == true && context.mounted) await openUpgrade(context, reason: 'Colour themes beyond the two free ones are part of Pro.');
      return;
    }
    await context.read<AppState>().setSkin(skin.id);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final pro = context.watch<ProStatus?>()?.isPro ?? true;
    final current = effectiveSkin(state.skinId, pro: pro).id;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('Colour themes')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        Text(
          'Every theme keeps the same money colours: green for money in, red for money out. '
          'Light or dark follows the Theme switch in Profile.',
          style: TextStyle(color: Look.of(context).mute, height: 1.4),
        ),
        const SizedBox(height: 14),
        for (final skin in Skins.all)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _SkinCard(
              skin: skin,
              look: dark ? skin.dark : skin.light,
              selected: skin.id == current,
              locked: !skin.free && !pro,
              onTap: () => _pick(context, skin),
            ),
          ),
      ]),
    );
  }
}

class _SkinCard extends StatelessWidget {
  const _SkinCard({required this.skin, required this.look, required this.selected, required this.locked, required this.onTap});
  final Skin skin;
  final Look look;
  final bool selected, locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final page = Look.of(context);
    return Semantics(
      selected: selected,
      button: true,
      label: '${skin.name}. ${skin.feel}${locked ? ' Pro.' : ''}${selected ? ' In use.' : ''}',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: page.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: selected ? page.brand : page.track, width: selected ? 2.5 : 1.5),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Preview(look: look),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(skin.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(skin.feel, style: TextStyle(fontSize: 13, color: page.mute)),
                ]),
              ),
              const SizedBox(width: 8),
              if (selected)
                Icon(Icons.check_circle, color: page.brand)
              else if (locked)
                const ProBadge()
              else
                Text('Free', style: TextStyle(fontWeight: FontWeight.w700, color: page.mute)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// A tiny Home: the top block with its number and bars, a card with a
/// button, and money in / out.
class _Preview extends StatelessWidget {
  const _Preview({required this.look});
  final Look look;

  @override
  Widget build(BuildContext context) {
    const heights = [0.4, 0.7, 0.3, 0.05, 0.55, 1.0, 0.45, 0.25, 0.6, 0.5, 0.5, 0.5, 0.5, 0.5];
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: look.ground,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: look.hero, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Safe to spend today', style: TextStyle(color: look.heroMute, fontSize: 12)),
              Text('₹1,240', style: figure(30, color: look.accent)),
              const SizedBox(height: 8),
              SizedBox(
                height: 22,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final (i, h) in heights.indexed)
                    Expanded(
                      child: Container(
                        height: 22 * h + 3,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(color: i < 9 ? look.barPast : look.barFuture, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: look.track)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('+₹52,000', style: TextStyle(color: look.income, fontWeight: FontWeight.w700, fontSize: 13)),
                    Text('−₹21,540', style: TextStyle(color: look.expense, fontWeight: FontWeight.w700, fontSize: 13)),
                  ]),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: ShapeDecoration(color: look.brand, shape: const StadiumBorder()),
                child: Text('Mark paid', style: TextStyle(color: look.onBrand, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: ShapeDecoration(color: look.navPill, shape: const StadiumBorder()),
                child: Icon(Icons.home_rounded, size: 18, color: look.navOn),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
