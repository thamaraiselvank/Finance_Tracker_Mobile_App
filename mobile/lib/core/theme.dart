import 'package:material_ui/material_ui.dart';

/// Meaning colours: the same in every colour theme (see [Palette]).
/// Light mode uses money in #15803D and money out #DC2626; dark mode uses
/// lighter shades of the same colours so small text stays readable on
/// near-black. Warning is a deeper amber in light mode (#D97706 is too
/// faint for small text on white).
class AppColors {
  static Color get brand => Palette.look.brand;
  static Color get income => Palette.look.income;
  static Color get expense => Palette.look.expense;
  static Color get warning => Palette.look.warning;
  static Color get info => Palette.look.info;
}

/// Big numbers and screen titles.
const displayFont = 'BricolageGrotesque';
const bodyFont = 'Figtree';

/// Every colour of one theme in light or dark. The neutrals (background,
/// cards, text) and the meaning colours are shared by all themes, so each
/// theme only brings its 10%: [brand], [accent] and the top of Home.
///
/// The 60–30–10 rule: about 60% neutral background ([ground]), 30% cards
/// and surfaces ([card], [track]), 10% theme colour ([hero], [brand],
/// [accent]). [hero] and [wealth] are always dark enough for white text.
class Look extends ThemeExtension<Look> {
  const Look._({
    required this.ground,
    required this.card,
    required this.ink,
    required this.mute,
    required this.track,
    required this.hero,
    required this.heroSoft,
    required this.heroMute,
    required this.wealth,
    required this.wealthSoft,
    required this.wealthMute,
    required this.nav,
    required this.navOn,
    required this.navPill,
    required this.barPast,
    required this.barFuture,
    required this.brand,
    required this.onBrand,
    required this.brandSoft,
    required this.onBrandSoft,
    required this.accent,
    required this.onAccent,
    required this.lead,
    required this.onLead,
    required this.income,
    required this.expense,
    required this.warning,
    required this.info,
  });

  final Color ground, card, ink, mute, track, hero, heroSoft, heroMute, wealth, wealthSoft, wealthMute, nav, navOn, navPill, barPast, barFuture;

  /// Buttons, links and icons on the background; text on it is [onBrand].
  final Color brand, onBrand, brandSoft, onBrandSoft;

  /// The highlight: the big number on Home, banners, story rings.
  final Color accent, onAccent;

  /// First chart colour (then the shared ones in [blockColors]).
  final Color lead, onLead;
  final Color income, expense, warning, info;

  /// The theme's highlight (it was always yellow, hence the name).
  static Color get sun => Palette.look.accent;
  static Color get onSun => Palette.look.onAccent;

  /// A soft red for "spent" blocks, the same in every theme.
  static const coral = Color(0xFFF88E86);
  static const onCoral = Color(0xFF3D0B08);
  static const blue = Color(0xFF1F4FA3);

  /// The current theme in light and in dark.
  static Look get light => Palette.skin.light;
  static Look get dark => Palette.skin.dark;

  static Look of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<Look>() ?? (theme.brightness == Brightness.dark ? Palette.skin.dark : Palette.skin.light);
  }

  @override
  Look copyWith() => this;

  @override
  Look lerp(Look? other, double t) => other == null || t < 0.5 ? this : other;
}

