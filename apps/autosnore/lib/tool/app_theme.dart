import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: brightness,
        statusBarIconBrightness: brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: sys(17, FontWeight.w600, color: c.ink),
      iconTheme: IconThemeData(color: c.ink),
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

/// True when the platform asks for reduced motion.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;
