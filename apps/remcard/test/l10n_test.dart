import 'package:flutter_test/flutter_test.dart';
import 'package:remcard/core/l10n.dart';

// Factory rule 7: ten languages, switchable in the app, with the documented
// fallbacks (zht → zh, the rest → en).
void main() {
  tearDown(() => AppLanguage.override.value = null);

  String sample() => tr(
        zh: '设置',
        en: 'Settings',
        zht: '設定',
        ja: '設定する',
        ko: '설정',
        de: 'Einstellungen',
        fr: 'Réglages',
        es: 'Ajustes',
        pt: 'Configurar',
        it: 'Impostazioni',
      );

  test('ten languages, each named in itself', () {
    expect(AppLanguage.choices, ['en', 'zh', 'zht', 'ja', 'ko', 'de', 'fr', 'es', 'pt', 'it']);
    final labels = AppLanguage.choices.map(AppLanguage.label).toSet();
    expect(labels.length, 10);
    expect(AppLanguage.label('zht'), '繁體中文');
    expect(AppLanguage.supportedLocales.length, 10);
  });

  test('tr() returns the chosen language', () {
    const want = {
      'en': 'Settings', 'zh': '设置', 'zht': '設定', 'ja': '設定する', 'ko': '설정',
      'de': 'Einstellungen', 'fr': 'Réglages', 'es': 'Ajustes', 'pt': 'Configurar', 'it': 'Impostazioni',
    };
    for (final e in want.entries) {
      AppLanguage.override.value = e.key;
      expect(sample(), e.value, reason: e.key);
    }
  });

  test('fallbacks: zht → zh, others → en', () {
    AppLanguage.override.value = 'zht';
    expect(tr(zh: '简体', en: 'English'), '简体');
    AppLanguage.override.value = 'de';
    expect(tr(zh: '简体', en: 'English'), 'English');
  });

  test('decimals follow the language', () {
    AppLanguage.override.value = 'de';
    expect(fmtDecimal(1.25, 2), '1,25');
    AppLanguage.override.value = 'ja';
    expect(fmtDecimal(1.25, 2), '1.25');
  });
}