/// Shared by every theme: neutrals and meaning colours.
Look _light({
  required Color brand,
  required Color onBrand,
  required Color brandSoft,
  required Color onBrandSoft,
  required Color accent,
  required Color onAccent,
  required Color hero,
  required Color heroSoft,
  required Color heroMute,
  required Color wealth,
  required Color wealthSoft,
  required Color wealthMute,
  required Color barPast,
  required Color barFuture,
  required Color navOn,
  required Color navPill,
  required Color lead,
  required Color onLead,
}) =>
    Look._(
      ground: const Color(0xFFF6F7F9),
      card: const Color(0xFFFFFFFF),
      ink: const Color(0xFF14161C),
      mute: const Color(0xFF5F6673),
      track: const Color(0xFFE6E8EC),
      nav: const Color(0xFFFFFFFF),
      income: const Color(0xFF15803D),
      expense: const Color(0xFFDC2626),
      warning: const Color(0xFFB45309),
      info: const Color(0xFF2563EB),
      brand: brand,
      onBrand: onBrand,
      brandSoft: brandSoft,
      onBrandSoft: onBrandSoft,
      accent: accent,
      onAccent: onAccent,
      hero: hero,
      heroSoft: heroSoft,
      heroMute: heroMute,
      wealth: wealth,
      wealthSoft: wealthSoft,
      wealthMute: wealthMute,
      barPast: barPast,
      barFuture: barFuture,
      navOn: navOn,
      navPill: navPill,
      lead: lead,
      onLead: onLead,
    );

Look _dark({
  required Color brand,
  required Color onBrand,
  required Color brandSoft,
  required Color onBrandSoft,
  required Color accent,
  required Color onAccent,
  required Color hero,
  required Color heroSoft,
  required Color heroMute,
  required Color wealth,
  required Color wealthSoft,
  required Color wealthMute,
  required Color barPast,
  required Color barFuture,
  required Color navOn,
  required Color navPill,
  required Color lead,
  required Color onLead,
}) =>
    Look._(
      ground: const Color(0xFF0E0F13),
      card: const Color(0xFF181A20),
      ink: const Color(0xFFF2F3F5),
      mute: const Color(0xFFA1A7B3),
      track: const Color(0xFF262A33),
      nav: const Color(0xFF14161B),
      income: const Color(0xFF4ADE80),
      expense: const Color(0xFFF87171),
      warning: const Color(0xFFFBBF24),
      info: const Color(0xFF60A5FA),
      brand: brand,
      onBrand: onBrand,
      brandSoft: brandSoft,
      onBrandSoft: onBrandSoft,
      accent: accent,
      onAccent: onAccent,
      hero: hero,
      heroSoft: heroSoft,
      heroMute: heroMute,
      wealth: wealth,
      wealthSoft: wealthSoft,
      wealthMute: wealthMute,
      barPast: barPast,
      barFuture: barFuture,
      navOn: navOn,
      navPill: navPill,
      lead: lead,
      onLead: onLead,
    );

/// A colour theme ("Finverse Skin"): a name and its light and dark looks.
class Skin {
  const Skin({required this.id, required this.name, required this.feel, required this.free, required this.light, required this.dark});
  final String id, name, feel;

  /// Free users can pick it; the others need Pro.
  final bool free;
  final Look light, dark;
}

/// The colour themes. Lime is the default.
class Skins {
  static final lime = Skin(
    id: 'lime',
    name: 'Midnight & Electric Lime',
    feel: 'Bold and modern. The Finverse signature.',
    free: true,
    // Lime is never used for text on white: in light mode it fills things
    // (the top of Home, the selected tab) and text on it is near-black.
    light: _light(
      brand: const Color(0xFF1B2140), onBrand: const Color(0xFFC6F432), brandSoft: const Color(0xFFEEF8CF), onBrandSoft: const Color(0xFF1B2140),
      accent: const Color(0xFFC6F432), onAccent: const Color(0xFF13170A),
      hero: const Color(0xFF12152B), heroSoft: const Color(0xFF1F2340), heroMute: const Color(0xFFC5CAE3),
      wealth: const Color(0xFF1E2A5C), wealthSoft: const Color(0xFF2A3874), wealthMute: const Color(0xFFCBD3F3),
      barPast: const Color(0xFFC6F432), barFuture: const Color(0xFF2E3354),
      navOn: const Color(0xFF13170A), navPill: const Color(0xFFC6F432), lead: const Color(0xFF84CC16), onLead: const Color(0xFF13170A),
    ),
    dark: _dark(
      brand: const Color(0xFFC6F432), onBrand: const Color(0xFF13170A), brandSoft: const Color(0xFF283114), onBrandSoft: const Color(0xFFE4F8A8),
      accent: const Color(0xFFC6F432), onAccent: const Color(0xFF13170A),
      hero: const Color(0xFF161A2E), heroSoft: const Color(0xFF232842), heroMute: const Color(0xFFB9BFDC),
      wealth: const Color(0xFF18224A), wealthSoft: const Color(0xFF24316A), wealthMute: const Color(0xFFC3CCF0),
      barPast: const Color(0xFFC6F432), barFuture: const Color(0xFF2B3152),
      navOn: const Color(0xFFC6F432), navPill: const Color(0xFF283114), lead: const Color(0xFFA3E635), onLead: const Color(0xFF13170A),
    ),
  );

