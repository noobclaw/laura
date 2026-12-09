import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../models.dart';
import '../store.dart';
import '../widget_bridge.dart';
import 'calendar_block.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';

/// Push the current days to the home-screen widget and say so.
Future<void> refreshWidget(BuildContext context, EventStore store) async {
  await WidgetBridge.push(store.events);
  if (context.mounted) dsToast(context, tr(zh: '小组件已刷新', en: 'Widget refreshed', zht: '小工具已重新整理', ja: 'ウィジェットを更新しました', ko: '위젯을 새로고침했습니다', de: 'Widget aktualisiert', fr: 'Widget actualisé', es: 'Widget actualizado', pt: 'Widget atualizado', it: 'Widget aggiornato'));
}

/// What the small and medium widgets look like with the user's own days, in
/// light and dark, plus how to add one.
class WidgetsScreen extends StatelessWidget {
  const WidgetsScreen({super.key, required this.store});
  final EventStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final today = dateOnly(DateTime.now());
    final days = sortedEvents(store.events, today).take(2).toList();
    Widget tag(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
          child: Text(t, style: sys(15, FontWeight.w600, color: c.accent)),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '桌面小组件', en: 'Home-screen widgets', zht: '桌面小工具', ja: 'ホーム画面ウィジェット', ko: '홈 화면 위젯', de: 'Home-Bildschirm-Widgets', fr: 'Widgets d’écran d’accueil', es: 'Widgets de inicio', pt: 'Widgets da tela inicial', it: 'Widget della schermata Home')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            Text(tr(zh: '置顶的日子（没有置顶时是最近的那天），放在手机桌面上。', en: 'Your pinned days (or the nearest one), on your home screen.', zht: '置頂的日子（沒有置頂時是最近的那天），放在手機桌面上。', ja: '固定した日（なければ一番近い日）をホーム画面に。', ko: '고정한 날(없으면 가장 가까운 날)을 홈 화면에.', de: 'Deine angehefteten Tage (oder der nächste) auf dem Home-Bildschirm.', fr: 'Vos jours épinglés (ou le plus proche) sur l’écran d’accueil.', es: 'Tus días fijados (o el más próximo) en la pantalla de inicio.', pt: 'Seus dias fixados (ou o mais próximo) na tela inicial.', it: 'I tuoi giorni fissati (o il più vicino) nella schermata Home.'),
                style: sys(19, FontWeight.w400, height: 26, color: c.muted)),
            const SizedBox(height: 26),
            Row(children: [
              tag(tr(zh: '小号 · 一个日子', en: 'Small · one day', zht: '小 · 一個日子', ja: '小 · 1 日', ko: '소형 · 하루', de: 'Klein · ein Tag', fr: 'Petit · un jour', es: 'Pequeño · un día', pt: 'Pequeno · um dia', it: 'Piccolo · un giorno')),
              const Spacer(),
              Text(tr(zh: '浅色 / 深色', en: 'Light / Dark', zht: '淺色 / 深色', ja: 'ライト / ダーク', ko: '라이트 / 다크', de: 'Hell / Dunkel', fr: 'Clair / Sombre', es: 'Claro / Oscuro', pt: 'Claro / Escuro', it: 'Chiaro / Scuro'), style: sys(15, FontWeight.w400, color: c.muted)),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: AspectRatio(aspectRatio: 1, child: WidgetPreview(days: days.take(1).toList(), today: today, dark: false))),
              const SizedBox(width: 16),
              Expanded(child: AspectRatio(aspectRatio: 1, child: WidgetPreview(days: days.take(1).toList(), today: today, dark: true))),
            ]),
            const SizedBox(height: 26),
            Row(children: [tag(tr(zh: '中号 · 两个日子', en: 'Medium · two days', zht: '中 · 兩個日子', ja: '中 · 2 日', ko: '중형 · 이틀', de: 'Mittel · zwei Tage', fr: 'Moyen · deux jours', es: 'Mediano · dos días', pt: 'Médio · dois dias', it: 'Medio · due giorni'))]),
            const SizedBox(height: 16),
            AspectRatio(aspectRatio: 2.15, child: WidgetPreview(days: days, today: today, dark: false, medium: true)),
            const SizedBox(height: 14),
            AspectRatio(aspectRatio: 2.15, child: WidgetPreview(days: days, today: today, dark: true, medium: true)),
            const SizedBox(height: 26),
            DsNote(
              text: tr(
                zh: '长按手机桌面，点「编辑」→「添加小组件」，搜索「倒数日」。',
                en: 'Long-press your home screen, tap Edit, then Add Widget, and search for Daybird.',
                zht: '長按手機桌面，點「編輯」→「加入小工具」，搜尋「Daybird」。',
                ja: 'ホーム画面を長押しして「編集」→「ウィジェットを追加」をタップし、「Daybird」を検索します。',
                ko: '홈 화면을 길게 누르고 ‘편집’ → ‘위젯 추가’를 탭한 다음 ‘Daybird’를 검색하세요.',
                de: 'Home-Bildschirm gedrückt halten, auf „Bearbeiten“ und „Widget hinzufügen“ tippen und nach Daybird suchen.',
                fr: 'Appuyez longuement sur l’écran d’accueil, touchez Modifier puis Ajouter un widget, et cherchez Daybird.',
                es: 'Mantén pulsada la pantalla de inicio, toca Editar y luego Añadir widget, y busca Daybird.',
                pt: 'Toque e segure a tela inicial, toque em Editar e depois em Adicionar Widget, e busque Daybird.',
                it: 'Tieni premuto sulla schermata Home, tocca Modifica, poi Aggiungi widget e cerca Daybird.',
              ),
            ),
            const SizedBox(height: 12),
            DsButton(
              secondary: true,
              label: tr(zh: '刷新小组件', en: 'Refresh widget', zht: '重新整理小工具', ja: 'ウィジェットを更新', ko: '위젯 새로고침', de: 'Widget aktualisieren', fr: 'Actualiser le widget', es: 'Actualizar widget', pt: 'Atualizar widget', it: 'Aggiorna widget'),
              icon: Icons.refresh,
              onPressed: () => refreshWidget(context, store),
            ),
          ],
        ),
      ),
    );
  }
}

