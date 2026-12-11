import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'ui/ds_tokens.dart';

/// Orbit theme built from the night-sky instrument tokens (ui/ds_tokens.dart).
/// Material widgets that still appear (dialogs, sliders, date pickers,
/// snackbars) pick up the same paper, ink and cobalt accent.
ThemeData buildAppTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? DsColors.dark : DsColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.accent,
    onSecondary: c.onAccent,
    error: c.danger,
    onError: c.paper,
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
    primaryContainer: c.soft,
    onPrimaryContainer: c.ink,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    splashFactory: NoSplash.splashFactory,
    extensions: [c],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DsRadius.card)),
      titleTextStyle: DsText.item(c),
      contentTextStyle: DsText.body(c),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.paper,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(DsRadius.sheet)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.dark ? c.soft : c.ink,
      contentTextStyle: sys(14, FontWeight.w500, color: Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DsRadius.control),
      ),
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
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : c.line),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: c.accent),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DsRadius.control)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent, linearTrackColor: c.line),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
  );
}

// Older screens still name these; they now resolve to the 2026-12 palette.
const Color kOrbitCyan = Color(0xFF285DD1);
const Color kSignalAmber = Color(0xFF285DD1);
const Color kDeepSpace = Color(0xFF17212C);
const Color kEclipseViolet = Color(0xFF637086);
