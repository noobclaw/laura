import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'json_file_store.dart';

/// Minimal, factory-friendly localization. Factory rule 7: every app ships
/// the ten store languages — en (source), zh-Hans, zh-Hant, ja, ko, de, fr,
/// es, pt-BR, it.
///
/// Every user-visible string is declared inline at its use site:
///
///     Text(tr(zh: '新建', en: 'New', zht: '新增', ja: '新規', ...))
///
/// No codegen, no key files. `required` makes the analyzer enforce that zh
/// and en exist; the other eight fall back (zht → zh, the rest → en) so a
/// missing translation never shows an empty label. Do NOT wrap logs, JSON
/// keys, or file names — user-visible text only.
String tr({
  required String zh,
  required String en,
  String? zht,
  String? ja,
  String? ko,
  String? de,
  String? fr,
  String? es,
  String? pt,
  String? it,
}) {
  switch (AppLanguage.effectiveCode) {
    case 'zh':
      return zh;
    case 'zht':
      return zht ?? zh;
    case 'ja':
      return ja ?? en;
    case 'ko':
      return ko ?? en;
    case 'de':
      return de ?? en;
    case 'fr':
      return fr ?? en;
    case 'es':
      return es ?? en;
    case 'pt':
      return pt ?? en;
    case 'it':
      return it ?? en;
    default:
      return en;
  }
}

/// True when the effective language is Chinese (either script) — for
/// occasional per-locale layout/format decisions beyond plain strings.
bool get isZhLocale {
  final c = AppLanguage.effectiveCode;
  return c == 'zh' || c == 'zht';
}

/// A decimal number with [digits] fraction digits in the current language's
/// notation: `1.25` in en/zh/ja/ko, `1,25` in de/fr/es/pt/it.
String fmtDecimal(double v, int digits) {
  final s = v.toStringAsFixed(digits);
  return const {'de', 'fr', 'es', 'pt', 'it'}.contains(AppLanguage.effectiveCode)
      ? s.replaceAll('.', ',')
      : s;
}

/// System CJK faces behind a Latin display font, picked by the app language
/// so Traditional Chinese, Japanese and Korean get their own glyph forms
/// rather than the Simplified Chinese shapes of PingFang SC.
List<String> get cjkFontFallback => switch (AppLanguage.effectiveCode) {
      'zht' => const ['PingFang TC', 'Noto Sans CJK TC'],
      'ja' => const ['Hiragino Sans', 'Noto Sans CJK JP'],
      'ko' => const ['Apple SD Gothic Neo', 'Noto Sans CJK KR'],
      _ => const ['PingFang SC', 'Noto Sans CJK SC'],
    };

/// The user's language choice, persisted on device. `null` = follow the
/// system (the default). Changing it rebuilds the whole app (see main.dart),
/// so every `tr()` call and every Material widget picks it up at once.
///
/// Added 2026-09-02 on the user's request: a Chinese owner testing an
/// English-system iPhone (and vice versa) needs to flip the language
/// without changing the phone.
class AppLanguage {
  AppLanguage._();

  /// Choices offered in Settings, in display order. Every one of them is
  /// carried by every `tr()` call of the app.
  static const List<String> choices = [
    'en', 'zh', 'zht', 'ja', 'ko', 'de', 'fr', 'es', 'pt', 'it',
  ];

  /// Locales handed to MaterialApp so Material widgets localise too.
  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    Locale('ja'),
    Locale('ko'),
    Locale('de'),
    Locale('fr'),
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('it'),
  ];

  static final ValueNotifier<String?> override = ValueNotifier<String?>(null);
  static final JsonFileStore _file = JsonFileStore('language.json');
  static bool _loaded = false;

  /// Read the saved choice. Call once before `runApp`; safe to call again.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = await _file.read();
      final code = raw?['code'];
      if (code is String && choices.contains(code)) override.value = code;
    } catch (e) {
      debugPrint('language load skipped: $e');
    }
  }

  static Future<void> set(String? code) async {
    override.value = code;
    _file.write({'code': code});
  }

  /// The Locale to hand MaterialApp, or null to follow the system.
  static Locale? get locale {
    final c = override.value;
    return c == null ? null : _localeFor(c);
  }

  /// The supported locale matching [effectiveCode] (English when the system
  /// language is not one of ours). Used as MaterialApp's resolution so a
  /// zh_TW device without a script subtag still gets Traditional Chinese
  /// Material strings.
  static Locale get resolvedLocale => _localeFor(effectiveCode);

  static Locale _localeFor(String code) => switch (code) {
        'zh' => const Locale('zh'),
        'zht' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        'pt' => const Locale('pt', 'BR'),
        'ja' || 'ko' || 'de' || 'fr' || 'es' || 'it' => Locale(code),
        _ => const Locale('en'),
      };

  /// One of [choices] (or another bare language code, which `tr()` treats
  /// as English).
  static String get effectiveCode =>
      override.value ?? _systemCode(PlatformDispatcher.instance.locale);

  /// Map the device locale onto one of [choices]. Traditional Chinese is
  /// told apart by script (zh-Hant) or by region (TW/HK/MO) because iOS
  /// reports either form depending on the user's settings.
  static String _systemCode(Locale l) {
    final lang = l.languageCode.toLowerCase();
    if (lang == 'zh') {
      final script = l.scriptCode?.toLowerCase();
      final region = l.countryCode?.toUpperCase();
      if (script == 'hant' ||
          region == 'TW' ||
          region == 'HK' ||
          region == 'MO') {
        return 'zht';
      }
      return 'zh';
    }
    return lang;
  }

  /// Each language named in itself; `null` is "follow the system".
  static String label(String? code) => switch (code) {
        'en' => 'English',
        'zh' => '简体中文',
        'zht' => '繁體中文',
        'ja' => '日本語',
        'ko' => '한국어',
        'de' => 'Deutsch',
        'fr' => 'Français',
        'es' => 'Español',
        'pt' => 'Português (Brasil)',
        'it' => 'Italiano',
        _ => tr(
            zh: '跟随系统',
            en: 'Follow system',
            zht: '跟隨系統',
            ja: 'システムに従う',
            ko: '시스템 설정 따르기',
            de: 'Systemsprache',
            fr: 'Langue du système',
            es: 'Idioma del sistema',
            pt: 'Idioma do sistema',
            it: 'Lingua di sistema',
          ),
      };
}
