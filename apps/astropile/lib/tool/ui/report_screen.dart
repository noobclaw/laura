import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../app_theme.dart';
import '../engine/stack.dart';
import '../models.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';

/// Per-frame report: residual bars, one table row per frame, and the full
/// numbers for one chosen frame. Star trails show "not aligned" rather than
/// zeros that would read as perfect alignment.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.outcome});
  final StackOutcome outcome;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late int _sel = () {
    final r = widget.outcome.reports;
    final i = r.indexWhere((x) => !x.ok);
    return i >= 0 ? i : 0;
  }();

  String _no(int i) => (i + 1).toString().padLeft(2, '0');

  Future<void> _pick() async {
    final c = DsColors.of(context);
    final r = widget.outcome.reports;
    final i = await dsSheet<int>(
      context,
      title: tr(zh: '选择帧', en: 'Choose a frame', zht: '選擇幀', ja: 'フレームを選ぶ', ko: '프레임 선택', de: 'Bild wählen', fr: 'Choisir une image', es: 'Elegir fotograma', pt: 'Escolher quadro', it: 'Scegli fotogramma'),
      builder: (ctx) => Flexible(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var k = 0; k < r.length; k++)
              DsRow(
                title: '${_no(k)} · ${r[k].name}',
                trailing: k == _sel ? Icon(Icons.check, color: c.accent) : null,
                onTap: () => Navigator.pop(ctx, k),
              ),
          ]),
        ),
      ),
    );
    if (i != null) setState(() => _sel = i);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final o = widget.outcome;
    final reports = o.reports;
    final trails = o.mode.isTrails;
    final failed = reports.where((r) => !r.ok).toList();
    final status = AstroColors.of(context);
    final head = sys(11, FontWeight.w400, color: c.muted);
    final cell = sys(13, FontWeight.w400, color: c.ink, tabular: true);
    String result(FrameReport r) => r.isReference
        ? tr(zh: '参考', en: 'Ref.', zht: '參考', ja: '基準', ko: '기준', de: 'Ref.', fr: 'Réf.', es: 'Ref.', pt: 'Ref.', it: 'Rif.')
        : !r.ok
            ? tr(zh: '已丢弃', en: 'Dropped', zht: '已丟棄', ja: '除外', ko: '제외', de: 'Verworfen', fr: 'Écartée', es: 'Descartado', pt: 'Descartado', it: 'Scartato')
            : r.unaligned
                ? tr(zh: '未对齐', en: 'Not aligned', zht: '未對齊', ja: '位置合わせなし', ko: '정렬 안 함', de: 'Nicht ausgerichtet', fr: 'Non alignée', es: 'Sin alinear', pt: 'Sem alinhar', it: 'Non allineato')
                : tr(zh: '已用', en: 'Used', zht: '已用', ja: '使用', ko: '사용', de: 'Genutzt', fr: 'Utilisée', es: 'Usado', pt: 'Usado', it: 'Usato');
    Widget row(List<Widget> cells, {bool header = false}) => Container(
          constraints: BoxConstraints(minHeight: header ? 36 : 44),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            SizedBox(width: 52, child: cells[0]),
            Expanded(child: Align(alignment: Alignment.center, child: cells[1])),
            Expanded(child: Align(alignment: Alignment.center, child: cells[2])),
            SizedBox(width: 84, child: Align(alignment: Alignment.centerRight, child: cells[3])),
          ]),
        );
    final sel = reports.isEmpty ? null : reports[_sel.clamp(0, reports.length - 1)];
    Widget metric(String k, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Text('$k ', style: sys(13, FontWeight.w400, color: c.muted)),
            Text(v, style: sys(13, FontWeight.w600, color: c.ink, tabular: true)),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '逐帧报告', en: 'Per-frame report', zht: '逐幀報告', ja: 'フレーム別レポート', ko: '프레임별 보고서', de: 'Bildbericht', fr: 'Rapport par image', es: 'Informe por fotograma', pt: 'Relatório por quadro', it: 'Rapporto per fotogramma')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(tr(zh: '每一帧,都有交代。', en: 'Every frame, explained.', zht: '每一幀，都有交代。', ja: 'すべてのフレームに説明を。', ko: '모든 프레임, 빠짐없이.', de: 'Jedes Bild, erklärt.', fr: 'Chaque image, expliquée.', es: 'Cada fotograma, explicado.', pt: 'Cada quadro, explicado.', it: 'Ogni fotogramma, spiegato.'), style: display(36, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 18),
            if (!trails) ResidualBars(reports: reports, total: reports.length),
            if (o.calibrated) ...[
              const SizedBox(height: 12),
              Text(
                tr(
                  zh: '本次已做校准:暗场 ${o.darkFrames} 张、平场 ${o.flatFrames} 张,已在对齐前应用到每一帧。',
                  en: 'Calibrated with ${o.darkFrames} dark and ${o.flatFrames} flat frames, applied to every frame before alignment.', zht: '本次已做校正：暗場 ${o.darkFrames} 張、平場 ${o.flatFrames} 張，已在對齊前套用到每一幀。', ja: 'ダーク ${o.darkFrames} 枚とフラット ${o.flatFrames} 枚で補正し、位置合わせの前に全フレームへ適用しました。', ko: '다크 ${o.darkFrames}장, 플랫 ${o.flatFrames}장으로 보정해 정렬 전에 모든 프레임에 적용했습니다.', de: 'Kalibriert mit ${o.darkFrames} Darks und ${o.flatFrames} Flats, vor dem Ausrichten auf jedes Bild angewandt.', fr: 'Calibré avec ${o.darkFrames} darks et ${o.flatFrames} flats, appliqués à chaque image avant l’alignement.', es: 'Calibrado con ${o.darkFrames} darks y ${o.flatFrames} flats, aplicados a cada fotograma antes de alinear.', pt: 'Calibrado com ${o.darkFrames} darks e ${o.flatFrames} flats, aplicados a cada quadro antes do alinhamento.', it: 'Calibrato con ${o.darkFrames} dark e ${o.flatFrames} flat, applicati a ogni fotogramma prima dell’allineamento.',
                ),
                style: sys(12, FontWeight.w400, height: 18, color: c.muted),
              ),
            ],
            if (o.skippedCalibrationFrames > 0) ...[
              const SizedBox(height: 6),
              Text(
                tr(
                  zh: '另有 ${o.skippedCalibrationFrames} 张校准帧读不出来,没有参与 —— 主帧用剩下的那些计算。',
                  en: '${o.skippedCalibrationFrames} calibration frame(s) could not be read and were left out; the masters were built from the rest.', zht: '另有 ${o.skippedCalibrationFrames} 張校正幀讀不出來，沒有參與——主幀用剩下的那些計算。', ja: '補正用画像 ${o.skippedCalibrationFrames} 枚は読めずに除外しました。マスターは残りから作成しました。', ko: '보정 프레임 ${o.skippedCalibrationFrames}장은 읽지 못해 제외했고, 마스터는 나머지로 만들었습니다.', de: '${o.skippedCalibrationFrames} Kalibrierbild(er) waren unlesbar und blieben außen vor; die Master entstanden aus dem Rest.', fr: '${o.skippedCalibrationFrames} image(s) de calibrage illisible(s), écartée(s) ; les maîtres ont été faits avec le reste.', es: '${o.skippedCalibrationFrames} fotograma(s) de calibración no se pudieron leer y se dejaron fuera; los maestros se hicieron con el resto.', pt: '${o.skippedCalibrationFrames} quadro(s) de calibração não puderam ser lidos e ficaram de fora; os mestres foram feitos com o resto.', it: '${o.skippedCalibrationFrames} fotogramma/i di calibrazione illeggibili sono stati esclusi; i master sono stati creati con il resto.',
                ),
                style: sys(12, FontWeight.w400, height: 18, color: status.warn),
              ),
            ],
            const SizedBox(height: 16),
            row([
              Text(tr(zh: '帧', en: 'Frame', zht: '幀', ja: 'フレーム', ko: '프레임', de: 'Bild', fr: 'Image', es: 'Fotograma', pt: 'Quadro', it: 'Fotogr.'), style: head),
              Text(tr(zh: '星点 / 匹配', en: 'Stars / fit', zht: '星點 / 匹配', ja: '星 / 一致', ko: '별 / 일치', de: 'Sterne / Treffer', fr: 'Étoiles / appariées', es: 'Estrellas / ajuste', pt: 'Estrelas / ajuste', it: 'Stelle / corrisp.'), style: head),
              Text(tr(zh: 'RMS 像素', en: 'RMS px', zht: 'RMS 像素', ja: 'RMS px', ko: 'RMS px', de: 'RMS px', fr: 'RMS px', es: 'RMS px', pt: 'RMS px', it: 'RMS px'), style: head),
              Text(tr(zh: '结果', en: 'Result', zht: '結果', ja: '結果', ko: '결과', de: 'Ergebnis', fr: 'Résultat', es: 'Resultado', pt: 'Resultado', it: 'Esito'), style: head),
            ], header: true),
            for (var i = 0; i < reports.length; i++)
              InkWell(
                onTap: () => setState(() => _sel = i),
                child: row([
                  Text(_no(i), style: cell),
                  Text(
                    reports[i].unaligned || reports[i].isReference
                        ? '${reports[i].starsDetected}'
                        : '${reports[i].starsDetected} / ${reports[i].matchedStars}',
                    style: cell,
                  ),
                  Text(
                    reports[i].isReference
                        ? '0.00'
                        : !reports[i].ok || reports[i].unaligned
                            ? '—'
                            : reports[i].rmsPixels.toStringAsFixed(2),
                    style: cell,
                  ),
                  Text(result(reports[i]),
                      style: sys(13, FontWeight.w500, color: !reports[i].ok ? c.muted : c.accent)),
                ]),
              ),
            if (failed.isNotEmpty) ...[
              const SizedBox(height: 16),
              DsNote(
                text: tr(
                  zh: '${_no(reports.indexOf(failed.first))}:${alignFailureText(failed.first.failure!)}。它的像素没有参与合成。${alignFailureHint(failed.first.failure!)}',
                  en: 'Frame ${_no(reports.indexOf(failed.first))}: ${alignFailureText(failed.first.failure!)}. Its pixels were not combined. ${alignFailureHint(failed.first.failure!)}', zht: '${_no(reports.indexOf(failed.first))}:${alignFailureText(failed.first.failure!)}。它的像素沒有參與合成。${alignFailureHint(failed.first.failure!)}', ja: '${_no(reports.indexOf(failed.first))}:${alignFailureText(failed.first.failure!)}。このフレームは合成に使っていません。${alignFailureHint(failed.first.failure!)}', ko: '프레임 ${_no(reports.indexOf(failed.first))}: ${alignFailureText(failed.first.failure!)}. 이 프레임의 픽셀은 합성하지 않았습니다. ${alignFailureHint(failed.first.failure!)}', de: 'Bild ${_no(reports.indexOf(failed.first))}: ${alignFailureText(failed.first.failure!)}. Seine Pixel wurden nicht verwendet. ${alignFailureHint(failed.first.failure!)}', fr: 'Image ${_no(reports.indexOf(failed.first))} : ${alignFailureText(failed.first.failure!)}. Ses pixels n’ont pas été combinés. ${alignFailureHint(failed.first.failure!)}', es: 'Fotograma ${_no(reports.indexOf(failed.first))}: ${alignFailureText(failed.first.failure!)}. Sus píxeles no se combinaron. ${alignFailureHint(failed.first.failure!)}', pt: 'Quadro ${_no(reports.indexOf(failed.first))}: ${alignFailureText(failed.first.failure!)}. Seus pixels não foram combinados. ${alignFailureHint(failed.first.failure!)}', it: 'Fotogramma ${_no(reports.indexOf(failed.first))}: ${alignFailureText(failed.first.failure!)}. I suoi pixel non sono stati combinati. ${alignFailureHint(failed.first.failure!)}',
                ),
              ),
            ],
            if (sel != null) ...[
              const SizedBox(height: 26),
              Row(children: [
                Expanded(
                  child: Text(tr(zh: '第 ${_no(_sel)} 帧详情', en: 'Frame ${_no(_sel)} details', zht: '第 ${_no(_sel)} 幀詳情', ja: 'フレーム ${_no(_sel)} の詳細', ko: '프레임 ${_no(_sel)} 상세', de: 'Bild ${_no(_sel)} im Detail', fr: 'Détails de l’image ${_no(_sel)}', es: 'Detalles del fotograma ${_no(_sel)}', pt: 'Detalhes do quadro ${_no(_sel)}', it: 'Dettagli fotogramma ${_no(_sel)}'), style: display(24, FontWeight.w600, color: c.ink)),
                ),
                DsLink(label: tr(zh: '换一帧', en: 'Change frame', zht: '換一幀', ja: '別のフレーム', ko: '다른 프레임', de: 'Anderes Bild', fr: 'Autre image', es: 'Otro fotograma', pt: 'Outro quadro', it: 'Altro fotogramma'), trailingIcon: Icons.keyboard_arrow_down, onPressed: _pick),
              ]),
              const SizedBox(height: 12),
              if (sel.unaligned)
                metric(tr(zh: '对齐', en: 'Alignment', zht: '對齊', ja: '位置合わせ', ko: '정렬', de: 'Ausrichtung', fr: 'Alignement', es: 'Alineación', pt: 'Alinhamento', it: 'Allineamento'), tr(zh: '未对齐(星轨)', en: 'Not aligned (trails)', zht: '未對齊（星軌）', ja: '位置合わせなし(星の軌跡)', ko: '정렬 안 함(별 궤적)', de: 'Nicht ausgerichtet (Strichspuren)', fr: 'Non alignée (filés)', es: 'Sin alinear (trazas)', pt: 'Sem alinhar (rastros)', it: 'Non allineato (scie)'))
              else if (sel.ok && !sel.isReference)
                Row(children: [
                  Expanded(child: metric(tr(zh: '位移', en: 'Shift', zht: '位移', ja: 'ずれ', ko: '이동', de: 'Versatz', fr: 'Décalage', es: 'Desplazamiento', pt: 'Deslocamento', it: 'Spostamento'), '${sel.shiftPixels.toStringAsFixed(2)} px')),
                  Expanded(child: metric(tr(zh: '旋转', en: 'Rotation', zht: '旋轉', ja: '回転', ko: '회전', de: 'Drehung', fr: 'Rotation', es: 'Rotación', pt: 'Rotação', it: 'Rotazione'), '${sel.rotationDegrees.toStringAsFixed(2)}°')),
                ]),
              if (sel.fwhmPixels > 0)
                Row(children: [
                  Expanded(child: metric('FWHM', '${sel.fwhmPixels.toStringAsFixed(1)} px')),
                  Expanded(child: metric(tr(zh: '拉长', en: 'Ovality', zht: '拉長', ja: '楕円度', ko: '타원도', de: 'Ovalität', fr: 'Ovalisation', es: 'Ovalidad', pt: 'Ovalização', it: 'Ovalità'), '${sel.ovalityPixels.toStringAsFixed(1)} px')),
                ]),
              Text(
                sel.isReference
                    ? tr(zh: '参考帧 · 检出 ${sel.starsDetected} 颗星', en: 'Reference · ${sel.starsDetected} stars found', zht: '參考幀 · 偵測到 ${sel.starsDetected} 顆星', ja: '基準 · 星 ${sel.starsDetected} 個を検出', ko: '기준 · 별 ${sel.starsDetected}개 검출', de: 'Referenz · ${sel.starsDetected} Sterne gefunden', fr: 'Référence · ${sel.starsDetected} étoiles trouvées', es: 'Referencia · ${sel.starsDetected} estrellas encontradas', pt: 'Referência · ${sel.starsDetected} estrelas encontradas', it: 'Riferimento · ${sel.starsDetected} stelle trovate')
                    : !sel.ok
                        ? '${alignFailureText(sel.failure!)} · ${tr(zh: '检出 ${sel.starsDetected} 颗星', en: '${sel.starsDetected} stars found', zht: '偵測到 ${sel.starsDetected} 顆星', ja: '星 ${sel.starsDetected} 個を検出', ko: '별 ${sel.starsDetected}개 검출', de: '${sel.starsDetected} Sterne gefunden', fr: '${sel.starsDetected} étoiles trouvées', es: '${sel.starsDetected} estrellas encontradas', pt: '${sel.starsDetected} estrelas encontradas', it: '${sel.starsDetected} stelle trovate')}'
                        : sel.unaligned
                            ? tr(zh: '检出 ${sel.starsDetected} 颗星', en: '${sel.starsDetected} stars found', zht: '偵測到 ${sel.starsDetected} 顆星', ja: '星 ${sel.starsDetected} 個を検出', ko: '별 ${sel.starsDetected}개 검출', de: '${sel.starsDetected} Sterne gefunden', fr: '${sel.starsDetected} étoiles trouvées', es: '${sel.starsDetected} estrellas encontradas', pt: '${sel.starsDetected} estrelas encontradas', it: '${sel.starsDetected} stelle trovate')
                            : tr(
                                zh: '质量分 ${sel.score} · 检出 ${sel.starsDetected} 颗星\n与参考帧匹配 ${sel.matchedStars} 颗',
                                en: 'Quality score ${sel.score} · ${sel.starsDetected} stars found\n${sel.matchedStars} matched to the reference', zht: '品質分數 ${sel.score} · 偵測到 ${sel.starsDetected} 顆星\n與參考幀匹配 ${sel.matchedStars} 顆', ja: '品質スコア ${sel.score} · 星 ${sel.starsDetected} 個を検出\n基準と一致 ${sel.matchedStars} 個', ko: '품질 점수 ${sel.score} · 별 ${sel.starsDetected}개 검출\n기준과 일치 ${sel.matchedStars}개', de: 'Qualität ${sel.score} · ${sel.starsDetected} Sterne gefunden\n${sel.matchedStars} mit der Referenz abgeglichen', fr: 'Score de qualité ${sel.score} · ${sel.starsDetected} étoiles trouvées\n${sel.matchedStars} appariées à la référence', es: 'Calidad ${sel.score} · ${sel.starsDetected} estrellas encontradas\n${sel.matchedStars} emparejadas con la referencia', pt: 'Qualidade ${sel.score} · ${sel.starsDetected} estrelas encontradas\n${sel.matchedStars} casadas com a referência', it: 'Qualità ${sel.score} · ${sel.starsDetected} stelle trovate\n${sel.matchedStars} abbinate al riferimento',
                              ),
                style: sys(12, FontWeight.w400, height: 18, color: c.muted),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              trails
                  ? tr(
                      zh: '星轨模式不做对齐,所以残差和匹配星点显示为「未对齐」,而不是 0。',
                      en: 'Star trails mode skips alignment. In that mode, residual and matched-star fields read "Not aligned", not zero.', zht: '星軌模式不做對齊，所以殘差與匹配星點顯示為「未對齊」，而不是 0。', ja: '星の軌跡モードは位置合わせをしないため、残差と一致数は 0 ではなく「位置合わせなし」と表示します。', ko: '별 궤적 모드는 정렬하지 않으므로 잔차와 일치 수가 0이 아닌 ‘정렬 안 함’으로 표시됩니다.', de: 'Im Strichspur-Modus wird nicht ausgerichtet; Restfehler und Treffer stehen daher auf „Nicht ausgerichtet“, nicht auf null.', fr: 'Le mode filés n’aligne pas : le résidu et les étoiles appariées indiquent « Non alignée », pas zéro.', es: 'El modo trazas no alinea: el residuo y las estrellas emparejadas dicen «Sin alinear», no cero.', pt: 'O modo rastros não alinha: resíduo e estrelas casadas mostram “Sem alinhar”, não zero.', it: 'La modalità scie non allinea: residuo e stelle abbinate indicano «Non allineato», non zero.',
                    )
                  : tr(
                      zh: '残差 = 对齐后匹配星点与参考帧位置的平均偏差,单位像素。低于 1 px 已经很好。',
                      en: 'Residual = the average distance in pixels between matched stars and the reference after alignment. Under 1 px is good.', zht: '殘差 = 對齊後匹配星點與參考幀位置的平均偏差，單位像素。低於 1 px 就很好。', ja: '残差 = 位置合わせ後、一致した星と基準との平均距離(px)。1 px 未満なら良好です。', ko: '잔차 = 정렬 후 일치한 별과 기준 사이의 평균 거리(px). 1px 미만이면 좋습니다.', de: 'Restfehler = mittlerer Abstand in Pixeln zwischen abgeglichenen Sternen und Referenz nach dem Ausrichten. Unter 1 px ist gut.', fr: 'Résidu = distance moyenne en pixels entre étoiles appariées et référence après alignement. Moins de 1 px, c’est bien.', es: 'Residuo = distancia media en píxeles entre las estrellas emparejadas y la referencia tras alinear. Menos de 1 px es bueno.', pt: 'Resíduo = distância média em pixels entre estrelas casadas e a referência após o alinhamento. Abaixo de 1 px é bom.', it: 'Residuo = distanza media in pixel tra stelle abbinate e riferimento dopo l’allineamento. Sotto 1 px va bene.',
                    ),
              style: sys(12, FontWeight.w400, height: 18, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}
