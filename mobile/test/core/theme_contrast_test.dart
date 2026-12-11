import 'dart:math' as math;

import 'package:finance_tracker_mobile/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio between two colours (1 to 21).
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  // Every pair of text and background the app uses, for every theme, in
  // light and dark. 4.5 is the standard for normal text.
  for (final skin in Skins.all) {
    for (final (mode, look) in [('light', skin.light), ('dark', skin.dark)]) {
      test('${skin.name} ($mode): all text is easy to read', () {
        final pairs = <String, (Color, Color)>{
          'text on background': (look.ink, look.ground),
          'text on card': (look.ink, look.card),
          'grey text on card': (look.mute, look.card),
          'grey text on background': (look.mute, look.ground),
          'links / icons on background': (look.brand, look.ground),
          'links / icons on card': (look.brand, look.card),
          'button text': (look.onBrand, look.brand),
          'chip text': (look.onBrandSoft, look.brandSoft),
          'white text on top of Home': (Colors.white, look.hero),
          'white text on soft top': (Colors.white, look.heroSoft),
          'pale text on top of Home': (look.heroMute, look.hero),
          'pale text on soft top': (look.heroMute, look.heroSoft),
          'big number on top of Home': (look.accent, look.hero),
          'text on highlight': (look.onAccent, look.accent),
          'white text on wealth': (Colors.white, look.wealth),
          'white text on soft wealth': (Colors.white, look.wealthSoft),
          'pale text on wealth': (look.wealthMute, look.wealth),
          'selected tab': (look.navOn, look.navPill),
          'selected tab label': (look.navOn, look.nav),
          'grey tab label': (look.mute, look.nav),
          'chart label': (look.onLead, look.lead),
          'money in': (look.income, look.card),
          'money out': (look.expense, look.card),
          'warning': (look.warning, look.card),
          'info': (look.info, look.card),
        };
        final failing = [
          for (final e in pairs.entries)
            if (contrast(e.value.$1, e.value.$2) < 4.5) '${e.key}: ${contrast(e.value.$1, e.value.$2).toStringAsFixed(2)}',
        ];
        expect(failing, isEmpty);
      });
    }
  }

  test('the check would catch lime text on white', () {
    expect(contrast(const Color(0xFFC6F432), Colors.white), lessThan(1.5));
    expect(Skins.lime.light.brand, isNot(Skins.lime.light.accent)); // lime is a fill in light mode, never text
  });

  test('the money colours are the same in every theme', () {
    for (final skin in Skins.all) {
      expect(skin.light.income, const Color(0xFF15803D));
      expect(skin.light.expense, const Color(0xFFDC2626));
      expect(skin.light.ground, const Color(0xFFF6F7F9));
      expect(skin.dark.ground, const Color(0xFF0E0F13));
      expect(skin.dark.card, const Color(0xFF181A20));
      expect(skin.light.ink, const Color(0xFF14161C));
      expect(skin.dark.ink, const Color(0xFFF2F3F5));
    }
  });

  test('text on a colour block picks black or white, whichever reads better', () {
    for (final c in [for (final s in Skins.all) ...[s.light.income, s.dark.income, s.light.expense, s.dark.expense, s.light.accent, s.dark.brand]]) {
      final picked = textOn(c);
      final other = picked == Colors.white ? const Color(0xFF14161C) : Colors.white;
      expect(contrast(picked, c), greaterThanOrEqualTo(contrast(other, c)), reason: '$c');
    }
  });

  test('two free themes, lime first; Pro themes fall back to lime without Pro', () {
    expect(Skins.all.first.id, 'lime');
    expect([for (final s in Skins.all) if (s.free) s.id], ['lime', 'swiss']);
    expect(Skins.all.length, 7);
    expect(effectiveSkin('lavender', pro: false).id, 'lime');
    expect(effectiveSkin('lavender', pro: true).id, 'lavender');
    expect(effectiveSkin('swiss', pro: false).id, 'swiss');
    expect(effectiveSkin('nonsense', pro: true).id, 'lime');
  });
}
