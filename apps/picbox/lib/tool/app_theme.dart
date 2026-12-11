import 'dart:math' as math;
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'ui/ds_tokens.dart';

/// App theme built from the 2026-12 design tokens (ui/ds_tokens.dart). Every
/// Material widget that still appears (app bars, cards, buttons, chips,
/// fields, sheets, dialogs, sliders, snackbars) picks up the same paper, ink,
/// accent, radii and type, so screens not rebuilt by hand still match.
ThemeData buildAppTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? DsColors.dark : DsColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    primaryContainer: c.soft,
    onPrimaryContainer: c.ink,
    secondary: c.accent,
    onSecondary: c.onAccent,
    secondaryContainer: c.soft,
    onSecondaryContainer: c.ink,
    tertiary: c.accent,
    onTertiary: c.onAccent,
    tertiaryContainer: c.soft,
    onTertiaryContainer: c.ink,
    error: c.danger,
    onError: c.paper,
    errorContainer: c.soft,
    onErrorContainer: c.danger,
    surface: c.bg,
    onSurface: c.ink,
    surfaceContainerLowest: c.paper,
    surfaceContainerLow: c.paper,
    surfaceContainer: c.paper,
    surfaceContainerHigh: c.paper,
    surfaceContainerHighest: c.soft,
    onSurfaceVariant: c.muted,
    outline: c.line,
    outlineVariant: c.line,
    surfaceTint: Colors.transparent,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    splashFactory: NoSplash.splashFactory,
    extensions: [c],
  );
  RoundedRectangleBorder shape(double r, [BorderSide side = BorderSide.none]) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r), side: side);
  final t = base.textTheme;
  final text = t.copyWith(
    displayLarge: display(48, FontWeight.w700, color: c.ink),
    displayMedium: display(40, FontWeight.w700, color: c.ink),
    displaySmall: display(34, FontWeight.w700, color: c.ink),
    headlineLarge: display(30, FontWeight.w700, color: c.ink),
    headlineMedium: display(26, FontWeight.w700, color: c.ink),
    headlineSmall: display(22, FontWeight.w700, color: c.ink),
    titleLarge: display(20, FontWeight.w600, color: c.ink),
    titleMedium: sys(16, FontWeight.w600, color: c.ink),
    titleSmall: sys(14, FontWeight.w600, color: c.ink),
    bodyLarge: sys(16, FontWeight.w400, color: c.ink),
    bodyMedium: sys(14, FontWeight.w400, color: c.ink),
    bodySmall: sys(12, FontWeight.w400, color: c.muted),
    labelLarge: sys(15, FontWeight.w600, color: c.ink),
    labelMedium: sys(12, FontWeight.w500, color: c.muted),
    labelSmall: sys(11, FontWeight.w500, color: c.muted),
  );
  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: sys(17, FontWeight.w600, color: c.ink),
      iconTheme: IconThemeData(color: c.ink),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    cardTheme: CardThemeData(
      color: c.paper,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: shape(DsRadius.card, BorderSide(color: c.line)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        disabledBackgroundColor: c.line,
        minimumSize: const Size(64, 52),
        textStyle: DsText.action(c.onAccent),
        shape: shape(DsRadius.control),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: c.paper,
        foregroundColor: c.ink,
        minimumSize: const Size(64, 52),
        side: BorderSide(color: c.line),
        textStyle: DsText.action(c.ink),
        shape: shape(DsRadius.control),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.paper,
        foregroundColor: c.ink,
        elevation: 0,
        minimumSize: const Size(64, 52),
        side: BorderSide(color: c.line),
        shape: shape(DsRadius.control),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: c.accent, textStyle: sys(15, FontWeight.w600), minimumSize: const Size(44, 44)),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: c.ink)),
    chipTheme: ChipThemeData(
      backgroundColor: c.paper,
      selectedColor: c.soft,
      side: BorderSide(color: c.line),
      shape: shape(DsRadius.control),
      labelStyle: sys(14, FontWeight.w500, color: c.ink),
      secondaryLabelStyle: sys(14, FontWeight.w600, color: c.accent),
      checkmarkColor: c.accent,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.soft : c.paper),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.accent : c.ink),
        side: WidgetStateProperty.resolveWith(
            (s) => BorderSide(color: s.contains(WidgetState.selected) ? c.accent : c.line)),
        shape: WidgetStatePropertyAll(shape(DsRadius.control)),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.ink,
      textColor: c.ink,
      titleTextStyle: sys(16, FontWeight.w600, color: c.ink),
      subtitleTextStyle: sys(13, FontWeight.w400, color: c.muted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.paper,
      labelStyle: sys(13, FontWeight.w500, color: c.muted),
      hintStyle: sys(15, FontWeight.w400, color: c.muted),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(DsRadius.control), borderSide: BorderSide(color: c.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(DsRadius.control), borderSide: BorderSide(color: c.accent, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(DsRadius.control), borderSide: BorderSide(color: c.danger, width: 2)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(DsRadius.control), borderSide: BorderSide(color: c.danger, width: 2)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(DsRadius.control)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.bg,
      indicatorColor: c.soft,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStatePropertyAll(sys(12, FontWeight.w500, color: c.ink)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.paper,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(DsRadius.sheet))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.paper,
      surfaceTintColor: Colors.transparent,
      shape: shape(DsRadius.card),
      titleTextStyle: sys(18, FontWeight.w600, color: c.ink),
      contentTextStyle: DsText.body(c),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.dark ? c.soft : c.ink,
      contentTextStyle: sys(14, FontWeight.w500, color: Colors.white),
      actionTextColor: brightness == Brightness.dark ? c.accent : c.soft,
      shape: shape(DsRadius.control),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.accent,
      inactiveTrackColor: c.line,
      thumbColor: c.accent,
      trackHeight: 4,
      overlayColor: c.accent.withValues(alpha: .12),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(c.paper),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.accent : c.line),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.accent : Colors.transparent),
      side: BorderSide(color: c.muted, width: 1.5),
      shape: shape(DsRadius.control / 2 + 1),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent, linearTrackColor: c.line, circularTrackColor: c.line),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
  );
}

