import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';

/// daycount design tokens (design/ui/tokens.md, Codex redesign 2026-12-08).
/// Paper: a desk calendar and stationery; printed numerals, ink colours.
@immutable
class DsColors extends ThemeExtension<DsColors> {
  const DsColors({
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

  static const light = DsColors(
    bg: Color(0xFFF6F0E5),
    paper: Color(0xFFFFFBF1),
    ink: Color(0xFF322E2B),
    muted: Color(0xFF74695F),
    accent: Color(0xFFAD393B),
    onAccent: Color(0xFFFFFFFF),
    soft: Color(0xFFF2DAD3),
    line: Color(0xFFDFD4C4),
    danger: Color(0xFFB3412E),
  );

  static const dark = DsColors(
    bg: Color(0xFF272420),
    paper: Color(0xFF34302A),
    ink: Color(0xFFFAF1DF),
    muted: Color(0xFFC2B6A4),
    accent: Color(0xFFF08E87),
    onAccent: Color(0xFF272420),
    soft: Color(0xFF513632),
    line: Color(0xFF554A40),
    danger: Color(0xFFF0A08F),
  );

  static DsColors of(BuildContext context) =>
      Theme.of(context).extension<DsColors>() ?? light;

  @override
  DsColors copyWith({Color? bg}) => this;

  @override
  DsColors lerp(ThemeExtension<DsColors>? other, double t) =>
      other is DsColors && t > .5 ? other : this;
}

/// The three radii.
class DsRadius {
  static const double control = 4;
  static const double card = 12;
  static const double sheet = 20;
}

const kTabular = <FontFeature>[FontFeature.tabularFigures()];

/// Display face (Young Serif). Young Serif ships a single Regular cut, so every display style renders at
/// 400 — asking for 700 would make the engine smear a synthetic bold.
TextStyle display(double size, FontWeight weight, {double? height, Color? color, bool tabular = false}) =>
    TextStyle(
      fontFamily: 'Young Serif',
      fontSize: size,
      height: height == null ? null : height / size,
      fontWeight: FontWeight.w400,
      fontFeatures: tabular ? kTabular : null,
      color: color,
      // Chinese falls back to the system face (PingFang / Noto).
      fontFamilyFallback: const ['PingFang SC', 'Noto Sans CJK SC'],
    );

TextStyle sys(double size, FontWeight weight, {double? height, Color? color, bool tabular = false}) =>
    TextStyle(
      fontSize: size,
      height: height == null ? null : height / size,
      fontWeight: weight,
      fontFeatures: tabular ? kTabular : null,
      letterSpacing: sfTracking(size),
      color: color,
    );

/// Apple's SF Pro Text tracking table (points). UIKit applies it to the
/// system font on its own; Flutter's text engine does not, so without it
/// body text sets visibly looser than the design.
double sfTracking(double size) {
  if (defaultTargetPlatform != TargetPlatform.iOS &&
      defaultTargetPlatform != TargetPlatform.macOS) {
    return 0;
  }
  if (size >= 20) return 0;
  const table = {
    10: .12, 11: .07, 12: 0.0, 13: -.08, 14: -.15, 15: -.24,
    16: -.31, 17: -.43, 18: -.44, 19: -.45,
  };
  return table[size.round()] ?? 0;
}

/// Monospaced, tabular day numerals (SF Mono's stand-in Menlo on iOS,
/// the platform monospace elsewhere) — the list and widget counts.
TextStyle mono(double size, {FontWeight weight = FontWeight.w400, double? height, Color? color}) => TextStyle(
      fontFamily: 'Menlo',
      fontFamilyFallback: const ['monospace', 'Courier'],
      fontSize: size,
      height: height == null ? null : height / size,
      fontWeight: weight,
      fontFeatures: kTabular,
      color: color,
    );

/// Emoji are user content: always the colour emoji face, never the text
/// glyph a Latin font may carry (✈ renders monochrome otherwise).
TextStyle emojiStyle(double size) => TextStyle(
      fontSize: size,
      fontFamily: 'Apple Color Emoji',
      fontFamilyFallback: const ['Noto Color Emoji'],
    );

/// Type scale from tokens.md.
class DsText {
  static TextStyle page(DsColors c) => display(34, FontWeight.w700, height: 38, color: c.ink);
  static TextStyle section(DsColors c) => display(22, FontWeight.w700, height: 30, color: c.ink);
  static TextStyle item(DsColors c) => display(18, FontWeight.w700, height: 25, color: c.ink);
  static TextStyle body(DsColors c) => sys(16, FontWeight.w400, height: 22, color: c.ink);
  static TextStyle action(Color color) => sys(17, FontWeight.w600, height: 24, color: color);
  static TextStyle small(DsColors c, {FontWeight w = FontWeight.w400}) =>
      sys(13, w, height: 20, color: c.muted);
  static TextStyle caption(DsColors c) => sys(11, FontWeight.w400, height: 17, color: c.muted);
  static TextStyle readout(DsColors c) =>
      display(76, FontWeight.w700, height: 84, color: c.ink, tabular: true);
}
