import 'package:flutter/material.dart';

import '../../core/l10n.dart';

/// Remcard design tokens (design/ui/tokens.md, Codex redesign 2026-12-08).
/// Soft Tactile: warm paper, green-grey dark surfaces, calm teal accent that
/// stays under 10 % of a screen. Exactly three radii: 10 / 20 / 28.
@immutable
class RcColors extends ThemeExtension<RcColors> {
  const RcColors({
    required this.bg,
    required this.paper,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.soft,
    required this.line,
    required this.danger,
  });

  final Color bg, paper, ink, muted, accent, onAccent, soft, line, danger;

  static const light = RcColors(
    bg: Color(0xFFF6F4ED),
    paper: Color(0xFFFFFEF9),
    ink: Color(0xFF203A34),
    muted: Color(0xFF65736C),
    accent: Color(0xFF007C70),
    onAccent: Color(0xFFFFFFFF),
    soft: Color(0xFFE1EEE6),
    line: Color(0xFFD9DFD5),
    danger: Color(0xFFB3412E),
  );

  static const dark = RcColors(
    bg: Color(0xFF152621),
    paper: Color(0xFF223A32),
    ink: Color(0xFFF2F3E8),
    muted: Color(0xFFADBCB1),
    accent: Color(0xFF74CDBA),
    onAccent: Color(0xFF152621),
    soft: Color(0xFF294B40),
    line: Color(0xFF3F594D),
    danger: Color(0xFFF0A08F),
  );

  static RcColors of(BuildContext context) =>
      Theme.of(context).extension<RcColors>() ?? light;

  @override
  RcColors copyWith({Color? bg}) => this;

  @override
  RcColors lerp(ThemeExtension<RcColors>? other, double t) =>
      other is RcColors && t > .5 ? other : this;
}

/// The three radii.
class RcRadius {
  static const double control = 10;
  static const double card = 20;
  static const double sheet = 28;
}

const kTabular = <FontFeature>[FontFeature.tabularFigures()];

/// Nunito is a variable font: weight goes through the `wght` axis as well as
/// [FontWeight] so every platform renderer picks the same instance.
TextStyle nunito(double size, FontWeight weight, {double? height, Color? color, bool tabular = false}) =>
    TextStyle(
      fontFamily: 'Nunito',
      fontSize: size,
      height: height == null ? null : height / size,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      fontFeatures: tabular ? kTabular : null,
      color: color,
      // CJK falls back to the system face for the app language.
      fontFamilyFallback: cjkFontFallback,
    );

TextStyle sys(double size, FontWeight weight, {double? height, Color? color, bool tabular = false}) =>
    TextStyle(
      fontSize: size,
      height: height == null ? null : height / size,
      fontWeight: weight,
      fontFeatures: tabular ? kTabular : null,
      color: color,
    );

/// Type scale from tokens.md.
class RcText {
  static TextStyle page(RcColors c) => nunito(34, FontWeight.w700, height: 38, color: c.ink);
  static TextStyle section(RcColors c) => nunito(22, FontWeight.w700, height: 30, color: c.ink);
  static TextStyle item(RcColors c) => nunito(18, FontWeight.w700, height: 25, color: c.ink);
  static TextStyle body(RcColors c) => sys(16, FontWeight.w400, height: 22, color: c.ink);
  static TextStyle action(Color color) => sys(17, FontWeight.w600, height: 24, color: color);
  static TextStyle small(RcColors c, {FontWeight w = FontWeight.w400}) =>
      sys(13, w, height: 20, color: c.muted);
  static TextStyle caption(RcColors c) => sys(11, FontWeight.w400, height: 17, color: c.muted);
  static TextStyle readout(RcColors c) =>
      nunito(76, FontWeight.w700, height: 84, color: c.ink, tabular: true);
}
