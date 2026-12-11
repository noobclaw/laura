import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../../core/l10n.dart';

/// photolift design tokens (design/ui/tokens.md, Codex redesign 2026-12-08).
/// Print-lab darkroom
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
    bg: Color(0xFFF3F0EC),
    paper: Color(0xFFFCFAF7),
    ink: Color(0xFF332D30),
    muted: Color(0xFF7A7077),
    accent: Color(0xFFB8265B),
    onAccent: Color(0xFFFFFFFF),
    soft: Color(0xFFF2E2E9),
    line: Color(0xFFDFD5DA),
    danger: Color(0xFFB3412E),
  );

  static const dark = DsColors(
    bg: Color(0xFF282426),
    paper: Color(0xFF373033),
    ink: Color(0xFFF4EEF1),
    muted: Color(0xFFC3B4BD),
    accent: Color(0xFFF2A0BC),
    onAccent: Color(0xFF282426),
    soft: Color(0xFF503744),
    line: Color(0xFF604852),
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
  static const double control = 6;
  static const double card = 14;
  static const double sheet = 28;
}

const kTabular = <FontFeature>[FontFeature.tabularFigures()];

/// Display face (Syne). Variable fonts take the weight on the `wght`
/// axis too, so every renderer picks the same instance.
TextStyle display(double size, FontWeight weight, {double? height, Color? color, bool tabular = false}) =>
    TextStyle(
      fontFamily: 'Syne',
      fontSize: size,
      height: height == null ? null : height / size,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      fontFeatures: tabular ? kTabular : null,
      color: color,
      // CJK falls back to the system face, picked for the UI language so
      // Japanese and Traditional Chinese do not get Simplified glyph shapes.
      fontFamilyFallback: _cjkFallback(),
    );

List<String> _cjkFallback() => switch (AppLanguage.effectiveCode) {
      'ja' => const ['Hiragino Sans', 'Noto Sans CJK JP'],
      'zht' => const ['PingFang TC', 'Noto Sans CJK TC'],
      'ko' => const ['Apple SD Gothic Neo', 'Noto Sans CJK KR'],
      _ => const ['PingFang SC', 'Noto Sans CJK SC'],
    };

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
