// Factory rule 7: all 10 languages, no string left untranslated.
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:autosnore/core/l10n.dart';
import 'package:autosnore/tool/ui/format.dart';

/// Every `tr(` call in [src] (comments skipped) as its full source text.
List<String> trCalls(String src) {
  final calls = <String>[];
  final re = RegExp(r'(?<![A-Za-z0-9_.])tr\(');
  for (final m in re.allMatches(src)) {
    final lineStart = src.lastIndexOf('\n', m.start) + 1;
    if (src.substring(lineStart, m.start).trimLeft().startsWith('//')) continue;
    var i = m.end;
    if (src[i] == '{') continue; // the definition `String tr({`
    var depth = 1;
    String? quote;
    while (i < src.length && depth > 0) {
      final ch = src[i];
      if (quote != null) {
        if (ch == r'\') {
          i += 2;
          continue;
        }
        if (src.startsWith(quote, i)) {
          i += quote.length;
          quote = null;
          continue;
        }
      } else if (ch == "'" || ch == '"') {
        quote = src.startsWith(ch * 3, i) ? ch * 3 : ch;
        i += quote.length;
        continue;
      } else if (ch == '(' || ch == '[' || ch == '{') {
        depth++;
      } else if (ch == ')' || ch == ']' || ch == '}') {
        depth--;
      }
      i++;
    }
    calls.add(src.substring(m.start, i));
  }
  return calls;
}

void main() {
  tearDown(() => AppLanguage.override.value = null);

  test('every tr() call in lib/ carries all 10 languages', () {
    const keys = ['zh', 'en', 'zht', 'ja', 'ko', 'de', 'fr', 'es', 'pt', 'it'];
    final missing = <String>[];
    var n = 0;
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final call in trCalls(f.readAsStringSync())) {
        n++;
        for (final k in keys) {
          if (!RegExp('[\\s,(]$k:\\s').hasMatch(call)) missing.add('${f.path}: $k in ${call.split('\n').first}');
        }
      }
    }
    expect(n, greaterThan(200));
    expect(missing, isEmpty);
  });

  test('ten choices, each named in its own language', () {
    expect(AppLanguage.choices, ['en', 'zh', 'zht', 'ja', 'ko', 'de', 'fr', 'es', 'pt', 'it']);
    expect(AppLanguage.choices.map(AppLanguage.label).toSet().length, 10);
    expect(AppLanguage.label('zht'), '繁體中文');
    expect(AppLanguage.label('ko'), '한국어');
  });

  test('system locale maps onto the app languages', () {
    String code(Locale l) => AppLanguage.systemCode(l);
    expect(code(const Locale('zh', 'CN')), 'zh');
    expect(code(const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans')), 'zh');
    expect(code(const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')), 'zht');
    expect(code(const Locale('zh', 'TW')), 'zht');
    expect(code(const Locale('zh', 'HK')), 'zht');
    expect(code(const Locale('zh', 'MO')), 'zht');
    expect(code(const Locale('pt', 'BR')), 'pt');
    expect(code(const Locale('de', 'AT')), 'de');
    expect(code(const Locale('nl')), 'en');
  });

  test('tr picks the chosen language, with fallbacks', () {
    String t() => tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni');
    for (final (c, want) in [('en', 'Settings'), ('zh', '设置'), ('zht', '設定'), ('ko', '설정'), ('de', 'Einstellungen'), ('it', 'Impostazioni')]) {
      AppLanguage.override.value = c;
      expect(t(), want);
    }
    AppLanguage.override.value = 'zht';
    expect(tr(zh: '简体', en: 'en'), '简体');
    AppLanguage.override.value = 'ja';
    expect(tr(zh: '简体', en: 'en'), 'en');
  });

  test('numbers, units and dates follow the language', () {
    final d = DateTime(2026, 12, 8);
    AppLanguage.override.value = 'en';
    expect(dec(5.67), '5.7');
    expect(todayLine(d), 'Tuesday, 8 December');
    expect(eventsWord(1), '1 event');
    AppLanguage.override.value = 'de';
    expect(dec(5.67), '5,7');
    expect(pct(12.34, 1), '12,3\u00A0%');
    expect(todayLine(d), 'Dienstag, 8. Dezember');
    expect(eventsWord(1), '1 Ereignis');
    expect(eventsWord(19), '19 Ereignisse');
    expect(eventLength(1400), '1,4 Sek.');
    AppLanguage.override.value = 'fr';
    expect(eventsWord(0), '0 épisode');
    expect(todayLine(d), 'mardi 8 décembre');
    AppLanguage.override.value = 'es';
    expect(monthLine(d.millisecondsSinceEpoch), 'diciembre de 2026');
    AppLanguage.override.value = 'ja';
    expect(todayLine(d), '12月8日 火曜日');
    expect(hm(7 * 3600000 + 8 * 60000), '7時間08分');
    AppLanguage.override.value = 'ko';
    expect(daySpan(DateTime(2026, 12, 7), d), '12월 7–8일');
    AppLanguage.override.value = 'zht';
    expect(dec(5.67), '5.7');
    expect(daySpan(DateTime(2026, 11, 30), DateTime(2026, 12, 1)), '11月30日–12月1日');
  });
}
