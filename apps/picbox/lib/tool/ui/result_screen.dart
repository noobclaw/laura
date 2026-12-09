import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../engine/output.dart';
import '../engine/resize_math.dart';
import '../models.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';
import '../pro.dart';
import '../store.dart';

/// Results of one run: per-image before/after rows, a save-to-Photos hero
/// button and a share button. Tapping a row opens the swipe comparison.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.meta, required this.results, this.cancelled = false});
  final ToolMeta meta;
  final List<JobResult> results;
  final bool cancelled;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

/// One line under the headline, about what the tool changed.
String _detail(ToolKind kind, List<JobResult> ok) {
  if (ok.isEmpty) return '';
  final first = ok.first;
  final s = first.source;
  final dims = '${s.width} × ${s.height} → ${first.outputWidth ?? s.width} × ${first.outputHeight ?? s.height}';
  final more = ok.length > 1 ? tr(zh: '(第 1 张)', en: ' (first photo)', zht: '(第 1 張)', ja: '(1枚目)', ko: ' (첫 번째 사진)', de: ' (erstes Foto)', fr: ' (1re photo)', es: ' (primera foto)', pt: ' (primeira foto)', it: ' (prima foto)') : '';
  final before = ok.fold<int>(0, (a, r) => a + r.source.bytes);
  final after = ok.fold<int>(0, (a, r) => a + (r.outputBytes ?? r.source.bytes));
  return switch (kind) {
    ToolKind.compress => '${formatBytes(before)} → ${formatBytes(after)}',
    ToolKind.resize => '$dims$more · ${formatBytes(before)} → ${formatBytes(after)}',
    ToolKind.convert => '${s.shownFormat.label} → ${(first.outputFormat ?? s.shownFormat).label}$more',
    ToolKind.crop => '$dims$more',
    ToolKind.metadata => tr(zh: '位置、相机型号、拍摄时间已删除', en: 'Location, camera and capture time removed', zht: '位置、相機型號、拍攝時間已刪除', ja: '位置情報・カメラ機種・撮影日時を削除', ko: '위치, 카메라 모델, 촬영 시간 제거됨', de: 'Ort, Kamera und Aufnahmezeit entfernt', fr: 'Lieu, appareil et date de prise supprimés', es: 'Ubicación, cámara y hora de captura eliminadas', pt: 'Local, câmera e horário da foto removidos', it: 'Posizione, fotocamera e ora dello scatto rimosse'),
    ToolKind.watermark => '${s.width} × ${s.height}$more',
  };
}

class _ResultScreenState extends State<ResultScreen> {
  bool _saving = false;
  bool _saved = false;
  bool _sharing = false;