/// Accent colours for the six tools — one "toolbox" set: lime leads, with
/// orange, blue-grey and violet as the secondaries, all at a matched
/// saturation so the board reads as one family rather than six random
/// Material primaries. Each sits on cream and charcoal alike.
class ToolColors {
  // 2026-12 redesign: one moss accent for every tool (the grid, not
  // colour, tells the tools apart).
  static const compress = Color(0xFF4D6F23);
  static const resize = Color(0xFF4D6F23);
  static const convert = Color(0xFF4D6F23);
  static const crop = Color(0xFF4D6F23);
  static const metadata = Color(0xFF4D6F23);
  static const watermark = Color(0xFF4D6F23);

  /// Charcoal ink used on the lighter accents (lime / orange / amber) where
  /// white would only reach ~2.5:1.
  static const ink = Color(0xFF1B1D17);
}

/// WCAG 2.x contrast ratio between two opaque colours (1..21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Foreground for text/icons sitting on a tool accent [bg]: whichever of
/// white and [ToolColors.ink] contrasts more. Use this everywhere a tool
/// colour is painted as a solid background, instead of hard-coding white.
Color onToolColor(Color bg) =>
    contrastRatio(ToolColors.ink, bg) >= contrastRatio(Colors.white, bg) ? ToolColors.ink : Colors.white;

/// A tool accent usable as a solid control background: returns [c] itself
/// when [onToolColor] already reaches AA (4.5:1) on it, otherwise the
/// nearest darker tone on which white does. Pair with `onToolColor(result)`.
Color toolFillColor(Color c) {
  if (contrastRatio(onToolColor(c), c) >= 4.5) return c;
  for (var t = 0.1; t < 1.0; t += 0.1) {
    final d = Color.lerp(c, Colors.black, t)!;
    if (contrastRatio(Colors.white, d) >= 4.5) return d;
  }
  return Colors.black;
}

/// Deep version of a tool accent for large tinted surfaces (summary card):
/// white text — and its 85 % dimmed variant — reaches AA on every one of
/// the six colours at this depth (0.35 left the dimmed amber at 4.2:1).
Color toolDeepColor(Color c) => Color.lerp(c, Colors.black, 0.4)!;

/// Standard motion durations (PIPELINE #10: 150–300 ms, standard easing).
abstract final class Motion {
  static const fast = Duration(milliseconds: 160);
  static const normal = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 420);
  static const count = Duration(milliseconds: 900);

  /// Zero when the OS asks for reduced motion, else [d].
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}
