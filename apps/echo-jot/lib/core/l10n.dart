import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'json_file_store.dart';

/// Minimal, factory-friendly localization: every user-visible string is
/// declared inline at its use site, in all ten languages of the factory
/// (tool-app-sop references/10-多语言规格.md):
///
///     Text(tr(zh: '新建', en: 'New', zht: '新增', ja: '新規', ko: '새로 만들기',
///         de: 'Neu', fr: 'Nouveau', es: 'Nuevo', pt: 'Novo', it: 'Nuovo'))
///
/// `zh` and `en` are required; a missing Traditional Chinese string falls back
/// to `zh`, every other missing one to `en`. The language follows the system
/// unless the user picks one in Settings ([AppLanguage]).
/// Do NOT wrap logs, JSON keys, or file names — user-visible text only.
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

/// True when the effective language is Chinese (Simplified or Traditional) —
/// for occasional per-locale layout/format decisions beyond plain strings.
bool get isZhLocale {
  final c = AppLanguage.effectiveCode;
  return c == 'zh' || c == 'zht';
}

/// The intl locale for dates and numbers in the effective language.
String get intlLocale => switch (AppLanguage.effectiveCode) {
      'zh' => 'zh_CN',
      'zht' => 'zh_TW',
      'pt' => 'pt_BR',
      'en' => 'en_GB',
      final c => c,
    };

/// The user's language choice, persisted on device. `null` = follow the
/// system (the default). Changing it rebuilds the whole app (see main.dart),
/// so every `tr()` call and every Material widget picks it up at once.
class AppLanguage {
  AppLanguage._();

  /// Every language the app's strings carry, in the order Settings lists them.
  static const List<String> choices = [
    'en', 'zh', 'zht', 'ja', 'ko', 'de', 'fr', 'es', 'pt', 'it',
  ];

  /// The locales handed to MaterialApp.supportedLocales.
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
        final c => Locale(c),
      };

  static String get effectiveCode =>
      override.value ?? systemCode(PlatformDispatcher.instance.locale);

  /// Map a device locale onto one of [choices] (anything else → English).
  /// Traditional Chinese is told apart by script (zh-Hant) or by region
  /// (TW/HK/MO), because iOS reports either form depending on settings.
  static String systemCode(Locale l) {
    final lang = l.languageCode.toLowerCase();
    if (lang == 'zh') {
      final script = l.scriptCode?.toLowerCase();
      final region = l.countryCode?.toUpperCase();
      if (script == 'hant' || region == 'TW' || region == 'HK' || region == 'MO') {
        return 'zht';
      }
      return 'zh';
    }
    return choices.contains(lang) ? lang : 'en';
  }

  /// Each language named in itself.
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
            ja: 'システムに合わせる',
            ko: '시스템 설정 따르기',
            de: 'Systemsprache',
            fr: 'Langue du système',
            es: 'Idioma del sistema',
            pt: 'Idioma do sistema',
            it: 'Lingua di sistema',
          ),
      };
}