  static final swiss = Skin(
    id: 'swiss',
    name: 'Swiss Monochrome',
    feel: 'Black, white and nothing extra. Timeless.',
    free: true,
    light: _light(
      brand: const Color(0xFF111111), onBrand: const Color(0xFFFFFFFF), brandSoft: const Color(0xFFEBEBEB), onBrandSoft: const Color(0xFF111111),
      accent: const Color(0xFFE9E9E9), onAccent: const Color(0xFF111111),
      hero: const Color(0xFF111111), heroSoft: const Color(0xFF262626), heroMute: const Color(0xFFCFCFCF),
      wealth: const Color(0xFF2B2B2B), wealthSoft: const Color(0xFF3D3D3D), wealthMute: const Color(0xFFD9D9D9),
      barPast: const Color(0xFFFFFFFF), barFuture: const Color(0xFF3A3A3A),
      navOn: const Color(0xFF111111), navPill: const Color(0xFFE6E6E6), lead: const Color(0xFF111111), onLead: const Color(0xFFFFFFFF),
    ),
    dark: _dark(
      brand: const Color(0xFFF2F2F2), onBrand: const Color(0xFF111111), brandSoft: const Color(0xFF2A2A2D), onBrandSoft: const Color(0xFFF2F2F2),
      accent: const Color(0xFFF2F2F2), onAccent: const Color(0xFF111111),
      hero: const Color(0xFF1C1C1F), heroSoft: const Color(0xFF2C2C30), heroMute: const Color(0xFFBDBDC2),
      wealth: const Color(0xFF222226), wealthSoft: const Color(0xFF333338), wealthMute: const Color(0xFFD0D0D5),
      barPast: const Color(0xFFF2F2F2), barFuture: const Color(0xFF3A3A3F),
      navOn: const Color(0xFFF2F2F2), navPill: const Color(0xFF2C2C30), lead: const Color(0xFFE5E5E5), onLead: const Color(0xFF111111),
    ),
  );

  static final lavender = Skin(
    id: 'lavender',
    name: 'Lavender Cloud',
    feel: 'Soft and calm, easy on the eyes every day.',
    free: false,
    light: _light(
      brand: const Color(0xFF6D5BD0), onBrand: const Color(0xFFFFFFFF), brandSoft: const Color(0xFFECE8FF), onBrandSoft: const Color(0xFF2E2470),
      accent: const Color(0xFFFBCFE8), onAccent: const Color(0xFF4A1035),
      hero: const Color(0xFF5B4B9A), heroSoft: const Color(0xFF4C3E88), heroMute: const Color(0xFFE4DEFF),
      wealth: const Color(0xFF3F3A80), wealthSoft: const Color(0xFF4F4A96), wealthMute: const Color(0xFFDCD8FA),
      barPast: const Color(0xFFD9D0FF), barFuture: const Color(0xFF7566B4),
      navOn: const Color(0xFF4B3BB0), navPill: const Color(0xFFE6E0FF), lead: const Color(0xFF8B7CF0), onLead: const Color(0xFF1E1442),
    ),
    dark: _dark(
      brand: const Color(0xFFB9A8FF), onBrand: const Color(0xFF1E1442), brandSoft: const Color(0xFF2B2450), onBrandSoft: const Color(0xFFE4DEFF),
      accent: const Color(0xFFF9C4E4), onAccent: const Color(0xFF4A1035),
      hero: const Color(0xFF241D45), heroSoft: const Color(0xFF332A5C), heroMute: const Color(0xFFCFC6F5),
      wealth: const Color(0xFF1F1E4A), wealthSoft: const Color(0xFF2C2A62), wealthMute: const Color(0xFFCDC9F5),
      barPast: const Color(0xFFB9A8FF), barFuture: const Color(0xFF3A3266),
      navOn: const Color(0xFFB9A8FF), navPill: const Color(0xFF2B2450), lead: const Color(0xFFB9A8FF), onLead: const Color(0xFF1E1442),
    ),
  );

