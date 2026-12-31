import 'package:flutter/material.dart';

import '../models/timer_models.dart';

/// Semantic palette extension carrying every design token of the app.
///
/// Widgets never hardcode colours: they read [AppPalette] through the theme
/// so light and dark themes stay in sync by construction.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.hairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.focusAccent,
    required this.shortBreakAccent,
    required this.longBreakAccent,
    required this.onAccent,
  });

  /// App background (also the resize-gutter backdrop colour).
  final Color canvas;

  /// Task rail and raised surfaces.
  final Color surface;

  /// Hover fills, active segmented thumbs, input backgrounds.
  final Color surfaceRaised;

  /// 1px structural lines: dividers, ring track, card borders.
  final Color hairline;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  final Color focusAccent;
  final Color shortBreakAccent;
  final Color longBreakAccent;

  /// Foreground (digits, labels, icons) drawn on top of a saturated mode
  /// accent — e.g. the full-bleed Mini Mode surface. Warm white on both
  /// themes so contrast over the accent stays AA in light and dark alike.
  final Color onAccent;

  /// Dark-tuned palette: deep warm charcoal, tuned for long focus sessions.
  static const AppPalette dark = AppPalette(
    canvas: Color(0xFF121011),
    surface: Color(0xFF1A1617),
    surfaceRaised: Color(0xFF221D1F),
    hairline: Color(0xFF2E2729),
    textPrimary: Color(0xFFF5F1F2),
    textSecondary: Color(0xFFA89FA2),
    textMuted: Color(0xFF746B6E),
    focusAccent: Color(0xFFD9534F),
    shortBreakAccent: Color(0xFF47B0A8),
    longBreakAccent: Color(0xFF5590CF),
    onAccent: Color(0xFFF5F1F2),
  );

  /// Light-tuned palette: warm paper neutrals, slightly deepened accents.
  static const AppPalette light = AppPalette(
    canvas: Color(0xFFFAF8F7),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFF2EEEC),
    hairline: Color(0xFFE2DCDA),
    textPrimary: Color(0xFF1C1819),
    textSecondary: Color(0xFF645C5E),
    textMuted: Color(0xFF948B8E),
    focusAccent: Color(0xFFC94A4A),
    shortBreakAccent: Color(0xFF3A8E89),
    longBreakAccent: Color(0xFF3E73AB),
    onAccent: Color(0xFFFFFBFA),
  );

  /// The mode accent for [phase] inside this palette.
  Color accentFor(TimerPhase phase) {
    switch (phase) {
      case TimerPhase.pomodoro:
        return focusAccent;
      case TimerPhase.shortBreak:
        return shortBreakAccent;
      case TimerPhase.longBreak:
        return longBreakAccent;
    }
  }

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceRaised,
    Color? hairline,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? focusAccent,
    Color? shortBreakAccent,
    Color? longBreakAccent,
    Color? onAccent,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      hairline: hairline ?? this.hairline,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      focusAccent: focusAccent ?? this.focusAccent,
      shortBreakAccent: shortBreakAccent ?? this.shortBreakAccent,
      longBreakAccent: longBreakAccent ?? this.longBreakAccent,
      onAccent: onAccent ?? this.onAccent,
    );
  }

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) {
      return this;
    }
    if (t <= 0) {
      return this;
    }
    if (t >= 1) {
      return other;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      hairline: mix(hairline, other.hairline),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      focusAccent: mix(focusAccent, other.focusAccent),
      shortBreakAccent: mix(shortBreakAccent, other.shortBreakAccent),
      longBreakAccent: mix(longBreakAccent, other.longBreakAccent),
      onAccent: mix(onAccent, other.onAccent),
    );
  }
}

/// Convenience accessor: `context.palette`.
extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

/// Central theme tokens and `ThemeData` factories for the app.
///
/// Every colour used across screens and widgets comes from [AppPalette] so
/// light and dark themes stay in sync by construction.
class AppTheme {
  const AppTheme._();

  /// Primary accent used for focus/pomodoro moments.
  static const Color brandCrimson = Color(0xFFC94A4A);

  /// Accent for short breaks.
  static const Color breakTeal = Color(0xFF4C9195);

  /// Accent for long breaks.
  static const Color longBreakBlue = Color(0xFF457CA3);

  /// Accent for positive/confirm actions.
  static const Color actionGreen = Color(0xFF4CAF50);

  /// Background used for text inputs in the light theme.
  static const Color lightInputBg = Color(0xFFF2EEEC);

  /// Corner radius for cards and modal surfaces (subtle desktop rounding).
  static const double cardRadius = 10.0;

  /// Corner radius for buttons, inputs, chips, and other controls.
  static const double controlRadius = 6.0;

  // P2 motion tokens: crisp ease-out desktop motion (Linear/Raycast feel) —
  // restrained deceleration, no overshoot bounce. Every animated widget
  // collapses these to Duration.zero under MediaQuery.disableAnimations.

  /// Press/hover feedback on controls.
  static const Duration kFastMotion = Duration(milliseconds: 90);

  /// Per-digit rolling transitions on the timer display.
  static const Duration kDigitMotion = Duration(milliseconds: 180);

  /// Sliding mode-switcher pill and ring arc easing.
  static const Duration kStandardMotion = Duration(milliseconds: 220);

  /// Accent palette cross-fade on phase switch.
  static const Duration kAccentMotion = Duration(milliseconds: 280);

  /// Crisp ease-out curve shared by all P2 motion (no overshoot).
  static const Cubic kMotionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  /// System UI font stack (no bundled fonts): variable Segoe on Windows,
  /// falling back to SF Pro Text on macOS and Roboto on other platforms.
  static const String fontFamily = 'Segoe UI';
  static const List<String> fontFamilyFallback = <String>[
    'Segoe UI Variable Display',
    'SF Pro Text',
    'Roboto',
  ];

  static ThemeData light() => _build(AppPalette.light, Brightness.light);

  static ThemeData dark() => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    final ColorScheme colorScheme =
        ColorScheme.fromSeed(
          seedColor: palette.focusAccent,
          brightness: brightness,
        ).copyWith(
          primary: palette.focusAccent,
          secondary: palette.shortBreakAccent,
          tertiary: palette.longBreakAccent,
          surface: palette.surface,
          onSurface: palette.textPrimary,
          onSurfaceVariant: palette.textSecondary,
          outline: palette.hairline,
          outlineVariant: palette.hairline,
        );

    final TextTheme textTheme =
        const TextTheme(
          displayLarge: TextStyle(
            fontSize: 96,
            fontWeight: FontWeight.w300,
            letterSpacing: -2.5,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
          ),
          displayMedium: TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w400,
            letterSpacing: -1.5,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
          ),
          headlineSmall: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
          bodyMedium: TextStyle(fontSize: 15, height: 1.4),
          bodySmall: TextStyle(fontSize: 13, height: 1.4),
          labelSmall: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
          ),
        ).apply(
          bodyColor: palette.textPrimary,
          displayColor: palette.textPrimary,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      textTheme: textTheme,
      dividerColor: palette.hairline,
      dividerTheme: DividerThemeData(
        color: palette.hairline,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceRaised,
        hintStyle: TextStyle(color: palette.textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: palette.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: palette.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: palette.focusAccent),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surfaceRaised,
        side: BorderSide(color: palette.hairline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll<RoundedRectangleBorder>(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
          ),
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[palette],
    );
  }
}