  int get _okCount => widget.results.where((r) => r.ok).length;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final o = await saveResultsToPhotos(widget.results);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = o.saved > 0;
    });
    if (o.error != null) {
      showNotice(context, o.error!,
          action: o.permanentlyDenied
              ? SnackBarAction(label: tr(zh: '去设置', en: 'Settings', zht: '前往設定', ja: '設定を開く', ko: '설정 열기', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'), onPressed: openSystemSettings)
              : null);
    } else if (o.failed > 0) {
      showNotice(context, tr(zh: '已保存 ${o.saved} 张,${o.failed} 张失败', en: 'Saved ${o.saved}, ${o.failed} failed', zht: '已儲存 ${o.saved} 張,${o.failed} 張失敗', ja: '${o.saved}枚を保存、${o.failed}枚は失敗', ko: '${o.saved}장 저장, ${o.failed}장 실패', de: '${o.saved} gespeichert, ${o.failed} fehlgeschlagen', fr: '${o.saved} enregistrées, ${o.failed} en échec', es: '${o.saved} guardadas, ${o.failed} con error', pt: '${o.saved} salvas, ${o.failed} com erro', it: '${o.saved} salvate, ${o.failed} non riuscite'));
    } else {
      showNotice(context, tr(zh: '已保存 ${o.saved} 张到相册', en: 'Saved ${o.saved} to Photos', zht: '已儲存 ${o.saved} 張到相簿', ja: '${o.saved}枚を写真に保存しました', ko: '${o.saved}장을 사진에 저장했습니다', de: '${o.saved} in Fotos gespeichert', fr: '${o.saved} enregistrées dans Photos', es: '${o.saved} guardadas en Fotos', pt: '${o.saved} salvas em Fotos', it: '${o.saved} salvate in Foto'));
    }
  }

  /// Share: the branded summary card by default (sizes only, no file
  /// names), or deliberately the processed photos themselves.
  Future<void> _shareMenu(BuildContext btnContext) async {
    // The summary card is about bytes saved; for a crop, a conversion or a
    // watermark the photos themselves are what gets shared.
    if (!isSizeTool(widget.meta.kind)) {
      await _share(btnContext);
      return;
    }
    final c = DsColors.of(context);
    final ok = widget.results.where((r) => r.ok).toList();
    final choice = await dsSheet<int>(
      context,
      title: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        DsRow(
          title: tr(zh: '摘要卡片', en: 'Summary card', zht: '摘要卡片', ja: 'まとめカード', ko: '요약 카드', de: 'Übersichtskarte', fr: 'Carte récapitulative', es: 'Tarjeta resumen', pt: 'Cartão-resumo', it: 'Scheda riepilogo'),
          subtitle: tr(zh: '1080 × 1350 · 只有大小,不含文件名', en: '1080 × 1350 · sizes only, no file names', zht: '1080 × 1350 · 只有大小,不含檔名', ja: '1080 × 1350 · サイズのみ、ファイル名なし', ko: '1080 × 1350 · 용량만, 파일 이름 없음', de: '1080 × 1350 · nur Größen, keine Dateinamen', fr: '1080 × 1350 · tailles seules, sans noms de fichiers', es: '1080 × 1350 · solo tamaños, sin nombres de archivo', pt: '1080 × 1350 · só tamanhos, sem nomes de arquivo', it: '1080 × 1350 · solo dimensioni, senza nomi file'),
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () => Navigator.pop(ctx, 1),
        ),
        DsRow(
          title: tr(zh: '处理好的 ${ok.length} 张照片', en: 'The ${ok.length} processed ${ok.length == 1 ? 'photo' : 'photos'}', zht: '處理好的 ${ok.length} 張照片', ja: '処理済みの写真${ok.length}枚', ko: '처리한 사진 ${ok.length}장', de: '${ok.length == 1 ? 'Das bearbeitete Foto' : 'Die ${ok.length} bearbeiteten Fotos'}', fr: '${ok.length <= 1 ? 'La photo traitée' : 'Les ${ok.length} photos traitées'}', es: '${ok.length == 1 ? 'La foto procesada' : 'Las ${ok.length} fotos procesadas'}', pt: '${ok.length == 1 ? 'A foto processada' : 'As ${ok.length} fotos processadas'}', it: '${ok.length == 1 ? 'La foto elaborata' : 'Le ${ok.length} foto elaborate'}'),
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () => Navigator.pop(ctx, 2),
        ),
      ]),
    );
    if (!mounted || !btnContext.mounted) return;
    if (choice == 2) {
      await _share(btnContext);
    } else if (choice == 1) {
      await _shareCard(btnContext);
    }
  }

  final GlobalKey _cardKey = GlobalKey();

  Future<void> _shareCard(BuildContext btnContext) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final origin = shareOriginOf(btnContext);
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: -2000,
        top: 0,
        child: RepaintBoundary(key: _cardKey, child: _SummaryCard(results: widget.results)),
      ),
    );
    Overlay.of(context).insert(entry);
    try {
      final ui.Image image;
      try {
        await WidgetsBinding.instance.endOfFrame;
        final boundary = _cardKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
        image = await boundary.toImage(pixelRatio: 3);
      } finally {
        entry.remove();
      }
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/picworks-summary.png');
      await f.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')], sharePositionOrigin: origin));
    } catch (_) {
      if (mounted) showNotice(context, tr(zh: '分享失败,请重试。', en: 'Could not share. Please try again.', zht: '分享失敗,請再試一次。', ja: '共有できませんでした。もう一度お試しください。', ko: '공유하지 못했습니다. 다시 시도해 주세요.', de: 'Teilen fehlgeschlagen. Bitte erneut versuchen.', fr: 'Partage impossible. Réessayez.', es: 'No se pudo compartir. Inténtalo de nuevo.', pt: 'Não foi possível compartilhar. Tente de novo.', it: 'Impossibile condividere. Riprova.'));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _share(BuildContext btnContext) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final err = await shareResults(widget.results, origin: shareOriginOf(btnContext));
      if (err != null && mounted) showNotice(context, err);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final ok = widget.results.where((r) => r.ok).toList();
    final failed = widget.results.where((r) => !r.ok).toList();
    final before = ok.fold<int>(0, (a, r) => a + r.source.bytes);
    final after = ok.fold<int>(0, (a, r) => a + (r.outputBytes ?? r.source.bytes));
    final saved = before - after;
    final pct = before == 0 ? 0 : (saved / before * 100).round();
    final kind = widget.meta.kind;
    final sizeTool = isSizeTool(kind);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(widget.meta.title),
        actions: [
          Builder(
            builder: (btnCtx) => IconButton(
              tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
              icon: const Icon(Icons.ios_share),
              onPressed: _okCount == 0 || _sharing ? null : () => _shareMenu(btnCtx),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Text(
                      ok.isEmpty
                          ? tr(zh: '没有完成的图片。', en: 'Nothing finished.', zht: '沒有完成的照片。', ja: '完了した写真はありません。', ko: '완료된 사진이 없습니다.', de: 'Nichts fertig geworden.', fr: 'Aucune image terminée.', es: 'Nada terminado.', pt: 'Nada foi concluído.', it: 'Nessuna immagine completata.')
                          : sizeTool && saved > 0
                              ? tr(zh: '省下 ${formatBytes(saved)}。', en: '${formatBytes(saved)} saved.', zht: '省下 ${formatBytes(saved)}。', ja: '${formatBytes(saved)} 削減。', ko: '${formatBytes(saved)} 절약.', de: '${formatBytes(saved)} gespart.', fr: '${formatBytes(saved)} gagnés.', es: '${formatBytes(saved)} ahorrados.', pt: '${formatBytes(saved)} economizados.', it: '${formatBytes(saved)} risparmiati.')
                              : doneHeadline(kind, ok.length),
                      style: display(30, FontWeight.w700, height: 34, color: c.ink, tabular: true),
                    ),
                  ),
                  if (sizeTool && saved > 0)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      color: c.soft,
                      child: Text('−$pct%', style: sys(11, FontWeight.w600, color: c.accent, tabular: true)),
                    ),
                ]),
                const SizedBox(height: 8),
                Text(
                  '${widget.meta.title} · ${_detail(kind, ok)}${widget.cancelled ? tr(zh: ' · 已取消', en: ' · cancelled', zht: ' · 已取消', ja: ' · 中止', ko: ' · 취소됨', de: ' · abgebrochen', fr: ' · annulé', es: ' · cancelado', pt: ' · cancelado', it: ' · annullato') : ''}',
                  style: sys(13, FontWeight.w400, color: c.muted, tabular: true),
                ),
                if (ok.isNotEmpty && sizeTool) ...[
                  const SizedBox(height: 14),
                  ByteBars(pairs: [for (final r in ok.take(5)) (r.source.bytes, r.outputBytes ?? r.source.bytes)]),
                ],
                const SizedBox(height: 10),
                for (final r in widget.results) _ResultRow(result: r, meta: widget.meta),
                if (failed.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  if (failed.any((r) => r.error == freeLimitReason()))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: DsLink(label: tr(zh: '解锁 Pro,整批处理', en: 'Unlock Pro for whole batches', zht: '解鎖 Pro,整批處理', ja: 'Pro でまとめて全部処理', ko: 'Pro로 전체 일괄 처리', de: 'Pro für ganze Stapel', fr: 'Débloquez Pro pour tout le lot', es: 'Desbloquea Pro para lotes completos', pt: 'Desbloqueie o Pro para lotes inteiros', it: 'Sblocca Pro per lotti interi'), onPressed: () => showProSheet(context)),
                    ),
                  DsNote(
                    text: failed.length == 1
                        ? tr(zh: '${failed.first.source.name} 没有处理:${failed.first.error}', en: '${failed.first.source.name} was not processed: ${failed.first.error}', zht: '${failed.first.source.name} 沒有處理:${failed.first.error}', ja: '${failed.first.source.name} は処理されませんでした:${failed.first.error}', ko: '${failed.first.source.name} 처리 안 됨: ${failed.first.error}', de: '${failed.first.source.name} wurde nicht bearbeitet: ${failed.first.error}', fr: '${failed.first.source.name} n’a pas été traitée : ${failed.first.error}', es: '${failed.first.source.name} no se procesó: ${failed.first.error}', pt: '${failed.first.source.name} não foi processada: ${failed.first.error}', it: '${failed.first.source.name} non è stata elaborata: ${failed.first.error}')
                        : tr(zh: '${failed.length} 张没有处理,原因见上面每一行。', en: '${failed.length} files were not processed; each row says why.', zht: '${failed.length} 張沒有處理,原因見每一列。', ja: '${failed.length}件は処理されませんでした。理由は各行にあります。', ko: '${failed.length}개 파일이 처리되지 않았습니다. 이유는 각 줄에 있습니다.', de: '${failed.length} Dateien wurden nicht bearbeitet; der Grund steht in jeder Zeile.', fr: '${failed.length} fichiers n’ont pas été traités ; chaque ligne indique pourquoi.', es: '${failed.length} archivos no se procesaron; cada fila indica por qué.', pt: '${failed.length} arquivos não foram processados; cada linha diz o motivo.', it: '${failed.length} file non sono stati elaborati; ogni riga spiega il motivo.'),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  tr(
                    zh: '结果先放在临时目录,保存或分享后才会离开应用。原图不会被改动。',
                    en: 'Results sit in temporary storage until saved or shared. Originals remain unchanged.',
                    zht: '結果先放在暫存區,儲存或分享後才會離開 App。原圖不會被改動。',
                    ja: '結果は保存か共有するまで一時領域に置かれます。元の写真は変わりません。',
                    ko: '결과는 저장하거나 공유할 때까지 임시 저장소에 있습니다. 원본은 바뀌지 않습니다.',
                    de: 'Ergebnisse liegen temporär, bis du sie speicherst oder teilst. Originale bleiben unverändert.',
                    fr: 'Les résultats restent temporaires jusqu’à l’enregistrement ou au partage. Les originaux ne changent pas.',
                    es: 'Los resultados quedan en almacenamiento temporal hasta guardarlos o compartirlos. Los originales no cambian.',
                    pt: 'Os resultados ficam temporários até você salvar ou compartilhar. Os originais não mudam.',
                    it: 'I risultati restano temporanei finché non li salvi o condividi. Gli originali non cambiano.',
                  ),
                  style: sys(12, FontWeight.w400, height: 18, color: c.muted),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Row(children: [
                Expanded(
                  child: DsButton(
                    // Once saved the button stays put as confirmation; leaving
                    // it live wrote a second copy of every picture to Photos.
                    label: _saving
                        ? tr(zh: '保存中…', en: 'Saving…', zht: '儲存中…', ja: '保存中…', ko: '저장 중…', de: 'Wird gespeichert …', fr: 'Enregistrement…', es: 'Guardando…', pt: 'Salvando…', it: 'Salvataggio…')
                        : _saved
                            ? tr(zh: '已保存', en: 'Saved', zht: '已儲存', ja: '保存済み', ko: '저장됨', de: 'Gespeichert', fr: 'Enregistré', es: 'Guardado', pt: 'Salvo', it: 'Salvato')
                            : tr(zh: '保存到相册 ($_okCount)', en: 'Save to Photos ($_okCount)', zht: '儲存到相簿 ($_okCount)', ja: '写真に保存 ($_okCount)', ko: '사진에 저장 ($_okCount)', de: 'In Fotos sichern ($_okCount)', fr: 'Enregistrer dans Photos ($_okCount)', es: 'Guardar en Fotos ($_okCount)', pt: 'Salvar em Fotos ($_okCount)', it: 'Salva in Foto ($_okCount)'),
                    icon: _saved ? Icons.check : null,
                    onPressed: _okCount == 0 || _saving || _saved ? null : _save,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (btnCtx) => DsButton(
                      label: tr(zh: '分享 $_okCount', en: 'Share $_okCount', zht: '分享 $_okCount 張', ja: '$_okCount枚を共有', ko: '$_okCount장 공유', de: '$_okCount teilen', fr: 'Partager $_okCount', es: 'Compartir $_okCount', pt: 'Compartilhar $_okCount', it: 'Condividi $_okCount'),
                      icon: Icons.ios_share,
                      secondary: true,
                      onPressed: _okCount == 0 || _sharing ? null : () => _shareMenu(btnCtx),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          SafeArea(
            top: false,
            child: DsLink(
              label: tr(zh: '更改选择', en: 'Change selection', zht: '更改選擇', ja: '選択を変更', ko: '선택 변경', de: 'Auswahl ändern', fr: 'Modifier la sélection', es: 'Cambiar selección', pt: 'Mudar seleção', it: 'Cambia selezione'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.result, required this.meta});
  final JobResult result;
  final ToolMeta meta;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final r = result;
    final s = r.source;
    final ok = r.ok;
    final outFmt = r.outputFormat ?? s.shownFormat;
    final small = sys(11, FontWeight.w400, height: 16, color: c.muted, tabular: true);
    return InkWell(
      onTap: ok ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompareScreen(result: r))) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [
          ImageThumb(path: ok ? r.outputPath! : s.path, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: sys(14, FontWeight.w600, color: c.ink)),
              const SizedBox(height: 6),
              Text('${formatBytes(s.bytes)} · ${s.width} × ${s.height}', style: small),
              if (ok)
                Text(
                  '${formatBytes(r.outputBytes ?? 0)} · ${r.outputWidth ?? s.width} × ${r.outputHeight ?? s.height} · ${outFmt.label}${r.note != null ? ' · ${r.note}' : ''}',
                  maxLines: 2,
                  style: small.copyWith(color: c.ink),
                )
              else
                Text(r.error ?? '', maxLines: 2, style: small.copyWith(color: c.danger)),
            ]),
          ),
          if (ok) Icon(Icons.chevron_right, color: c.ink),
        ]),
      ),
    );
  }
}