  static final graphite = Skin(
    id: 'graphite',
    name: 'Graphite & Ice Blue',
    feel: 'Clean, professional, a little futuristic.',
    free: false,
    light: _light(
      brand: const Color(0xFF1E6FA8), onBrand: const Color(0xFFFFFFFF), brandSoft: const Color(0xFFE1F3FC), onBrandSoft: const Color(0xFF0B3550),
      accent: const Color(0xFFA5E4FF), onAccent: const Color(0xFF062433),
      hero: const Color(0xFF23272F), heroSoft: const Color(0xFF323844), heroMute: const Color(0xFFC9D3DE),
      wealth: const Color(0xFF1F3242), wealthSoft: const Color(0xFF2C4458), wealthMute: const Color(0xFFCDE3F2),
      barPast: const Color(0xFFA5E4FF), barFuture: const Color(0xFF3E4552),
      navOn: const Color(0xFF1E6FA8), navPill: const Color(0xFFDDF1FB), lead: const Color(0xFF38A3E0), onLead: const Color(0xFF04202E),
    ),
    dark: _dark(
      brand: const Color(0xFF8FD8FF), onBrand: const Color(0xFF04202E), brandSoft: const Color(0xFF1C2C38), onBrandSoft: const Color(0xFFCDEFFF),
      accent: const Color(0xFFA5E4FF), onAccent: const Color(0xFF062433),
      hero: const Color(0xFF1A1D23), heroSoft: const Color(0xFF272B33), heroMute: const Color(0xFFB8C3CF),
      wealth: const Color(0xFF16242F), wealthSoft: const Color(0xFF213443), wealthMute: const Color(0xFFC3DDEE),
      barPast: const Color(0xFF8FD8FF), barFuture: const Color(0xFF343A45),
      navOn: const Color(0xFF8FD8FF), navPill: const Color(0xFF1C2C38), lead: const Color(0xFF8FD8FF), onLead: const Color(0xFF04202E),
    ),
  );

  static final amethyst = Skin(
    id: 'amethyst',
    name: 'Royal Amethyst',
    feel: 'Rich purple with a touch of gold.',
    free: false,
    light: _light(
      brand: const Color(0xFF6B2FB3), onBrand: const Color(0xFFFFFFFF), brandSoft: const Color(0xFFF1E7FC), onBrandSoft: const Color(0xFF3B1466),
      accent: const Color(0xFFF2C14E), onAccent: const Color(0xFF2B1D00),
      hero: const Color(0xFF3B1466), heroSoft: const Color(0xFF4E1F82), heroMute: const Color(0xFFE3D2F7),
      wealth: const Color(0xFF2E1F5E), wealthSoft: const Color(0xFF3D2B78), wealthMute: const Color(0xFFDAD0F5),
      barPast: const Color(0xFFF2C14E), barFuture: const Color(0xFF5E2D94),
      navOn: const Color(0xFF6B2FB3), navPill: const Color(0xFFEEE1FB), lead: const Color(0xFF8B4FD6), onLead: const Color(0xFFFFFFFF),
    ),
    dark: _dark(
      brand: const Color(0xFFC9A2F5), onBrand: const Color(0xFF2A0E4A), brandSoft: const Color(0xFF2E1A47), onBrandSoft: const Color(0xFFEBDDFC),
      accent: const Color(0xFFF2C14E), onAccent: const Color(0xFF2B1D00),
      hero: const Color(0xFF2A1048), heroSoft: const Color(0xFF3A1A60), heroMute: const Color(0xFFD6C2F0),
      wealth: const Color(0xFF221A4A), wealthSoft: const Color(0xFF302563), wealthMute: const Color(0xFFD2C8F2),
      barPast: const Color(0xFFF2C14E), barFuture: const Color(0xFF3F2366),
      navOn: const Color(0xFFC9A2F5), navPill: const Color(0xFF2E1A47), lead: const Color(0xFFC9A2F5), onLead: const Color(0xFF2A0E4A),
    ),
  );

