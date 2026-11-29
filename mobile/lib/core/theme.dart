import 'package:material_ui/material_ui.dart';

/// Meaning colours. Dark enough for text on white, light enough on dark.
class AppColors {
  static const brand = Color(0xFF0B7A68);
  static const income = Color(0xFF0C9670);
  static const expense = Color(0xFFDB4A31);
  static const warning = Color(0xFFC77C00);
  static const info = Color(0xFF2F6FD0);
}

/// Big numbers and screen titles.
const displayFont = 'BricolageGrotesque';
const bodyFont = 'Figtree';

/// The big, solid blocks of the design: each screen has one, and yellow
/// marks what needs attention. Same names in light and dark.
class Look {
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
    required this.inboxBg,
    required this.inboxFg,
    required this.barPast,
    required this.barFuture,
  });

  final Color ground, card, ink, mute, track, hero, heroSoft, heroMute, wealth, wealthSoft, wealthMute, nav, navOn, inboxBg, inboxFg, barPast, barFuture;

  static const sun = Color(0xFFFFD166);
  static const onSun = Color(0xFF2B2000);
  static const coral = Color(0xFFFF9C87);
  static const onCoral = Color(0xFF3A0F06);
  static const blue = Color(0xFF1F4FA3);

  static const light = Look._(
    ground: Color(0xFFEAF2EE),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF0B2624),
    mute: Color(0xFF4D6662),
    track: Color(0xFFDDE9E4),
    hero: Color(0xFF0B4F49),
    heroSoft: Color(0xFF126159),
    heroMute: Color(0xFFC6E6DC),
    wealth: Color(0xFF17407F),
    wealthSoft: Color(0xFF2659A8),
    wealthMute: Color(0xFFC9DAF5),
    nav: Color(0xFFFFFFFF),
    navOn: Color(0xFF0B5B54),
    inboxBg: Color(0xFF0B4F49),
    inboxFg: Color(0xFFFFFFFF),
    barPast: Color(0xFF8FE0C4),
    barFuture: Color(0xFF2B766D),
  );

  static const dark = Look._(
    ground: Color(0xFF071A1C),
    card: Color(0xFF10292B),
    ink: Color(0xFFEAF5F1),
    mute: Color(0xFF9DBDB5),
    track: Color(0xFF1C3C3D),
    hero: Color(0xFF0C3A38),
    heroSoft: Color(0xFF145350),
    heroMute: Color(0xFFB9DDD3),
    wealth: Color(0xFF12305F),
    wealthSoft: Color(0xFF1F4785),
    wealthMute: Color(0xFFBCD0F0),
    nav: Color(0xFF0C2224),
    navOn: Color(0xFF7FE3C3),
    inboxBg: Color(0xFF7FE3C3),
    inboxFg: Color(0xFF06201E),
    barPast: Color(0xFF7FD9BB),
    barFuture: Color(0xFF23605B),
  );

  static Look of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Block colours for categories and holdings, with text that reads on each.
const blockColors = [
  (Color(0xFF0B7A68), Color(0xFFFFFFFF)),
  (Color(0xFFFF9C87), Color(0xFF3A0F06)),
  (Color(0xFF2F66C4), Color(0xFFFFFFFF)),
  (Color(0xFFFFD166), Color(0xFF2B2000)),
  (Color(0xFFBFDDD1), Color(0xFF0B2624)),
  (Color(0xFF9FC3F5), Color(0xFF0B2624)),
  (Color(0xFFB8462E), Color(0xFFFFFFFF)),
  (Color(0xFF7A8F8A), Color(0xFF071A1C)),
];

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

ThemeData buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final look = isDark ? Look.dark : Look.light;
  final seed = ColorScheme.fromSeed(seedColor: AppColors.brand, brightness: brightness);
  final scheme = seed.copyWith(
    primary: isDark ? const Color(0xFF7FE3C3) : AppColors.brand,
    onPrimary: isDark ? const Color(0xFF06201E) : Colors.white,
    primaryContainer: isDark ? const Color(0xFF145350) : const Color(0xFFCFE8DF),
    onPrimaryContainer: isDark ? const Color(0xFFDDF0EA) : const Color(0xFF0B2624),
    secondaryContainer: isDark ? const Color(0xFF1D4643) : const Color(0xFFD5E7E0),
    onSecondaryContainer: look.ink,
    tertiaryContainer: Look.sun,
    onTertiaryContainer: Look.onSun,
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
    error: isDark ? const Color(0xFFFF8F7A) : const Color(0xFFB8321C),
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness, fontFamily: bodyFont);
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
      iconColor: isDark ? const Color(0xFF7FE3C3) : AppColors.brand,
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
      backgroundColor: Look.sun,
      foregroundColor: Look.onSun,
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
      backgroundColor: isDark ? const Color(0xFF1C3C3D) : const Color(0xFFE3EEEA),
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
      thumbColor: Look.sun,
      overlayColor: Look.sun.withValues(alpha: 0.25),
      trackHeight: 10,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 14, elevation: 2),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: rounded(18),
      backgroundColor: isDark ? const Color(0xFFEAF5F1) : const Color(0xFF0B2624),
      contentTextStyle: TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w600, color: isDark ? const Color(0xFF0B2624) : Colors.white),
      actionTextColor: isDark ? AppColors.brand : Look.sun,
    ),
    pageTransitionsTheme: base.pageTransitionsTheme,
  );
}
