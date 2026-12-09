import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'json_file_store.dart';

/// Minimal, factory-friendly localization: ten languages (iron rule 7).
///
/// Every user-visible string is declared inline at its use site:
///
///     Text(tr(en: 'New', zh: '新建', zht: '新增', ja: '新規', ...))
///
/// `en` and `zh` are required; the rest fall back — Traditional Chinese to
/// Simplified, everything else to English — so a missing translation shows
/// as English rather than as nothing. Do NOT wrap logs, JSON keys or file
/// names — user-visible text only.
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

/// Picks the entry for the current language out of a list ordered like
/// [AppLanguage.choices] (en, zh, zht, ja, ko, de, fr, es, pt, it).
T byLang<T>(List<T> values) {
  final i = AppLanguage.choices.indexOf(AppLanguage.effectiveCode);
  return values[i < 0 ? 0 : i];
}

/// True when the effective language is Chinese (either script) — for
/// occasional layout/format decisions beyond plain strings.
bool get isZhLocale {
  final c = AppLanguage.effectiveCode;
  return c == 'zh' || c == 'zht';
}

/// The user's language choice, persisted on device. `null` = follow the
/// system (the default). Changing it rebuilds the whole app (see main.dart),
/// so every `tr()` call and every Material widget picks it up at once.
class AppLanguage {
  AppLanguage._();

  /// The ten shipped languages, in the order [byLang] expects.
  static const List<String> choices = ['en', 'zh', 'zht', 'ja', 'ko', 'de', 'fr', 'es', 'pt', 'it'];

  /// Locales handed to MaterialApp.supportedLocales.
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
  static Locale? get locale => switch (override.value) {
        null => null,
        'zht' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        'pt' => const Locale('pt', 'BR'),
        final c => Locale(c),
      };

  static String get effectiveCode => override.value ?? _systemCode(PlatformDispatcher.instance.locale);

  /// Map the device locale onto one of [choices]. Traditional Chinese is told
  /// apart by script (zh-Hant) or region (TW/HK/MO): iOS reports either form.
  static String _systemCode(Locale l) {
    final lang = l.languageCode.toLowerCase();
    if (lang == 'zh') {
      final script = l.scriptCode?.toLowerCase();
      final region = l.countryCode?.toUpperCase();
      if (script == 'hant' || region == 'TW' || region == 'HK' || region == 'MO') return 'zht';
      return 'zh';
    }
    return choices.contains(lang) ? lang : 'en';
  }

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
            en: 'Follow system',
            zh: '跟随系统',
            zht: '跟隨系統',
            ja: 'システムに合わせる',
            ko: '시스템 설정 따르기',
            de: 'Wie System',
            fr: 'Langue du système',
            es: 'Como el sistema',
            pt: 'Igual ao sistema',
            it: 'Come il sistema',
          ),
      };
}