  static final cyan = Skin(
    id: 'cyan',
    name: 'Obsidian & Cyan',
    feel: 'High-tech and bright, best in dark mode.',
    free: false,
    light: _light(
      brand: const Color(0xFF0E7490), onBrand: const Color(0xFFFFFFFF), brandSoft: const Color(0xFFDDF7FB), onBrandSoft: const Color(0xFF08404F),
      accent: const Color(0xFF22D3EE), onAccent: const Color(0xFF04252B),
      hero: const Color(0xFF0B0D12), heroSoft: const Color(0xFF1A1E27), heroMute: const Color(0xFFBFD5DC),
      wealth: const Color(0xFF0F2A33), wealthSoft: const Color(0xFF183C48), wealthMute: const Color(0xFFC6EEF5),
      barPast: const Color(0xFF22D3EE), barFuture: const Color(0xFF263040),
      navOn: const Color(0xFF0E7490), navPill: const Color(0xFFD6F5FA), lead: const Color(0xFF06B6D4), onLead: const Color(0xFF04252B),
    ),
    dark: _dark(
      brand: const Color(0xFF22D3EE), onBrand: const Color(0xFF04252B), brandSoft: const Color(0xFF11303A), onBrandSoft: const Color(0xFFC8F4FB),
      accent: const Color(0xFF22D3EE), onAccent: const Color(0xFF04252B),
      hero: const Color(0xFF12151C), heroSoft: const Color(0xFF1D222C), heroMute: const Color(0xFFA9C7D0),
      wealth: const Color(0xFF0E2730), wealthSoft: const Color(0xFF173A46), wealthMute: const Color(0xFFBDE8F0),
      barPast: const Color(0xFF22D3EE), barFuture: const Color(0xFF263040),
      navOn: const Color(0xFF22D3EE), navPill: const Color(0xFF11303A), lead: const Color(0xFF22D3EE), onLead: const Color(0xFF04252B),
    ),
  );

  static final cobalt = Skin(
    id: 'cobalt',
    name: 'Cobalt & Butter Yellow',
    feel: 'Cheerful and memorable, still serious about money.',
    free: false,
    light: _light(
      brand: const Color(0xFF1F4FD8), onBrand: const Color(0xFFFFFFFF), brandSoft: const Color(0xFFE3EBFF), onBrandSoft: const Color(0xFF0E2A80),
      accent: const Color(0xFFFFE08A), onAccent: const Color(0xFF2B2200),
      hero: const Color(0xFF1A3FB0), heroSoft: const Color(0xFF2A52C8), heroMute: const Color(0xFFD3DEFF),
      wealth: const Color(0xFF142F7A), wealthSoft: const Color(0xFF1F3F99), wealthMute: const Color(0xFFCFDBFA),
      barPast: const Color(0xFFFFE08A), barFuture: const Color(0xFF3A5FCF),
      navOn: const Color(0xFF1F4FD8), navPill: const Color(0xFFE0E9FF), lead: const Color(0xFF3D6AF2), onLead: const Color(0xFFFFFFFF),
    ),
    dark: _dark(
      brand: const Color(0xFF8FAEFF), onBrand: const Color(0xFF0A1A4A), brandSoft: const Color(0xFF1A2850), onBrandSoft: const Color(0xFFD6E1FF),
      accent: const Color(0xFFFFE08A), onAccent: const Color(0xFF2B2200),
      hero: const Color(0xFF132A6E), heroSoft: const Color(0xFF1D3A8C), heroMute: const Color(0xFFC3D2FF),
      wealth: const Color(0xFF10245E), wealthSoft: const Color(0xFF1B3580), wealthMute: const Color(0xFFC6D4FA),
      barPast: const Color(0xFFFFE08A), barFuture: const Color(0xFF243F8A),
      navOn: const Color(0xFF8FAEFF), navPill: const Color(0xFF1A2850), lead: const Color(0xFF8FAEFF), onLead: const Color(0xFF0A1A4A),
    ),
  );

