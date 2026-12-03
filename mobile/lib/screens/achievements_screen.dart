import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/achievements.dart';
import '../core/app_state.dart';
import '../core/format.dart';
import '../core/month_math.dart' show suggestedLimit;
import '../core/theme.dart';
import '../core/ui_prefs.dart';
import '../services/services.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';

const _bronze = Color(0xFFD08B4F);
const _silver = Color(0xFFB7C3CF);
const _gold = Look.sun;
const _badgeBg = Color(0xFF3B2763);

Color levelColor(int level, Look look) => switch (level) { 1 => _bronze, 2 => _silver, 3 => _gold, _ => look.track };

/// Loads the badges with today's streak and limit (without listening).
Future<List<Json>> loadBadges(BuildContext context) {
  final prefs = context.read<UiPrefs?>();
  final user = context.read<AppState>().user;
  final limit = prefs?.spendLimit ??
      suggestedLimit(monthlyIncome: toDouble(user?['monthly_income']), targetSavingsRate: toDouble(user?['target_savings_rate']));
  return context.services.badges!.list(streak: prefs?.streak ?? 0, monthlyLimit: limit);
}

String _target(BadgeDef b, num v, AppState state) => b.money ? state.money.compact(v, hidden: state.hideAmounts) : '${v.round()}';

/// Every badge: what is earned, and how far to the next level.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  bool _celebrated = false;

  Future<List<Json>> _load() async {
    final service = context.services.badges!;
    final list = await loadBadges(context);
    final fresh = list.where((b) => b['new'] == true).toList();
    if (fresh.isNotEmpty && !_celebrated) {
      _celebrated = true;
      await service.markSeen();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _celebrate(fresh);
      });
    }
    return list;
  }

  Future<void> _celebrate(List<Json> fresh) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(fresh.length == 1 ? 'New badge!' : '${fresh.length} new badges!', textAlign: TextAlign.center),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final b in fresh.take(4))
              if (badgeById(b['id'] as String) case final def?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: reduceMotion(ctx) ? 1 : 0.3, end: 1),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.elasticOut,
                      builder: (_, v, child) => Transform.scale(scale: v, child: child),
                      child: _Medal(def: def, level: b['level'] as int, size: 56),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(def.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(levelNames[b['level'] as int], style: TextStyle(color: Look.of(ctx).mute)),
                      ]),
                    ),
                  ]),
                ),
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Nice!'))],
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AsyncView<List<Json>>(
          load: _load,
          builder: (context, list, reload) {
            final levels = list.fold<int>(0, (s, b) => s + (b['level'] as int));
            final earned = list.where((b) => (b['level'] as int) > 0).length;
            final gold = list.where((b) => b['level'] == 3).length;
            return ListView(padding: EdgeInsets.zero, children: [
              HeroTop(
                color: _badgeBg,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const BackButton(color: Colors.white),
                    Expanded(child: Text('Badges', style: figure(24, color: Colors.white))),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    const Text('🏆', style: TextStyle(fontSize: 52)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('$earned of ${badges.length} earned', style: figure(26, color: Colors.white)),
                        Text('$levels of ${badges.length * 3} levels · $gold gold', style: const TextStyle(color: Color(0xFFE2D6F7), fontSize: 14)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: levels / (badges.length * 3), minHeight: 10, color: _gold, backgroundColor: const Color(0xFF5A4485)),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                child: LayoutBuilder(builder: (context, box) {
                  final w = (box.maxWidth - 12) / 2;
                  return Wrap(spacing: 12, runSpacing: 12, children: [
                    for (final b in list)
                      if (badgeById(b['id'] as String) case final def?) SizedBox(width: w, child: _BadgeTile(def: def, badge: b)),
                  ]);
                }),
              ),
            ]);
          },
        ),
      );
}

