import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../export.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';

enum _Period { thisWeek, lastWeek, month }

/// Night-to-night trends (Pro): snore events per hour, one bar per night,
/// compared with the period before — and only fairly when the detection
/// setting did not change.
class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key, required this.store, this.now});
  final AutoSnoreStore store;
  final DateTime? now;

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends State<TrendsScreen> {
  _Period period = _Period.thisWeek;

  (DateTime, DateTime) _range(_Period p, DateTime today) {
    final end = DateTime(today.year, today.month, today.day).add(const Duration(days: 1));
    return switch (p) {
      _Period.thisWeek => (end.subtract(const Duration(days: 7)), end),
      _Period.lastWeek => (end.subtract(const Duration(days: 14)), end.subtract(const Duration(days: 7))),
      _Period.month => (end.subtract(const Duration(days: 30)), end),
    };
  }

  /// A night counts for the morning it ends on.
  List<SleepSession> _in(DateTime a, DateTime b) => widget.store.sessions
      .where((s) {
        final e = DateTime.fromMillisecondsSinceEpoch(s.endMs);
        return !e.isBefore(a) && e.isBefore(b);
      })
      .toList()
    ..sort((x, y) => x.startMs.compareTo(y.startMs));

  /// Events per hour across the period, weighted by hours listened: a
  /// two-minute test with one snore would otherwise count as 30/h and drag
  /// a week's average with it.
  static double _avg(List<SleepSession> n) {
    var events = 0.0, hours = 0.0;
    for (final s in n) {
      final h = s.listenedMs / 3600000.0;
      events += s.snoreIndexPerHour * h;
      hours += h;
    }
    return hours <= 0 ? 0 : events / hours;
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final today = widget.now ?? DateTime.now();
    final (a, b) = _range(period, today);
    final nights = _in(a, b);
    final last = b.subtract(const Duration(days: 1));
    final span = b.difference(a).inDays;
    final (pa, pb) = (a.subtract(Duration(days: span)), a);
    final prev = _in(pa, pb);
    final avg = _avg(nights), prevAvg = _avg(prev);
    // Mornings with a recording: two recordings in one night (a test, then
    // the real night) are one night, so the count never exceeds the span.
    final nightsCovered = nights.map((s) {
      final e = DateTime.fromMillisecondsSinceEpoch(s.endMs);
      return DateTime(e.year, e.month, e.day);
    }).toSet().length;
    final sens = nights.map((s) => (s.sensitivity * 100).round()).toSet();
    final allSens = {...sens, ...prev.map((s) => (s.sensitivity * 100).round())};
    final same = allSens.length <= 1;
    final title = switch (period) {
      _Period.thisWeek => tr(zh: '这一周', en: 'Your week', zht: '這一週', ja: '今週', ko: '이번 주', de: 'Deine Woche', fr: 'Votre semaine', es: 'Tu semana', pt: 'Sua semana', it: 'La tua settimana'),
      _Period.lastWeek => tr(zh: '上一周', en: 'Previous week', zht: '上週', ja: '先週', ko: '지난주', de: 'Vorwoche', fr: 'Semaine précédente', es: 'Semana anterior', pt: 'Semana anterior', it: 'Settimana prima'),
      _Period.month => tr(zh: '这个月', en: 'Your month', zht: '這個月', ja: '今月', ko: '이번 달', de: 'Dein Monat', fr: 'Votre mois', es: 'Tu mes', pt: 'Seu mês', it: 'Il tuo mese'),
    };
    final prevWord = switch (period) {
      _Period.month => tr(zh: '上个 30 天', en: 'the 30 days before', zht: '前 30 天', ja: 'その前の30日間', ko: '이전 30일', de: 'den 30 Tagen davor', fr: 'les 30 jours précédents', es: 'los 30 días anteriores', pt: 'nos 30 dias anteriores', it: 'nei 30 giorni precedenti'),
      _ => tr(zh: '前一周', en: 'the week before', zht: '前一週', ja: '前の週', ko: '지난주', de: 'der Vorwoche', fr: 'la semaine précédente', es: 'la semana anterior', pt: 'na semana anterior', it: 'nella settimana precedente'),
    };
    String change() {
      if (prev.isEmpty || prevAvg == 0) return tr(zh: '$prevWord没有可比的记录。', en: 'No nights to compare in $prevWord.', zht: '$prevWord沒有可比較的記錄。', ja: '$prevWordには比較できる記録がありません。', ko: '$prevWord에는 비교할 기록이 없습니다.', de: 'Keine Nächte zum Vergleich in $prevWord.', fr: 'Aucune nuit à comparer sur $prevWord.', es: 'No hay noches para comparar en $prevWord.', pt: 'Sem noites para comparar $prevWord.', it: 'Nessuna notte da confrontare $prevWord.');
      final pct = ((avg - prevAvg) / prevAvg * 100).round();
      if (pct == 0) return tr(zh: '与$prevWord持平(${dec(prevAvg)})。', en: 'Level with ${dec(prevAvg)} in $prevWord.', zht: '與$prevWord持平（${dec(prevAvg)}）。', ja: '$prevWord（${dec(prevAvg)}）と同じです。', ko: '$prevWord 대비 변화 없음(${dec(prevAvg)}).', de: 'Gleich wie in $prevWord (${dec(prevAvg)}).', fr: 'Stable\u00A0: ${dec(prevAvg)} sur $prevWord.', es: 'Igual que en $prevWord (${dec(prevAvg)}).', pt: 'Igual ao registrado $prevWord (${dec(prevAvg)}).', it: 'Stabile rispetto a ${dec(prevAvg)} $prevWord.');
      return pct < 0
          ? tr(zh: '比$prevWord的 ${dec(prevAvg)} 下降 ${-pct}%。', en: 'Down ${-pct}% from ${dec(prevAvg)} in $prevWord.', zht: '比$prevWord的 ${dec(prevAvg)} 下降 ${-pct}%。', ja: '$prevWordの ${dec(prevAvg)} から ${-pct}% 減少。', ko: '$prevWord ${dec(prevAvg)} 대비 ${-pct}% 감소.', de: '${-pct}\u00A0% weniger als in $prevWord (${dec(prevAvg)}).', fr: 'En baisse de ${-pct}\u00A0% (${dec(prevAvg)} sur $prevWord).', es: '${-pct}\u00A0% menos que en $prevWord (${dec(prevAvg)}).', pt: '${-pct}% a menos que $prevWord (${dec(prevAvg)}).', it: '−${-pct}% rispetto a ${dec(prevAvg)} $prevWord.')
          : tr(zh: '比$prevWord的 ${dec(prevAvg)} 上升 $pct%。', en: 'Up $pct% from ${dec(prevAvg)} in $prevWord.', zht: '比$prevWord的 ${dec(prevAvg)} 上升 $pct%。', ja: '$prevWordの ${dec(prevAvg)} から $pct% 増加。', ko: '$prevWord ${dec(prevAvg)} 대비 $pct% 증가.', de: '$pct\u00A0% mehr als in $prevWord (${dec(prevAvg)}).', fr: 'En hausse de $pct\u00A0% (${dec(prevAvg)} sur $prevWord).', es: '$pct\u00A0% más que en $prevWord (${dec(prevAvg)}).', pt: '$pct% a mais que $prevWord (${dec(prevAvg)}).', it: '+$pct% rispetto a ${dec(prevAvg)} $prevWord.');
    }

    Widget row(String k, String v) => Container(
          constraints: const BoxConstraints(minHeight: 62),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            Expanded(child: Text(k, style: display(15, FontWeight.w500, color: c.ink))),
            const SizedBox(width: 12),
            // Natural width at the right; long translations wrap instead of
            // overflowing.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.5),
              child: Text(v, textAlign: TextAlign.end, style: sys(15, FontWeight.w400, color: c.ink, tabular: true)),
            ),
          ]),
        );
    final sensWord = nights.isEmpty
        ? '—'
        : sens.length == 1
            ? tr(zh: '${sensitivityWord(nights.first.sensitivity)} · 未改动', en: '${sensitivityWord(nights.first.sensitivity)} · unchanged', zht: '${sensitivityWord(nights.first.sensitivity)} · 未變更', ja: '${sensitivityWord(nights.first.sensitivity)} · 変更なし', ko: '${sensitivityWord(nights.first.sensitivity)} · 변경 없음', de: '${sensitivityWord(nights.first.sensitivity)} · unverändert', fr: '${sensitivityWord(nights.first.sensitivity)} · inchangée', es: '${sensitivityWord(nights.first.sensitivity)} · sin cambios', pt: '${sensitivityWord(nights.first.sensitivity)} · sem mudança', it: '${sensitivityWord(nights.first.sensitivity)} · invariata')
            : tr(zh: '期间改动过', en: 'Changed in this period', zht: '期間內有變更', ja: '期間中に変更あり', ko: '기간 중 변경됨', de: 'Im Zeitraum geändert', fr: 'Modifiée sur la période', es: 'Cambió en este periodo', pt: 'Mudou no período', it: 'Cambiata nel periodo');

    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '跨夜趋势', en: 'Night-to-night trends', zht: '跨夜趨勢', ja: '夜ごとの推移', ko: '밤별 추이', de: 'Trends über Nächte', fr: 'Tendances nuit après nuit', es: 'Tendencias entre noches', pt: 'Tendências entre noites', it: 'Andamento notte per notte'),
        trailing: IconButton(
          tooltip: tr(zh: '导出趋势 CSV', en: 'Export trend CSV', zht: '匯出趨勢 CSV', ja: '推移を CSV で書き出し', ko: '추이 CSV 내보내기', de: 'Trends als CSV', fr: 'Exporter les tendances (CSV)', es: 'Exportar tendencias CSV', pt: 'Exportar tendências CSV', it: 'Esporta andamento CSV'),
          onPressed: nights.isEmpty ? null : () => _export(context, nights),
          icon: Icon(Icons.ios_share, color: c.ink, size: 22),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
              children: [
                Row(children: [
                  Expanded(child: Text(title, style: display(30, FontWeight.w600, height: 36, color: c.ink))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(999)),
                    child: Text('Pro', style: sys(12, FontWeight.w600, color: c.accent)),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(
                  '${daySpan(a, last)} · ${tr(zh: '每小时鼾声事件', en: 'snore events per hour', zht: '每小時鼾聲事件', ja: '1時間あたりのいびき回数', ko: '시간당 코골이 횟수', de: 'Schnarchereignisse pro Stunde', fr: 'épisodes de ronflement par heure', es: 'episodios de ronquido por hora', pt: 'episódios de ronco por hora', it: 'episodi di russamento all’ora')}',
                  style: sys(13, FontWeight.w400, color: c.muted),
                ),
                const SizedBox(height: 20),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final p in _Period.values)
                    // DsChip centres its label and so fills the width it is
                    // given; in a Wrap that made every chip a full-width row.
                    IntrinsicWidth(
                      child: DsChip(
                        label: switch (p) {
                          _Period.thisWeek => tr(zh: '本周', en: 'This week', zht: '本週', ja: '今週', ko: '이번 주', de: 'Diese Woche', fr: 'Cette semaine', es: 'Esta semana', pt: 'Esta semana', it: 'Questa settimana'),
                          _Period.lastWeek => tr(zh: '上周', en: 'Previous week', zht: '上週', ja: '先週', ko: '지난주', de: 'Vorwoche', fr: 'Semaine précédente', es: 'Semana anterior', pt: 'Semana anterior', it: 'Settimana prima'),
                          _Period.month => tr(zh: '30 天', en: 'Month', zht: '30 天', ja: '30日間', ko: '30일', de: '30 Tage', fr: '30 jours', es: '30 días', pt: '30 dias', it: '30 giorni'),
                        },
                        selected: p == period,
                        onTap: () => setState(() => period = p),
                      ),
                    ),
                ]),
                const SizedBox(height: 22),
                if (nights.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Text(tr(zh: '这段时间没有记录。', en: 'No nights recorded in this period.', zht: '這段時間沒有記錄。', ja: 'この期間の記録はありません。', ko: '이 기간에는 기록이 없습니다.', de: 'In diesem Zeitraum keine Nächte.', fr: 'Aucune nuit sur cette période.', es: 'No hay noches en este periodo.', pt: 'Nenhuma noite neste período.', it: 'Nessuna notte in questo periodo.'),
                        textAlign: TextAlign.center, style: sys(15, FontWeight.w400, color: c.muted)),
                  )
                else
                  _Bars(nights: nights),
                const SizedBox(height: 24),
                Text(
                  tr(zh: '平均每小时 ${dec(avg)} 次', en: '${dec(avg)} events per hour', zht: '平均每小時 ${dec(avg)} 次', ja: '1時間あたり平均 ${dec(avg)} 回', ko: '시간당 평균 ${dec(avg)}회', de: '${dec(avg)} Ereignisse pro Stunde', fr: '${dec(avg)} épisodes par heure', es: '${dec(avg)} episodios por hora', pt: '${dec(avg)} episódios por hora', it: '${dec(avg)} episodi all’ora'),
                  style: display(20, FontWeight.w600, color: c.ink),
                ),
                const SizedBox(height: 8),
                Text(change(), style: sys(15, FontWeight.w400, color: c.muted)),
                const SizedBox(height: 14),
                row(tr(zh: '记录的夜晚', en: 'Nights recorded', zht: '記錄的夜晚', ja: '記録した夜', ko: '기록한 밤', de: 'Erfasste Nächte', fr: 'Nuits enregistrées', es: 'Noches registradas', pt: 'Noites registradas', it: 'Notti registrate'), tr(zh: '$nightsCovered / $span', en: '$nightsCovered of $span', zht: '$nightsCovered / $span', ja: '$nightsCovered / $span', ko: '$nightsCovered / $span', de: '$nightsCovered von $span', fr: '$nightsCovered sur $span', es: '$nightsCovered de $span', pt: '$nightsCovered de $span', it: '$nightsCovered su $span')),
                row(tr(zh: '灵敏度', en: 'Sensitivity', zht: '靈敏度', ja: '感度', ko: '감도', de: 'Empfindlichkeit', fr: 'Sensibilité', es: 'Sensibilidad', pt: 'Sensibilidade', it: 'Sensibilità'), sensWord),
                row(tr(zh: '对比口径', en: 'Comparison', zht: '比較基準', ja: '比較条件', ko: '비교 기준', de: 'Vergleich', fr: 'Comparaison', es: 'Comparación', pt: 'Comparação', it: 'Confronto'),
                    same ? tr(zh: '相同检测设置', en: 'Same detection setting', zht: '相同偵測設定', ja: '同じ検出設定', ko: '같은 감지 설정', de: 'Gleiche Einstellung', fr: 'Même réglage', es: 'Mismo ajuste', pt: 'Mesmo ajuste', it: 'Stessa impostazione') : tr(zh: '设置不同 · 仅供参考', en: 'Different settings · compare with care', zht: '設定不同 · 僅供參考', ja: '設定が異なる · 参考程度に', ko: '설정이 다름 · 참고용', de: 'Andere Einstellungen · mit Vorsicht vergleichen', fr: 'Réglages différents · à comparer avec prudence', es: 'Ajustes distintos · compara con cuidado', pt: 'Ajustes diferentes · compare com cuidado', it: 'Impostazioni diverse · confronta con cautela')),
                const SizedBox(height: 18),
                DsNote(
                  text: tr(
                    zh: '请对比摆放位置和灵敏度相近的记录。换了位置或灵敏度,检测到的内容也会不同。',
                    en: 'Compare recordings made with similar placement and sensitivity. A different setup changes what is detected.',
                    zht: '請比較擺放位置和靈敏度相近的記錄。換了位置或靈敏度，偵測到的內容也會不同。',
                    ja: '置き場所と感度が近い記録どうしで比べてください。条件が変わると、検出される内容も変わります。',
                    ko: '놓는 위치와 감도가 비슷한 기록끼리 비교하세요. 조건이 달라지면 감지되는 내용도 달라집니다.',
                    de: 'Vergleiche Aufzeichnungen mit ähnlicher Position und Empfindlichkeit. Eine andere Einstellung ändert, was erkannt wird.',
                    fr: 'Comparez des enregistrements faits avec un placement et une sensibilité similaires. Un autre réglage change ce qui est détecté.',
                    es: 'Compara registros hechos con una colocación y sensibilidad parecidas. Otra configuración cambia lo que se detecta.',
                    pt: 'Compare registros feitos com posição e sensibilidade parecidas. Uma configuração diferente muda o que é detectado.',
                    it: 'Confronta registrazioni fatte con posizione e sensibilità simili. Un’impostazione diversa cambia ciò che viene rilevato.',
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
            child: DsButton(
              label: tr(zh: '导出趋势 CSV', en: 'Export trend CSV', zht: '匯出趨勢 CSV', ja: '推移を CSV で書き出し', ko: '추이 CSV 내보내기', de: 'Trends als CSV', fr: 'Exporter les tendances (CSV)', es: 'Exportar tendencias CSV', pt: 'Exportar tendências CSV', it: 'Esporta andamento CSV'),
              icon: Icons.download_outlined,
              secondary: true,
              onPressed: nights.isEmpty ? null : () => _export(context, nights),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _export(BuildContext context, List<SleepSession> nights) async {
    final ok = await shareTrendCsv(nights);
    if (!ok && context.mounted) dsToast(context, tr(zh: '导出失败,请重试。', en: 'Export failed. Please try again.', zht: '匯出失敗，請再試一次。', ja: '書き出せませんでした。もう一度お試しください。', ko: '내보내지 못했습니다. 다시 시도하세요.', de: 'Export fehlgeschlagen. Bitte erneut versuchen.', fr: 'Échec de l’export. Veuillez réessayer.', es: 'No se pudo exportar. Inténtalo de nuevo.', pt: 'Falha na exportação. Tente novamente.', it: 'Esportazione non riuscita. Riprova.'), long: true);
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.nights});
  final List<SleepSession> nights;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final maxV = nights.map((s) => s.snoreIndexPerHour).fold<double>(0, math.max);
    final top = math.max(10.0, (maxV / 5).ceil() * 5.0);
    const h = 180.0;
    final label = sys(10, FontWeight.w400, color: c.muted, tabular: true);
    return Semantics(
      label: tr(zh: '${nights.length} 晚的每小时鼾声事件柱状图', en: 'Bar chart of snore events per hour for ${nights.length} nights', zht: '${nights.length} 晚的每小時鼾聲事件長條圖', ja: '${nights.length}夜分の1時間あたりのいびき回数の棒グラフ', ko: '${nights.length}일 동안의 시간당 코골이 횟수 막대그래프', de: 'Balkendiagramm der Schnarchereignisse pro Stunde für ${nights.length} Nächte', fr: 'Graphique en barres des épisodes de ronflement par heure sur ${nights.length} nuits', es: 'Gráfico de barras de episodios de ronquido por hora en ${nights.length} noches', pt: 'Gráfico de barras de episódios de ronco por hora em ${nights.length} noites', it: 'Grafico a barre degli episodi di russamento all’ora su ${nights.length} notti'),
      child: ExcludeSemantics(
        child: Column(children: [
          SizedBox(
            height: h,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                width: 22,
                child: Stack(children: [
                  Positioned(top: 0, left: 0, child: Text(top.toStringAsFixed(0), style: label)),
                  Positioned(top: h / 2 - 6, left: 0, child: Text((top / 2).toStringAsFixed(0), style: label)),
                ]),
              ),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(border: Border(left: BorderSide(color: c.line), bottom: BorderSide(color: c.line))),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (int i = 0; i < nights.length; i++)
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: (nights[i].snoreIndexPerHour / top).clamp(0.02, 1.0),
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: nights.length > 10 ? 8 : 22,
                              decoration: BoxDecoration(
                                color: i == nights.length - 1 ? c.accent : c.soft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const SizedBox(width: 28),
            for (int i = 0; i < nights.length; i++)
              Expanded(
                child: Text(
                  nights.length > 10 && i % 5 != 0 && i != nights.length - 1 ? '' : '${DateTime.fromMillisecondsSinceEpoch(nights[i].endMs).day}',
                  textAlign: TextAlign.center,
                  style: label,
                ),
              ),
            const SizedBox(width: 6),
          ]),
        ]),
      ),
    );
  }
}