  /// In the order shown on the Colour themes screen: free ones first.
  static final all = [lime, swiss, lavender, graphite, amethyst, cyan, cobalt];

  static Skin byId(String? id) => all.where((s) => s.id == id).firstOrNull ?? lime;
}

/// The theme to show: [id] if it is free or the user has Pro, else the
/// default.
Skin effectiveSkin(String? id, {required bool pro}) {
  final skin = Skins.byId(id);
  return skin.free || pro ? skin : Skins.lime;
}

/// The theme on screen right now. The app root sets it, so the shared
/// colour names ([AppColors], [Look.sun]) follow the user's choice.
class Palette {
  static Skin skin = Skins.lime;
  static Brightness brightness = Brightness.light;
  static Look get look => brightness == Brightness.dark ? skin.dark : skin.light;
}

/// Block colours for categories and holdings, with text that reads on each.
/// The first follows the theme; the rest are shared.
List<(Color, Color)> get blockColors => [
      (Palette.look.lead, Palette.look.onLead),
      (Look.coral, Look.onCoral),
      (const Color(0xFF2F6FD8), const Color(0xFFFFFFFF)),
      (const Color(0xFFFBBF24), const Color(0xFF2B2000)),
      (const Color(0xFF34D399), const Color(0xFF06281C)),
      (const Color(0xFFA78BFA), const Color(0xFF1E1442)),
      (const Color(0xFFB8462E), const Color(0xFFFFFFFF)),
      (const Color(0xFF94A3B8), const Color(0xFF0F172A)),
    ];

/// Text colour that reads on [background]: near-black on light colours,
/// white on dark ones (the lighter dark-mode greens and reds need black).
Color textOn(Color background) => background.computeLuminance() > 0.2 ? const Color(0xFF14161C) : Colors.white;

