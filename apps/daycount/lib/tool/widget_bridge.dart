import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../core/branding.dart';
import '../core/l10n.dart';
import 'models.dart';

/// Hands the featured event (first in display order) to the native Android
/// home-screen widget — as *raw data*, not as a rendered number.
///
/// The widget's day count used to be formatted here at save time and pasted
/// into the RemoteViews as a string, so it went stale at midnight and
/// "Today 🎉" celebrated for as long as the user left the app alone
/// (2026-09-02 audit R1). Now Flutter writes the target date and the
/// localized label templates; `CountdownWidgetProvider` computes the number
/// from the device clock every time it renders, and re-renders itself at
/// midnight, on time/zone changes and every 30 minutes as a backstop.
///
/// Everything is wrapped in try/catch: the plugin is a no-op on desktop/test
/// harnesses and must never break the app.
class WidgetBridge {
  /// Kotlin class name of the AppWidgetProvider (relative to applicationId).
  static const String _androidProvider = 'CountdownWidgetProvider';

  /// WidgetKit `kind` of ios/CountdownWidget/CountdownWidget.swift.
  static const String _iosKind = 'CountdownWidget';

  /// App Group shared by Runner and the widget extension on iOS — the plugin
  /// writes into this suite's UserDefaults, the extension reads from it.
  /// Must match both entitlements files.
  static const String _iosAppGroup = 'group.com.noobclaw.daycount';

  static bool _groupReady = false;

  static Future<void> _ensureGroup() async {
    if (_groupReady) return;
    if (!kIsWeb && Platform.isIOS) {
      await HomeWidget.setAppGroupId(_iosAppGroup);
    }
    _groupReady = true;
  }