/// Before/after for one image: swipe split or side by side, pinch to
/// inspect, with the size / pixels / format rows underneath.
class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key, required this.result});
  final JobResult result;

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  double _split = 0.5;
  bool _sideBySide = false;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final r = widget.result;
    final cw = _compareCacheWidth(context);
    Widget img(String path) => InteractiveViewer(
          maxScale: 6,
          child: Image.file(File(path), fit: BoxFit.cover, cacheWidth: cw),
        );
    Widget row(String k, String v) => Container(
          constraints: const BoxConstraints(minHeight: 46),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            Expanded(child: Text(k, style: sys(14, FontWeight.w600, color: c.ink))),
            Text(v, style: sys(13, FontWeight.w400, color: c.ink, tabular: true)),
          ]),
        );
    final aspect = r.source.width > 0 ? (r.source.width / r.source.height).clamp(0.6, 1.6) : 1.0;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(tr(zh: '对比 · ${r.source.stem}', en: 'Compare · ${r.source.stem}', zht: '對比 · ${r.source.stem}', ja: '比較 · ${r.source.stem}', ko: '비교 · ${r.source.stem}', de: 'Vergleich · ${r.source.stem}', fr: 'Comparer · ${r.source.stem}', es: 'Comparar · ${r.source.stem}', pt: 'Comparar · ${r.source.stem}', it: 'Confronto · ${r.source.stem}'), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: Column(children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            children: [
              Row(children: [
                Expanded(child: Text(tr(zh: '原图 / 结果', en: 'Original / result', zht: '原圖 / 結果', ja: '元画像 / 結果', ko: '원본 / 결과', de: 'Original / Ergebnis', fr: 'Original / résultat', es: 'Original / resultado', pt: 'Original / resultado', it: 'Originale / risultato'), style: display(19, FontWeight.w700, color: c.ink))),
                DsLink(
                  label: tr(zh: '切换布局', en: 'Toggle layout', zht: '切換版面', ja: 'レイアウト切替', ko: '레이아웃 전환', de: 'Ansicht wechseln', fr: 'Changer la disposition', es: 'Cambiar vista', pt: 'Alternar layout', it: 'Cambia layout'),
                  onPressed: () => setState(() => _sideBySide = !_sideBySide),
                ),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(DsRadius.card),
                child: AspectRatio(
                  aspectRatio: aspect.toDouble(),
                  child: _sideBySide
                      ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(child: Stack(fit: StackFit.expand, children: [img(r.source.path), Positioned(left: 8, top: 8, child: _Tag(tr(zh: '原图', en: 'Before', zht: '原圖', ja: '処理前', ko: '전', de: 'Vorher', fr: 'Avant', es: 'Antes', pt: 'Antes', it: 'Prima')))])),
                          Container(width: 2, color: c.bg),
                          Expanded(child: Stack(fit: StackFit.expand, children: [img(r.outputPath!), Positioned(right: 8, top: 8, child: _Tag(tr(zh: '处理后', en: 'After', zht: '處理後', ja: '処理後', ko: '후', de: 'Nachher', fr: 'Après', es: 'Después', pt: 'Depois', it: 'Dopo')))])),
                        ])
                      : LayoutBuilder(
                          builder: (context, box) => GestureDetector(
                            onHorizontalDragUpdate: (d) => setState(() => _split = (_split + d.delta.dx / box.maxWidth).clamp(0.02, 0.98)),
                            onTapDown: (d) => setState(() => _split = (d.localPosition.dx / box.maxWidth).clamp(0.02, 0.98)),
                            child: Stack(fit: StackFit.expand, children: [
                              Image.file(File(r.outputPath!), fit: BoxFit.cover, cacheWidth: cw),
                              ClipRect(clipper: _LeftClipper(_split), child: Image.file(File(r.source.path), fit: BoxFit.cover, cacheWidth: cw)),
                              Positioned(left: box.maxWidth * _split - 1, top: 0, bottom: 0, child: Container(width: 2, color: Colors.white)),
                              Positioned(
                                left: box.maxWidth * _split - 18,
                                top: box.maxHeight / 2 - 18,
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  color: Colors.white,
                                  child: Icon(Icons.tune, color: c.ink, size: 20),
                                ),
                              ),
                              Positioned(left: 8, top: 8, child: _Tag(tr(zh: '原图', en: 'Before', zht: '原圖', ja: '処理前', ko: '전', de: 'Vorher', fr: 'Avant', es: 'Antes', pt: 'Antes', it: 'Prima'))),
                              Positioned(right: 8, top: 8, child: _Tag(tr(zh: '处理后', en: 'After', zht: '處理後', ja: '処理後', ko: '후', de: 'Nachher', fr: 'Après', es: 'Después', pt: 'Depois', it: 'Dopo'))),
                            ]),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 18),
              row(tr(zh: '大小', en: 'Size', zht: '大小', ja: 'サイズ', ko: '용량', de: 'Größe', fr: 'Taille', es: 'Tamaño', pt: 'Tamanho', it: 'Dimensione'), '${formatBytes(r.source.bytes)} → ${formatBytes(r.outputBytes ?? 0)}'),
              row(tr(zh: '像素', en: 'Pixels', zht: '像素', ja: 'ピクセル', ko: '픽셀', de: 'Pixel', fr: 'Pixels', es: 'Píxeles', pt: 'Pixels', it: 'Pixel'), '${r.source.width}×${r.source.height} → ${r.outputWidth ?? '?'}×${r.outputHeight ?? '?'}'),
              row(tr(zh: '格式', en: 'Format', zht: '格式', ja: '形式', ko: '형식', de: 'Format', fr: 'Format', es: 'Formato', pt: 'Formato', it: 'Formato'), '${r.source.shownFormat.label} → ${(r.outputFormat ?? r.source.shownFormat).label}'),
              const SizedBox(height: 16),
              Text(
                tr(zh: '拖动分界线或切换并排;双指缩放查看细节。分享的图片不会附上文件名。', en: 'Swipe the divider or toggle side-by-side. Pinch to inspect; filenames are not added to shared images.', zht: '拖曳分隔線或切換為並排;雙指縮放查看細節。分享的圖片不會附上檔名。', ja: '境界線をドラッグするか横並びに切り替え。ピンチで拡大できます。共有画像にファイル名は付きません。', ko: '구분선을 끌거나 나란히 보기로 전환하세요. 두 손가락으로 확대할 수 있습니다. 공유 이미지에는 파일 이름이 붙지 않습니다.', de: 'Trennlinie ziehen oder nebeneinander anzeigen. Zum Prüfen zoomen; geteilte Bilder enthalten keine Dateinamen.', fr: 'Faites glisser le séparateur ou passez en côte à côte. Pincez pour zoomer ; les images partagées ne portent pas de nom de fichier.', es: 'Desliza el divisor o cambia a vista lado a lado. Pellizca para ampliar; las imágenes compartidas no llevan nombre de archivo.', pt: 'Arraste o divisor ou alterne para lado a lado. Use o gesto de pinça para ampliar; imagens compartilhadas não levam o nome do arquivo.', it: 'Trascina il divisore o passa all’affiancato. Pizzica per ingrandire; le immagini condivise non includono il nome del file.'),
                style: sys(12, FontWeight.w400, height: 18, color: c.muted),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
            child: DsButton(label: tr(zh: '返回批处理结果', en: 'Back to batch results', zht: '返回批次結果', ja: '一括結果に戻る', ko: '일괄 결과로 돌아가기', de: 'Zurück zu den Ergebnissen', fr: 'Retour aux résultats', es: 'Volver a los resultados', pt: 'Voltar aos resultados', it: 'Torna ai risultati'), secondary: true, onPressed: () => Navigator.of(context).pop()),
          ),
        ),
      ]),
    );
  }
}