/// A figure in the display font.
TextStyle figure(double size, {Color? color, FontWeight weight = FontWeight.w800}) => TextStyle(
      fontFamily: displayFont,
      fontWeight: weight,
      fontSize: size,
      height: 1.08,
      letterSpacing: size >= 30 ? -size / 34 : -0.2,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

ThemeData buildTheme(Brightness brightness, [Skin? skin]) {
  final isDark = brightness == Brightness.dark;
  final theme = skin ?? Palette.skin;
  final look = isDark ? theme.dark : theme.light;
  final seed = ColorScheme.fromSeed(seedColor: look.brand, brightness: brightness);
  final scheme = seed.copyWith(
    primary: look.brand,
    onPrimary: look.onBrand,
    primaryContainer: look.brandSoft,
    onPrimaryContainer: look.onBrandSoft,
    secondaryContainer: look.brandSoft,
    onSecondaryContainer: look.onBrandSoft,
    tertiaryContainer: look.accent,
    onTertiaryContainer: look.onAccent,
    surface: look.ground,
    onSurface: look.ink,
    onSurfaceVariant: look.mute,
    outline: look.mute,
    outlineVariant: look.track,
    surfaceContainerLowest: look.card,
    surfaceContainerLow: look.card,
    surfaceContainer: look.card,
    surfaceContainerHigh: look.card,
    surfaceContainerHighest: look.track,
    error: look.expense,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness, fontFamily: bodyFont, extensions: [look]);
  final text = base.textTheme.apply(bodyColor: look.ink, displayColor: look.ink);
  TextStyle? display(TextStyle? s) => s?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w800, letterSpacing: -0.4);
  final textTheme = text.copyWith(
    displaySmall: display(text.displaySmall),
    headlineLarge: display(text.headlineLarge),
    headlineMedium: display(text.headlineMedium),
    headlineSmall: display(text.headlineSmall),
    titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium: text.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
    bodyMedium: text.bodyMedium?.copyWith(fontSize: 15),
    bodySmall: text.bodySmall?.copyWith(fontSize: 13),
  );
  const pill = StadiumBorder();
  const buttonText = TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w700, fontSize: 15);
  RoundedRectangleBorder rounded(double r) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));

  return base.copyWith(
    textTheme: textTheme,
    scaffoldBackgroundColor: look.ground,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: look.ground,
      foregroundColor: look.ink,
      titleTextStyle: figure(26, color: look.ink),
    ),
    cardTheme: CardThemeData(elevation: 0, margin: EdgeInsets.zero, color: look.card, shape: rounded(22)),
    listTileTheme: ListTileThemeData(
      shape: rounded(22),
      iconColor: look.brand,
      titleTextStyle: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 16),
      subtitleTextStyle: textTheme.bodySmall?.copyWith(color: look.mute),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: look.card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: look.track)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: look.track, width: 1.5)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: scheme.primary, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(64, 48), shape: pill, textStyle: buttonText)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14), minimumSize: const Size(64, 46), shape: pill, textStyle: buttonText, side: BorderSide(color: look.track, width: 2)),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(textStyle: buttonText)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: look.brand,
      foregroundColor: look.onBrand,
      elevation: 2,
      shape: pill,
      extendedTextStyle: buttonText.copyWith(fontSize: 16),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(BorderSide(color: look.track, width: 1.5)),
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? look.hero : look.card),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : look.ink),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w600, fontSize: 14)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      side: BorderSide.none,
      backgroundColor: look.brandSoft,
      selectedColor: look.hero,
      labelStyle: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w600, fontSize: 14, color: look.ink),
      secondaryLabelStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w600, fontSize: 14, color: Colors.white),
      checkmarkColor: Colors.white,
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: ShapeDecoration(color: look.hero, shape: pill),
      labelColor: Colors.white,
      unselectedLabelColor: look.ink,
      labelStyle: buttonText,
      unselectedLabelStyle: buttonText.copyWith(fontWeight: FontWeight.w600),
      splashBorderRadius: BorderRadius.circular(24),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: look.ground,
      modalBackgroundColor: look.ground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: look.card, shape: rounded(28), titleTextStyle: figure(22, color: look.ink)),
    popupMenuTheme: PopupMenuThemeData(color: look.card, shape: rounded(18)),
    dividerTheme: DividerThemeData(color: look.track, thickness: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary, linearTrackColor: look.track),
    sliderTheme: SliderThemeData(
      activeTrackColor: scheme.primary,
      inactiveTrackColor: look.track,
      thumbColor: look.brand,
      overlayColor: look.brand.withValues(alpha: 0.2),
      trackHeight: 10,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 14, elevation: 2),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: rounded(18),
      backgroundColor: isDark ? const Color(0xFFF2F3F5) : const Color(0xFF14161C),
      contentTextStyle: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w600, color: isDark ? const Color(0xFF14161C) : Colors.white),
      // Readable on the snack bar: the dark-text colour on light, the highlight on dark.
      actionTextColor: isDark ? theme.light.brand : look.accent,
    ),
    pageTransitionsTheme: base.pageTransitionsTheme,
  );
}