  static Future<void> push(List<CountdownEvent> events) async {
    try {
      await _ensureGroup();
      final sorted = sortedEvents(events, DateTime.now());
      if (sorted.isEmpty) {
        await _save('dc_title', Branding.appName);
        await _save('dc_emoji', '');
        await _save('dc_empty_label', tr(zh: '还没有添加日子', en: 'No days yet', zht: '還沒有日子', ja: 'まだ日がありません', ko: '아직 날이 없어요', de: 'Noch keine Tage', fr: 'Aucun jour pour l’instant', es: 'Aún no hay días', pt: 'Nenhum dia ainda', it: 'Ancora nessun giorno'));
        await _save(
            'dc_empty_date', tr(zh: '打开 App 添加', en: 'Open the app to add one', zht: '打開 App 新增', ja: 'アプリを開いて追加', ko: '앱을 열어 추가하세요', de: 'App öffnen und hinzufügen', fr: 'Ouvrez l’app pour en ajouter', es: 'Abre la app para añadir uno', pt: 'Abra o app para adicionar', it: 'Apri l’app per aggiungerne uno'));
        // Written last: a render between the keys must never see a half state.
        await _save('dc2_has_event', 'false');
        await _save('dc_has_event', 'false');
      } else {
        final e = sorted.first;
        await _save('dc_title', e.title);
        await _save('dc_emoji', e.emoji);
        // ISO date + repeat flag: the provider rolls yearly events forward
        // itself, so a birthday keeps counting to the *next* one after it
        // passes even if the app is never opened again.
        await _save('dc_date_iso', _iso(e.date));
        await _save('dc_yearly', e.yearlyRepeat ? 'true' : 'false');
        // Label templates in the app's language. "{n}" is replaced natively.
        await _save('dc_label_future', tr(zh: '还有 {n} 天', en: '{n} days to go', zht: '還有 {n} 天', ja: 'あと {n} 日', ko: '{n}일 남음', de: 'Noch {n} Tage', fr: 'Encore {n} jours', es: 'Faltan {n} días', pt: 'Faltam {n} dias', it: 'Mancano {n} giorni'));
        await _save('dc_label_future_1', tr(zh: '还有 1 天', en: '1 day to go', zht: '還有 1 天', ja: 'あと 1 日', ko: '1일 남음', de: 'Noch 1 Tag', fr: 'Encore 1 jour', es: 'Falta 1 día', pt: 'Falta 1 dia', it: 'Manca 1 giorno'));
        await _save('dc_label_past', tr(zh: '已过去 {n} 天', en: '{n} days ago', zht: '已過去 {n} 天', ja: '{n} 日前', ko: '{n}일 지남', de: 'Vor {n} Tagen', fr: 'Il y a {n} jours', es: 'Hace {n} días', pt: 'Há {n} dias', it: '{n} giorni fa'));
        await _save('dc_label_past_1', tr(zh: '已过去 1 天', en: '1 day ago', zht: '已過去 1 天', ja: '1 日前', ko: '1일 지남', de: 'Vor 1 Tag', fr: 'Il y a 1 jour', es: 'Hace 1 día', pt: 'Há 1 dia', it: '1 giorno fa'));
        await _save('dc_label_today', tr(zh: '就是今天', en: 'Today!', zht: '就是今天', ja: '今日です！', ko: '바로 오늘!', de: 'Heute!', fr: 'Aujourd’hui !', es: '¡Hoy!', pt: 'Hoje!', it: 'Oggi!'));
        // 2026-12 paper-calendar widget: a count word under the number and a
        // second day for the medium size. The Android provider ignores these.
        await _save('dc_lang', AppLanguage.effectiveCode.startsWith('zh') ? 'zh' : 'en');
        // Locale for the widget's short date in the other eight languages
        // (empty keeps the hand-set English / Chinese forms).
        await _save('dc_locale', switch (AppLanguage.effectiveCode) {
          'en' || 'zh' => '',
          'zht' => 'zh-Hant',
          'pt' => 'pt-BR',
          final c => c,
        });
        await _save('dc_word_future', tr(zh: '天后', en: 'days until', zht: '天後', ja: '日後', ko: '일 남음', de: 'Tage bis', fr: 'jours avant', es: 'días para', pt: 'dias até', it: 'giorni a'));
        await _save('dc_word_future_1', tr(zh: '天后', en: 'day until', zht: '天後', ja: '日後', ko: '일 남음', de: 'Tag bis', fr: 'jour avant', es: 'día para', pt: 'dia até', it: 'giorno a'));
        await _save('dc_word_past', tr(zh: '天前', en: 'days since', zht: '天前', ja: '日前', ko: '일 지남', de: 'Tage seit', fr: 'jours depuis', es: 'días desde', pt: 'dias desde', it: 'giorni da'));
        await _save('dc_word_past_1', tr(zh: '天前', en: 'day since', zht: '天前', ja: '日前', ko: '일 지남', de: 'Tag seit', fr: 'jour depuis', es: 'día desde', pt: 'dia desde', it: 'giorno da'));
        await _save('dc_word_today', tr(zh: '今天', en: 'Today', zht: '今天', ja: '今日', ko: '오늘', de: 'Heute', fr: 'Aujourd’hui', es: 'Hoy', pt: 'Hoje', it: 'Oggi'));
        if (sorted.length > 1) {
          final b = sorted[1];
          await _save('dc2_title', b.title);
          await _save('dc2_date_iso', _iso(b.date));
          await _save('dc2_yearly', b.yearlyRepeat ? 'true' : 'false');
          await _save('dc2_has_event', 'true');
        } else {
          await _save('dc2_has_event', 'false');
        }
        await _save('dc_has_event', 'true');
      }
      await HomeWidget.updateWidget(
          androidName: _androidProvider, iOSName: _iosKind);
    } catch (e) {
      debugPrint('widget push skipped: $e');
    }
  }

  /// Ask the widget to re-render from the data it already has — used when
  /// the day changes while the app is open, so the phone's home screen
  /// never lags the app.
  static Future<void> refresh() async {
    try {
      await HomeWidget.updateWidget(
          androidName: _androidProvider, iOSName: _iosKind);
    } catch (e) {
      debugPrint('widget refresh skipped: $e');
    }
  }

  static Future<void> _save(String key, String value) =>
      HomeWidget.saveWidgetData<String>(key, value);

  static String _iso(DateTime d) =>
      '${d.year}-${_two(d.month)}-${_two(d.day)}';

  static String _two(int n) => n.toString().padLeft(2, '0');
}