/// The emoji in a ring of its level's colour; greyed until earned.
class _Medal extends StatelessWidget {
  const _Medal({required this.def, required this.level, this.size = 64});
  final BadgeDef def;
  final int level;
  final double size;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: level == 0 ? look.track : levelColor(level, look).withValues(alpha: 0.25),
        border: Border.all(color: levelColor(level, look), width: size / 14),
      ),
      alignment: Alignment.center,
      child: Opacity(opacity: level == 0 ? 0.35 : 1, child: Text(def.emoji, style: TextStyle(fontSize: size * 0.45))),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.def, required this.badge});
  final BadgeDef def;
  final Json badge;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final level = badge['level'] as int;
    final value = badge['value'] as num;
    final next = level < 3 ? def.tiers[level] : null;
    final prev = level == 0 ? 0 : def.tiers[level - 1];
    return Block(
      label: '${def.title}, ${levelNames[level]}',
      onTap: () => _showBadge(context, def, badge),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Medal(def: def, level: level, size: 54),
          const Spacer(),
          if (badge['new'] == true) const Text('NEW', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.income)),
        ]),
        const SizedBox(height: 10),
        Text(def.title, maxLines: 2, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.2)),
        const SizedBox(height: 2),
        Text(levelNames[level], style: TextStyle(fontSize: 13, color: level == 0 ? look.mute : (level == 3 ? const Color(0xFFB8860B) : look.ink), fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        if (next != null) ...[
          ProgressBar(value: ((value - prev) / (next - prev)).clamp(0, 1).toDouble(), color: levelColor(level + 1, look)),
          const SizedBox(height: 6),
          Text('${_target(def, value < 0 ? 0 : value, state)} / ${_target(def, next, state)}', style: TextStyle(fontSize: 12, color: look.mute)),
        ] else
          Text('All levels done!', style: TextStyle(fontSize: 12, color: look.mute)),
      ]),
    );
  }
}

Future<void> _showBadge(BuildContext context, BadgeDef def, Json badge) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        final state = ctx.watch<AppState>();
        final look = Look.of(ctx);
        final level = badge['level'] as int;
        final at = badge['earned_at'] as DateTime?;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(children: [
            _Medal(def: def, level: level, size: 96),
            const SizedBox(height: 12),
            Text(def.title, style: figure(26, color: look.ink)),
            Text(level == 0 ? 'Not earned yet' : '${levelNames[level]}${at == null ? '' : ' · since ${DateFormat('d MMM y').format(at)}'}', style: TextStyle(color: look.mute)),
            const SizedBox(height: 6),
            Text('You are at ${_target(def, badge['value'] as num, state)} ${def.unit}.', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Block(
                  color: look.ground,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    Icon(i < level ? Icons.check_circle : Icons.radio_button_unchecked, color: i < level ? levelColor(i + 1, look) : look.mute),
                    const SizedBox(width: 12),
                    SizedBox(width: 56, child: Text(levelNames[i + 1], style: const TextStyle(fontWeight: FontWeight.w700))),
                    Expanded(child: Text(def.how.replaceAll('{n}', _target(def, def.tiers[i], state)))),
                  ]),
                ),
              ),
          ]),
        );
      },
    );

/// Home's badge strip: what is earned, what is next, and a nudge when a
/// new one is waiting to be seen.
class BadgesCard extends StatelessWidget {
  const BadgesCard({super.key, required this.list, this.onReturn});
  final List<Json> list;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final look = Look.of(context);
    final earned = list.where((b) => (b['level'] as int) > 0).toList()..sort((a, b) => (b['level'] as int).compareTo(a['level'] as int));
    final fresh = list.any((b) => b['new'] == true);
    // The badge closest to its next level.
    Json? next;
    var best = -1.0;
    for (final b in list) {
      final def = badgeById(b['id'] as String);
      final level = b['level'] as int;
      if (def == null || level == 3) continue;
      final share = ((b['value'] as num) / def.tiers[level]).toDouble();
      if (share < 1 && share > best) (best, next) = (share, b);
    }
    final nextDef = next == null ? null : badgeById(next['id'] as String);
    final note = fresh
        ? 'New badge unlocked! Tap to see it.'
        : nextDef == null
            ? 'Every badge is gold. Legend!'
            : 'Next: ${nextDef.title}, ${_target(nextDef, next!['value'] as num, state)} of ${_target(nextDef, nextDef.tiers[next['level'] as int], state)}';
    return Block(
      color: fresh ? Look.sun : null,
      label: 'Badges. ${earned.length} earned. $note',
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AchievementsScreen())).then((_) => onReturn?.call()),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('🏆 ${earned.length} of ${badges.length} badges', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fresh ? Look.onSun : null)),
              const SizedBox(width: 8),
              Flexible(
                child: Text([for (final b in earned.take(5)) badgeById(b['id'] as String)?.emoji ?? ''].join(' '),
                    maxLines: 1, overflow: TextOverflow.clip, style: const TextStyle(fontSize: 16)),
              ),
            ]),
            const SizedBox(height: 4),
            Text(note, style: TextStyle(fontSize: 14, color: fresh ? Look.onSun : look.mute, fontWeight: fresh ? FontWeight.w700 : null)),
          ]),
        ),
        Icon(Icons.chevron_right, color: fresh ? Look.onSun : look.mute),
      ]),
    );
  }
}
