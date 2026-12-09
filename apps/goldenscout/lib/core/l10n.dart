import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'json_file_store.dart';

/// Minimal, factory-friendly localization. Factory rule 7: every app ships
/// all 10 languages — en (source), zh-Hans, zh-Hant, ja, ko, de, fr, es,
/// pt-BR, it.
///
/// Every user-visible string is declared inline at its use site:
///
///     Text(tr(zh: '新建', en: 'New', zht: '新增', ja: '新規', ...))
///
/// No codegen, no key files. The language follows the system unless the user
/// picks one in Settings ([AppLanguage]). `required` parameters make the
/// analyzer enforce that zh and en both exist; a missing optional language
/// falls back (zht → zh, every other → en). Do NOT wrap logs, JSON keys, CSV
/// contents or file names — user-visible text only.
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
}) =>
    switch (AppLanguage.effectiveCode) {
      'zh' => zh,
      'zht' => zht ?? zh,
      'ja' => ja ?? en,
      'ko' => ko ?? en,
      'de' => de ?? en,
      'fr' => fr ?? en,
      'es' => es ?? en,
      'pt' => pt ?? en,
      'it' => it ?? en,
      _ => en,
    };

/// Locale tag for package:intl (dates, month and weekday names).
String get intlLocale => switch (AppLanguage.effectiveCode) {
      'zh' => 'zh_CN',
      'zht' => 'zh_TW',
      'pt' => 'pt_BR',
      final c => c,
    };

/// Languages that write a decimal comma (3,5 m).
bool get usesDecimalComma => const {'de', 'fr', 'es', 'pt', 'it'}.contains(AppLanguage.effectiveCode);

/// [v] with [digits] decimals in the app language's decimal separator.
/// Machine-readable output (CSV, EXIF, JSON) must not use this.
String dec(num v, int digits) {
  final s = v.toStringAsFixed(digits);
  return usesDecimalComma ? s.replaceAll('.', ',') : s;
}

/// A date in the app language: [format] builds the intl format for a locale
/// (e.g. `DateFormat.yMMMMd`); [en] is an explicit English pattern, kept
/// where the English layout predates the translations.
String fmtDate(DateTime d, DateFormat Function(String locale) format, {String? en}) {
  final loc = intlLocale;
  try {
    if (loc == 'en' && en != null) return DateFormat(en, 'en').format(d);
    return format(loc).format(d);
  } catch (_) {
    // Date symbols not loaded yet (before the first frame): ISO date.
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}

/// True when the effective language is Chinese (either script) — for
/// occasional per-locale layout/format decisions beyond plain strings.
bool get isZhLocale {
  final c = AppLanguage.effectiveCode;
  return c == 'zh' || c == 'zht';
}

/// The user's language choice, persisted on device. `null` = follow the
/// system (the default). Changing it rebuilds the whole app (see main.dart),
/// so every `tr()` call and every Material widget picks it up at once.
///
/// Added 2026-09-02 on the user's request: a Chinese owner testing an
/// English-system iPhone (and vice versa) needs to flip the language
/// without changing the phone. Extended to the 10 factory languages
/// 2026-12-09.
class AppLanguage {
  AppLanguage._();

  /// Internal codes offered in Settings, in the factory's order. `zh` is
  /// Simplified Chinese (kept as `zh` so saved choices from older builds
  /// still load), `zht` Traditional Chinese, `pt` Brazilian Portuguese.
  static const List<String> choices = [
    'en', 'zh', 'zht', 'ja', 'ko', 'de', 'fr', 'es', 'pt', 'it',
  ];

  /// The Locales MaterialApp supports (Material widgets, date pickers).
  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    Locale('zh'),
    Locale('ja'),
    Locale('ko'),
    Locale('de'),
    Locale('fr'),
    Locale('es'),
    Locale('pt', 'BR'),
    Locale('pt'),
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
  static Locale? get locale => switch (override.value) {
        null => null,
        'zh' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
        'zht' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        'pt' => const Locale('pt', 'BR'),
        final c => Locale(c),
      };

  static String get effectiveCode =>
      override.value ?? systemCode(PlatformDispatcher.instance.locale);

  /// Map a device locale onto one of [choices] (anything else → `en`).
  /// Traditional Chinese is told apart by script (zh-Hant) or by region
  /// (TW/HK/MO), because iOS reports either form depending on settings.
  static String systemCode(Locale l) {
    final lang = l.languageCode.toLowerCase();
    if (lang == 'zh') {
      final script = l.scriptCode?.toLowerCase();
      final region = l.countryCode?.toUpperCase();
      if (script == 'hant' || region == 'TW' || region == 'HK' || region == 'MO') return 'zht';
      return 'zh';
    }
    return choices.contains(lang) ? lang : 'en';
  }

  /// Each language named in itself; `null` = follow the system.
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
        _ => tr(zh: '跟随系统', en: 'Follow system', zht: '跟隨系統', ja: 'システムに従う', ko: '시스템 설정 따르기', de: 'Systemsprache', fr: 'Langue du système', es: 'Idioma del sistema', pt: 'Idioma do sistema', it: 'Lingua di sistema'),
      };
}