/// A picture of the widget (the native one is drawn by WidgetKit; this mirrors
/// ios/CountdownWidget/CountdownWidget.swift).
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({super.key, required this.days, required this.today, required this.dark, this.medium = false});
  final List<CountdownEvent> days;
  final DateTime today;
  final bool dark;
  final bool medium;

  static const _paperLight = Color(0xFFFFFBF1);
  static const _paperDark = Color(0xFF34302A);
  static const _inkLight = Color(0xFF322E2B);
  static const _inkDark = Color(0xFFFAF1DF);

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final ink = dark ? _inkDark : _inkLight;
    final muted = dark ? const Color(0xFFC2B6A4) : const Color(0xFF74695F);
    Widget cell(CountdownEvent? e, {required bool withDate}) {
      if (e == null) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(tr(zh: '还没有日子', en: 'No days yet', zht: '還沒有日子', ja: 'まだ日がありません', ko: '아직 날이 없어요', de: 'Noch keine Tage', fr: 'Aucun jour pour l’instant', es: 'Aún no hay días', pt: 'Nenhum dia ainda', it: 'Ancora nessun giorno'), style: sys(15, FontWeight.w500, color: ink)),
          Text(tr(zh: '打开 App 添加', en: 'Open the app to add one', zht: '打開 App 新增', ja: 'アプリを開いて追加', ko: '앱을 열어 추가하세요', de: 'App öffnen und hinzufügen', fr: 'Ouvrez l’app pour en ajouter', es: 'Abre la app para añadir uno', pt: 'Abra o app para adicionar', it: 'Apri l’app per aggiungerne uno'), style: sys(12, FontWeight.w400, color: muted)),
        ]);
      }
      final s = statusOf(e, today);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(displayTitle(e), maxLines: 1, overflow: TextOverflow.ellipsis, style: sys(14, FontWeight.w400, color: muted)),
        const Spacer(),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(s.isToday ? tr(zh: '今天', en: 'Today', zht: '今天', ja: '今日', ko: '오늘', de: 'Heute', fr: 'Aujourd’hui', es: 'Hoy', pt: 'Hoje', it: 'Oggi') : '${s.absDays}',
              style: mono(52, height: 58, color: ink)),
        ),
        const Spacer(),
        Text(
          s.isToday ? '' : (withDate ? '${countWord(s)} · ${shortDate(s.target)}' : countWord(s)),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: sys(14, FontWeight.w400, color: ink),
        ),
      ]);
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: dark ? _paperDark : _paperLight,
        borderRadius: BorderRadius.circular(DsRadius.sheet),
        border: Border.all(color: dark ? const Color(0xFF554A40) : c.line),
      ),
      child: medium
          ? Row(children: [
              Expanded(child: cell(days.firstOrNull, withDate: false)),
              const SizedBox(width: 16),
              DashedRule(vertical: true, color: dark ? const Color(0xFF554A40) : const Color(0xFFDFD4C4)),
              const SizedBox(width: 16),
              Expanded(child: days.length > 1 ? cell(days[1], withDate: false) : const SizedBox()),
            ])
          : cell(days.firstOrNull, withDate: true),
    );
  }
}