/// Decode the two compare images at screen width, not at full resolution
/// (a pair of 48 MP originals decoded raw is a jetsam kill).
int _compareCacheWidth(BuildContext context) =>
    (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round();

class _LeftClipper extends CustomClipper<Rect> {
  const _LeftClipper(this.frac);
  final double frac;
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * frac, size.height);
  @override
  bool shouldReclip(_LeftClipper old) => old.frac != frac;
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        color: DsColors.of(context).soft,
        child: Text(label, style: sys(10, FontWeight.w600, color: DsColors.of(context).accent)),
      );
}

/// 360×450 summary card → 1080×1350 at 3×: what was saved, no file names.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.results});
  final List<JobResult> results;

  @override
  Widget build(BuildContext context) {
    const c = DsColors.light;
    final ok = results.where((r) => r.ok).toList();
    final before = ok.fold<int>(0, (a, r) => a + r.source.bytes);
    final after = ok.fold<int>(0, (a, r) => a + (r.outputBytes ?? r.source.bytes));
    final saved = before - after;
    final pct = before == 0 ? 0 : (saved / before * 100).round();
    return Theme(
      data: Theme.of(context).copyWith(extensions: const [DsColors.light]),
      child: Material(
        color: c.bg,
        child: Container(
          width: 360,
          height: 450,
          padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PicWorks', style: display(16, FontWeight.w600, color: c.muted)),
            const SizedBox(height: 18),
            Text(
              saved > 0 ? tr(zh: '省下 ${formatBytes(saved)}', en: '${formatBytes(saved)} saved', zht: '省下 ${formatBytes(saved)}', ja: '${formatBytes(saved)} 削減', ko: '${formatBytes(saved)} 절약', de: '${formatBytes(saved)} gespart', fr: '${formatBytes(saved)} gagnés', es: '${formatBytes(saved)} ahorrados', pt: '${formatBytes(saved)} economizados', it: '${formatBytes(saved)} risparmiati') : tr(zh: '完成 ${ok.length} 张', en: '${ok.length} done', zht: '完成 ${ok.length} 張', ja: '${ok.length}枚完了', ko: '${ok.length}장 완료', de: '${ok.length} fertig', fr: '${ok.length} ${ok.length <= 1 ? 'terminée' : 'terminées'}', es: '${ok.length} ${ok.length == 1 ? 'lista' : 'listas'}', pt: '${ok.length} ${ok.length == 1 ? 'pronta' : 'prontas'}', it: '${ok.length} ${ok.length == 1 ? 'completata' : 'completate'}'),
              style: display(34, FontWeight.w700, height: 38, color: c.ink, tabular: true),
            ),
            const SizedBox(height: 8),
            Text(
              tr(zh: '${ok.length} 张 · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct%' : ''}',
                  en: '${ok.length} ${ok.length == 1 ? 'photo' : 'photos'} · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct%' : ''}',
                  zht: '${ok.length} 張 · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct%' : ''}',
                  ja: '${ok.length}枚 · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct%' : ''}',
                  ko: '${ok.length}장 · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct%' : ''}',
                  de: '${ok.length} ${ok.length == 1 ? 'Foto' : 'Fotos'} · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct %' : ''}',
                  fr: '${ok.length} ${ok.length <= 1 ? 'photo' : 'photos'} · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct %' : ''}',
                  es: '${ok.length} ${ok.length == 1 ? 'foto' : 'fotos'} · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct %' : ''}',
                  pt: '${ok.length} ${ok.length == 1 ? 'foto' : 'fotos'} · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct%' : ''}',
                  it: '${ok.length} foto · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct%' : ''}'),
              style: sys(13, FontWeight.w400, color: c.muted, tabular: true),
            ),
            const Spacer(),
            ByteBars(pairs: [for (final r in ok.take(5)) (r.source.bytes, r.outputBytes ?? r.source.bytes)]),
            const Spacer(),
            Text(tr(zh: '在手机上离线处理 · 原图未改动', en: 'Processed offline on the phone · originals unchanged', zht: '在手機上離線處理 · 原圖未更動', ja: 'スマホ上でオフライン処理 · 元の写真はそのまま', ko: '휴대폰에서 오프라인 처리 · 원본은 그대로', de: 'Offline auf dem Handy bearbeitet · Originale unverändert', fr: 'Traité hors ligne sur le téléphone · originaux intacts', es: 'Procesado sin conexión en el móvil · originales intactos', pt: 'Processado offline no celular · originais intactos', it: 'Elaborato offline sul telefono · originali intatti'),
                style: sys(10, FontWeight.w400, color: c.muted)),
          ]),
        ),
      ),
    );
  }
}
