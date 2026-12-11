import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/l10n.dart';
import 'compare_slider.dart';
import 'job_runner.dart';
import 'media.dart';
import 'models.dart';
import 'options.dart';
import 'pro.dart';
import 'store.dart';
import 'ui/ds_tokens.dart';
import 'ui/ds_widgets.dart';

/// The before/after view for one result, with save / share / delete.
class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.record,
    required this.store,
    required this.fresh,
  });

  final LiftRecord record;
  final PhotoLiftStore store;
  /// Just produced (title says so) vs. opened from history.
  final bool fresh;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

enum _View { compare, zoom }

class _ResultScreenState extends State<ResultScreen> {
  _View _view = _View.compare;
  bool _busy = false;
  /// The compare divider sweeps once per visit, not every time the user
  /// flips between compare and zoom.
  bool _swept = false;

  LiftRecord get r => widget.record;
  File get _out => File(widget.store.outputPath(r));
  File get _src => File(widget.store.sourcePath(r));

  void _snack(String msg, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), action: action));
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final stamp = r.createdAt.toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first;
      await MediaBridge.saveToGallery(_out.path, displayName: 'PixelLift_${stamp}_${r.scale}x.${r.format.ext}');
      if (!mounted) return;
      _snack(tr(zh: '已保存到相册', en: 'Saved to Photos', zht: '已儲存到相簿', ja: '写真に保存しました', es: 'Guardado en Fotos', pt: 'Salvo em Fotos', de: 'In Fotos gesichert', fr: 'Enregistré dans Photos', ko: '사진에 저장했습니다', it: 'Salvata in Foto'));
    } on MediaException catch (e) {
      if (!mounted) return;
      if (e.code == 'permission_denied') {
        _snack(
          tr(zh: '没有写入相册的权限,请在系统设置里允许「添加照片」。',
              en: 'Permission to add to Photos was denied — allow "Add Photos" in Settings.', zht: '沒有寫入相簿的權限，請在系統設定裡允許「加入照片」。', ja: '写真への追加が許可されていません。設定で「写真を追加」を許可してください。', es: 'Se denegó el permiso para añadir a Fotos: permite "Añadir fotos" en Ajustes.', pt: 'A permissão para adicionar a Fotos foi negada — permita "Adicionar fotos" em Ajustes.', de: 'Die Berechtigung zum Hinzufügen zu Fotos wurde verweigert – erlaube „Fotos hinzufügen“ in den Einstellungen.', fr: 'L\'autorisation d\'ajouter à Photos a été refusée — autorisez « Ajouter des photos » dans Réglages.', ko: '사진에 추가할 권한이 거부되었습니다. 설정에서 "사진 추가"를 허용하세요.', it: 'Il permesso di aggiungere a Foto è stato negato: consenti "Aggiungi foto" nelle Impostazioni.'),
          action: SnackBarAction(
              label: tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', es: 'Ajustes', pt: 'Ajustes', de: 'Einstellungen', fr: 'Réglages', ko: '설정', it: 'Impostazioni'), onPressed: MediaBridge.openSettings),
        );
      } else {
        _snack(describeUpscaleError(e));
      }
    } catch (e) {
      if (mounted) _snack(describeUpscaleError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(BuildContext btnContext) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // iPad presents the share sheet as a popover and needs an origin rect.
      final box = btnContext.findRenderObject() as RenderBox?;
      final origin = box != null && box.hasSize
          ? box.localToGlobal(Offset.zero) & box.size
          : null;
      await SharePlus.instance.share(ShareParams(
        files: [XFile(_out.path, mimeType: switch (r.format) {
          OutputFormat.png => 'image/png',
          OutputFormat.heic => 'image/heic',
          OutputFormat.jpeg => 'image/jpeg',
        })],
        sharePositionOrigin: origin,
      ));
    } catch (e) {
      if (mounted) _snack(tr(zh: '分享失败:$e', en: 'Share failed: $e', zht: '分享失敗：$e', ja: '共有に失敗しました：$e', es: 'No se pudo compartir: $e', pt: 'Falha ao compartilhar: $e', de: 'Teilen fehlgeschlagen: $e', fr: 'Échec du partage : $e', ko: '공유하지 못했습니다: $e', it: 'Condivisione non riuscita: $e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final c = DsColors.of(context);
    final ok = await dsSheet<bool>(
      context,
      title: tr(zh: '删除这条记录?', en: 'Delete this result?', zht: '刪除這筆紀錄？', ja: 'この結果を削除しますか？', es: '¿Eliminar este resultado?', pt: 'Excluir este resultado?', de: 'Dieses Ergebnis löschen?', fr: 'Supprimer ce résultat ?', ko: '이 결과를 삭제할까요?', it: 'Eliminare questo risultato?'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr(
          zh: '会删除应用内的原图副本和修复结果;已保存到相册的照片不受影响。',
          en: 'Removes the in-app source copy and result; anything already saved to Photos stays.', zht: '會刪除應用內的原圖副本和修復結果；已儲存到相簿的照片不受影響。', ja: 'アプリ内の元画像のコピーと結果を削除します。写真に保存済みのものは残ります。', es: 'Elimina la copia original y el resultado de la app; lo que ya guardaste en Fotos se queda.', pt: 'Remove a cópia original e o resultado do app; o que já foi salvo em Fotos fica.', de: 'Entfernt die App-Kopie des Originals und das Ergebnis; bereits in Fotos Gesichertes bleibt.', fr: 'Supprime la copie d\'origine et le résultat dans l\'app ; ce qui est déjà dans Photos reste.', ko: '앱 안의 원본 사본과 결과를 삭제합니다. 이미 사진 앱에 저장한 사진은 그대로 남습니다.', it: 'Elimina la copia dell’originale e il risultato nell’app; ciò che è già in Foto resta.'), style: sys(15, FontWeight.w400, height: 21, color: c.muted)),
        const SizedBox(height: 20),
        DsButton(label: tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', es: 'Eliminar', pt: 'Excluir', de: 'Löschen', fr: 'Supprimer', ko: '삭제', it: 'Elimina'), danger: true, secondary: true, onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 10),
        DsButton(label: tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', es: 'Cancelar', pt: 'Cancelar', de: 'Abbrechen', fr: 'Annuler', ko: '취소', it: 'Annulla'), onPressed: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (ok != true || !mounted) return;
    await widget.store.deleteRecord(r);
    if (mounted) Navigator.of(context).pop();
  }

  /// Share choice: the app-branded 1080×1350 before/after card (no file
  /// name, EXIF, GPS or dates) or, deliberately, the full-resolution result.
  Future<void> _shareMenu(BuildContext btnContext) async {
    final c = DsColors.of(context);
    final choice = await dsSheet<int>(
      context,
      title: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', es: 'Compartir', pt: 'Compartilhar', de: 'Teilen', fr: 'Partager', ko: '공유', it: 'Condividi'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        DsRow(
          title: tr(zh: '前后对比卡片', en: 'Before / after card', zht: '前後對比卡片', ja: 'ビフォー・アフターカード', es: 'Tarjeta antes / después', pt: 'Cartão antes / depois', de: 'Vorher/Nachher-Karte', fr: 'Carte avant / après', ko: '전후 비교 카드', it: 'Scheda prima / dopo'),
          subtitle: tr(zh: '1080 × 1350 · 不含文件名、位置和拍摄日期', en: '1080 × 1350 · no file name, location or dates', zht: '1080 × 1350 · 不含檔名、位置和拍攝日期', ja: '1080 × 1350 · ファイル名・位置・日付なし', es: '1080 × 1350 · sin nombre, ubicación ni fechas', pt: '1080 × 1350 · sem nome, local ou datas', de: '1080 × 1350 · ohne Dateiname, Ort oder Datum', fr: '1080 × 1350 · sans nom, lieu ni dates', ko: '1080 × 1350 · 파일 이름, 위치, 날짜 없음', it: '1080 × 1350 · senza nome file, luogo o date'),
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () => Navigator.pop(ctx, 1),
        ),
        DsRow(
          title: tr(zh: '完整分辨率照片', en: 'Full-resolution photo', zht: '完整解析度照片', ja: 'フル解像度の写真', es: 'Foto en resolución completa', pt: 'Foto em resolução completa', de: 'Foto in voller Auflösung', fr: 'Photo en pleine résolution', ko: '원본 해상도 사진', it: 'Foto a piena risoluzione'),
          subtitle: '${r.outWidth} × ${r.outHeight} ${r.format.label}',
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () => Navigator.pop(ctx, 2),
        ),
      ]),
    );
    if (!mounted || !btnContext.mounted) return;
    if (choice == 2) {
      await _share(btnContext);
    } else if (choice == 1) {
      await _shareCard();
    }
  }

  final GlobalKey _cardKey = GlobalKey();

  Future<void> _shareCard() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final overlay = Overlay.of(context);
      final entry = OverlayEntry(
        builder: (_) => Positioned(
          left: -2000,
          top: 0,
          child: RepaintBoundary(key: _cardKey, child: _ShareCard(before: _src, after: _out, scale: r.scale)),
        ),
      );
      overlay.insert(entry);
      final ui.Image image;
      try {
        // Let both images decode before capturing.
        await precacheImage(ResizeImage(FileImage(_src), width: 1080), context);
        if (!mounted) return;
        await precacheImage(ResizeImage(FileImage(_out), width: 1080), context);
        await Future<void>.delayed(const Duration(milliseconds: 120));
        await WidgetsBinding.instance.endOfFrame;
        final boundary = _cardKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
        image = await boundary.toImage(pixelRatio: 3);
      } finally {
        entry.remove();
      }
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/pixellift-before-after.png');
      await f.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')]));
    } catch (e) {
      if (mounted) _snack(tr(zh: '分享失败:$e', en: 'Share failed: $e', zht: '分享失敗：$e', ja: '共有に失敗しました：$e', es: 'No se pudo compartir: $e', pt: 'Falha ao compartilhar: $e', de: 'Teilen fehlgeschlagen: $e', fr: 'Échec du partage : $e', ko: '공유하지 못했습니다: $e', it: 'Condivisione non riuscita: $e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final aspect = r.outWidth > 0 && r.outHeight > 0 ? r.outWidth / r.outHeight : 4 / 3;
    final missing = !_out.existsSync();
    final secs = r.elapsedMs / 1000;
    final cjk = isZhLocale || AppLanguage.effectiveCode == 'ja';
    final ko = AppLanguage.effectiveCode == 'ko';
    final time = secs < 60
        ? (cjk ? '${secs.round()} 秒' : ko ? '${secs.round()}초' : '${secs.round()} s')
        : (cjk
            ? '${secs ~/ 60} 分 ${(secs % 60).round()} 秒'
            : ko
                ? '${secs ~/ 60}분 ${(secs % 60).round()}초'
                : '${secs ~/ 60}m ${(secs % 60).round()}s');
    Widget row(String k, String v) => Container(
          constraints: const BoxConstraints(minHeight: 46),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            Expanded(child: Text(k, style: sys(14, FontWeight.w500, color: c.ink))),
            Flexible(child: Text(v, textAlign: TextAlign.right, style: sys(14, FontWeight.w400, color: c.ink, tabular: true))),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: widget.fresh
            ? tr(zh: '修复完成', en: 'Restored photo', zht: '修復完成', ja: '復元した写真', es: 'Foto restaurada', pt: 'Foto restaurada', de: 'Restauriertes Foto', fr: 'Photo restaurée', ko: '복원한 사진', it: 'Foto restaurata')
            : tr(zh: '修复结果', en: 'Restored photo', zht: '修復結果', ja: '復元した写真', es: 'Foto restaurada', pt: 'Foto restaurada', de: 'Restauriertes Foto', fr: 'Photo restaurée', ko: '복원한 사진', it: 'Foto restaurata'),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                if (missing)
                  _MissingCard()
                else if (_view == _View.compare)
                  CompareSlider(
                    before: _src,
                    after: _out,
                    aspectRatio: aspect.clamp(0.75, 2.0),
                    autoSweep: !_swept,
                    onSweepEnd: () => _swept = true,
                    afterLabel: tr(zh: '${r.scale}x 修复', en: '${r.scale}x restored', zht: '${r.scale}x 修復', ja: '${r.scale}x 復元', es: '${r.scale}x restaurada', pt: '${r.scale}x restaurada', de: '${r.scale}x restauriert', fr: '${r.scale}x restaurée', ko: '${r.scale}x 복원', it: '${r.scale}x restaurata'),
                    loupeSize: Size(r.outWidth.toDouble(), r.outHeight.toDouble()),
                  )
                else
                  _ZoomView(file: _out, aspectRatio: aspect.clamp(0.75, 2.0)),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(
                    child: Text(tr(zh: '对比细节', en: 'Compare the detail', zht: '對比細節', ja: '細部を比べる', es: 'Compara el detalle', pt: 'Compare o detalhe', de: 'Details vergleichen', fr: 'Comparez le détail', ko: '디테일 비교', it: 'Confronta i dettagli'),
                        style: display(18, FontWeight.w600, color: c.ink)),
                  ),
                  if (!missing)
                    DsLink(
                      label: _view == _View.compare
                          ? tr(zh: '放大', en: 'Zoom', zht: '放大', ja: 'ズーム', es: 'Zoom', pt: 'Zoom', de: 'Zoom', fr: 'Zoom', ko: '확대', it: 'Zoom')
                          : tr(zh: '对比', en: 'Compare', zht: '對比', ja: '比較', es: 'Comparar', pt: 'Comparar', de: 'Vergleichen', fr: 'Comparer', ko: '비교', it: 'Confronta'),
                      trailingIcon: _view == _View.compare ? Icons.add : Icons.compare_outlined,
                      onPressed: () => setState(() => _view = _view == _View.compare ? _View.zoom : _View.compare),
                    ),
                ]),
                const SizedBox(height: 6),
                Text(
                  _view == _View.compare
                      ? tr(zh: '拖动分界线。放大镜按 100% 对比原图和修复后的细节。', en: 'Drag the split. The loupe compares original pixels and restored detail at 100%.', zht: '拖動分界線。放大鏡按 100% 對比原圖和修復後的細節。', ja: '境界線をドラッグ。ルーペは元画像と復元後の細部を 100% で比べます。', es: 'Arrastra la división. La lupa compara píxeles originales y detalle restaurado al 100%.', pt: 'Arraste a divisão. A lupa compara pixels originais e o detalhe restaurado a 100%.', de: 'Zieh die Trennlinie. Die Lupe vergleicht Original-Pixel und restaurierte Details bei 100 %.', fr: 'Faites glisser la séparation. La loupe compare pixels d’origine et détail restauré à 100 %.', ko: '경계선을 끌어 보세요. 돋보기는 원본 픽셀과 복원된 디테일을 100%로 비교합니다.', it: 'Trascina la divisione. La lente confronta i pixel originali e i dettagli restaurati al 100%.')
                      : tr(zh: '双指缩放查看细节', en: 'Pinch to inspect the detail', zht: '雙指縮放查看細節', ja: 'ピンチで細部を確認', es: 'Pellizca para ver los detalles', pt: 'Faça pinça para ver os detalhes', de: 'Zum Prüfen der Details aufziehen', fr: 'Pincez pour inspecter les détails', ko: '두 손가락으로 확대해 디테일을 확인하세요', it: 'Pizzica per esaminare i dettagli'),
                  style: sys(12, FontWeight.w400, height: 18, color: c.muted),
                ),
                const SizedBox(height: 14),
                if (r.engine == EngineKind.dartFallback) ...[
                  DsNote(icon: Icons.info_outline, text: tr(
                  zh: '这次用的是基础放大(此设备上 AI 引擎不可用),效果会弱于 AI 修复。',
                  en: 'This result used basic resampling — the AI engine is not available on this device, so it is weaker than an AI restore.', zht: '這次用的是基礎放大（此裝置上 AI 引擎無法使用），效果會弱於 AI 修復。', ja: '今回は標準の拡大を使いました（この端末では AI エンジンが使えません）。AI 復元より効果は控えめです。', es: 'Este resultado usó ampliación básica: el motor de IA no está disponible en este dispositivo, así que el efecto es menor que con IA.', pt: 'Este resultado usou ampliação básica — o motor de IA não está disponível neste aparelho, então o efeito é menor que com IA.', de: 'Dieses Ergebnis nutzt einfaches Skalieren – die KI-Engine ist auf diesem Gerät nicht verfügbar, daher schwächer als eine KI-Restaurierung.', fr: 'Ce résultat utilise un agrandissement simple — le moteur d\'IA n\'est pas disponible sur cet appareil, l\'effet est donc moindre.', ko: '이 결과는 기본 확대를 사용했습니다. 이 기기에서 AI 엔진을 쓸 수 없어 AI 복원보다 효과가 약합니다.', it: 'Questo risultato usa un ingrandimento semplice: il motore di IA non è disponibile su questo dispositivo, quindi l’effetto è minore.')),
                  const SizedBox(height: 10),
                ],
                row(tr(zh: '放大 / 降噪', en: 'Scale / denoise', zht: '放大 / 降噪', ja: '倍率 / ノイズ除去', es: 'Escala / ruido', pt: 'Escala / ruído', de: 'Skalierung / Entrauschen', fr: 'Échelle / débruitage', ko: '확대 / 노이즈 제거', it: 'Scala / rumore'), '${r.scale}x / ${r.denoise.label}'),
                row(tr(zh: '输出', en: 'Output', zht: '輸出', ja: '出力', es: 'Salida', pt: 'Saída', de: 'Ausgabe', fr: 'Sortie', ko: '출력', it: 'Uscita'), '${r.outWidth} × ${r.outHeight} · ${r.format.label}'),
                row(tr(zh: '可清晰打印', en: 'Prints sharp up to', zht: '可清晰列印', ja: 'きれいに印刷できる大きさ', es: 'Imprime nítido hasta', pt: 'Imprime nítido até', de: 'Scharf druckbar bis', fr: 'Impression nette jusqu’à', ko: '선명하게 인쇄 가능한 크기', it: 'Stampa nitida fino a'), printSize(r.outWidth, r.outHeight)),
                if (r.faces > 0 || r.colorized || r.mode != LiftMode.photo)
                  row(
                    tr(zh: '额外处理', en: 'Also done', zht: '額外處理', ja: 'その他の処理', es: 'Además', pt: 'Também', de: 'Außerdem', fr: 'Aussi', ko: '추가 처리', it: 'Inoltre'),
                    [
                      if (r.mode != LiftMode.photo) r.mode.label,
                      if (r.faces > 0) tr(zh: '修复 ${r.faces} 张脸', en: '${r.faces} face${r.faces == 1 ? '' : 's'} restored', zht: '修復 ${r.faces} 張臉', ja: '顔 ${r.faces} 人を補正', es: '${r.faces} rostro(s)', pt: '${r.faces} rosto(s)', de: '${r.faces} Gesicht(er)', fr: '${r.faces} visage(s)', ko: '얼굴 ${r.faces}개 보정', it: r.faces == 1 ? '1 volto restaurato' : '${r.faces} volti restaurati'),
                      if (r.colorized) tr(zh: '已上色', en: 'colorized', zht: '已上色', ja: 'カラー化', es: 'coloreada', pt: 'colorida', de: 'koloriert', fr: 'colorisée', ko: '컬러화됨', it: 'colorata'),
                    ].join(' · '),
                  ),
                row(tr(zh: '引擎 / 用时', en: 'Engine / time', zht: '引擎 / 用時', ja: 'エンジン / 時間', es: 'Motor / tiempo', pt: 'Motor / tempo', de: 'Engine / Dauer', fr: 'Moteur / durée', ko: '엔진 / 시간', it: 'Motore / tempo'), '${r.engine.label} · $time'),
                if (r.tagged && !widget.store.pro) ...[
                  const SizedBox(height: 14),
                  DsNote(icon: Icons.sell_outlined, text: tr(
                  zh: '右下角有一个小小的 PixelLift 标签。升级 Pro 后不再添加。',
                  en: 'A small PixelLift tag sits in the bottom-right corner. Pro results carry no tag.', zht: '右下角有一個小小的 PixelLift 標籤。升級 Pro 後不再添加。', ja: '右下に小さな PixelLift ロゴが入っています。Pro では入りません。', es: 'Hay una pequeña marca PixelLift en la esquina inferior derecha. Los resultados Pro no la llevan.', pt: 'Há uma pequena marca PixelLift no canto inferior direito. Os resultados Pro não têm marca.', de: 'Unten rechts sitzt ein kleines PixelLift-Zeichen. Pro-Ergebnisse haben keins.', fr: 'Une petite marque PixelLift figure en bas à droite. Les résultats Pro n\'en ont pas.', ko: '오른쪽 아래에 작은 PixelLift 표시가 있습니다. Pro 결과에는 표시가 없습니다.', it: 'In basso a destra c’è un piccolo marchio PixelLift. I risultati Pro non lo hanno.')),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: DsLink(
                      label: tr(zh: '了解 Pro', en: 'About Pro', zht: '了解 Pro', ja: 'Pro について', es: 'Sobre Pro', pt: 'Sobre o Pro', de: 'Über Pro', fr: 'À propos de Pro', ko: 'Pro 알아보기', it: 'Info su Pro'),
                      onPressed: () => showProSheet(context, store: widget.store),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(children: [
                  DsLink(
                    label: tr(zh: '删除这次修复', en: 'Delete restoration', zht: '刪除這次修復', ja: 'この復元を削除', es: 'Eliminar restauración', pt: 'Excluir restauração', de: 'Restaurierung löschen', fr: 'Supprimer la restauration', ko: '이 복원 삭제', it: 'Elimina restauro'),
                    icon: Icons.delete_outline,
                    color: c.danger,
                    onPressed: _busy ? null : _delete,
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(tr(zh: '相册里的原图保留', en: 'Original stays in Photos', zht: '相簿裡的原圖保留', ja: '写真の元画像は残ります', es: 'El original sigue en Fotos', pt: 'O original fica em Fotos', de: 'Original bleibt in Fotos', fr: 'L’original reste dans Photos', ko: '사진 앱의 원본은 그대로', it: 'L’originale resta in Foto'),
                        textAlign: TextAlign.right, style: sys(11, FontWeight.w400, color: c.muted)),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(
                  tr(zh: '对比画面只是预览,保存和分享使用完整分辨率。', en: 'The comparison is a preview. Save and Share use full-resolution output.', zht: '對比畫面只是預覽，儲存和分享使用完整解析度。', ja: '比較画面はプレビューです。保存と共有はフル解像度で行います。', es: 'La comparación es una vista previa. Guardar y Compartir usan la resolución completa.', pt: 'A comparação é uma prévia. Salvar e Compartilhar usam a resolução completa.', de: 'Der Vergleich ist eine Vorschau. Sichern und Teilen nutzen die volle Auflösung.', fr: 'La comparaison est un aperçu. Enregistrer et Partager utilisent la pleine résolution.', ko: '비교 화면은 미리보기입니다. 저장과 공유는 원본 해상도로 합니다.', it: 'Il confronto è un’anteprima. Salva e Condividi usano la piena risoluzione.'),
                  style: sys(11, FontWeight.w400, color: c.muted),
                ),
              ],
            ),
          ),
          if (!missing)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Row(children: [
                Expanded(
                  child: DsButton(
                    label: tr(zh: '保存到相册', en: 'Save to Photos', zht: '儲存到相簿', ja: '写真に保存', es: 'Guardar en Fotos', pt: 'Salvar em Fotos', de: 'In Fotos sichern', fr: 'Enregistrer dans Photos', ko: '사진에 저장', it: 'Salva in Foto'),
                    onPressed: _busy ? null : _save,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Builder(
                    builder: (btnCtx) => DsButton(
                      label: tr(zh: '分享照片', en: 'Share photo', zht: '分享照片', ja: '写真を共有', es: 'Compartir foto', pt: 'Compartilhar foto', de: 'Foto teilen', fr: 'Partager la photo', ko: '사진 공유', it: 'Condividi foto'),
                      icon: defaultTargetPlatform == TargetPlatform.iOS
                          ? Icons.ios_share
                          : Icons.share_outlined,
                      secondary: true,
                      onPressed: _busy ? null : () => _shareMenu(btnCtx),
                    ),
                  ),
                ),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: DsLink(
              label: tr(zh: '修复另一张照片', en: 'Restore another photo', zht: '修復另一張照片', ja: '別の写真を復元', es: 'Restaurar otra foto', pt: 'Restaurar outra foto', de: 'Weiteres Foto restaurieren', fr: 'Restaurer une autre photo', ko: '다른 사진 복원', it: 'Restaura un’altra foto'),
              onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
            ),
          ),
        ]),
      ),
    );
  }
}

/// 360×450 card captured at 3× → 1080×1350: original | restored, branded,
/// nothing personal on it.
class _ShareCard extends StatelessWidget {
  const _ShareCard({required this.before, required this.after, required this.scale});
  final File before, after;
  final int scale;

  @override
  Widget build(BuildContext context) {
    const c = DsColors.light;
    return Material(
      color: c.bg,
      child: SizedBox(
        width: 360,
        height: 450,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PixelLift', style: display(18, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 16),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DsRadius.card),
                // Same geometry for both: the original fills the card and
                // is clipped at the middle over the restored photo.
                child: Stack(fit: StackFit.expand, children: [
                  Image.file(after, fit: BoxFit.cover, cacheWidth: 1080),
                  ClipRect(
                    clipper: const _HalfClipper(),
                    child: Image.file(before, fit: BoxFit.cover, cacheWidth: 1080),
                  ),
                  Center(child: SizedBox(width: 2, height: double.infinity, child: ColoredBox(color: c.accent))),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text(tr(zh: '原图', en: 'Original', zht: '原圖', ja: '元画像', es: 'Original', pt: 'Original', de: 'Original', fr: 'Original', ko: '원본', it: 'Originale'), style: sys(12, FontWeight.w500, color: c.muted))),
              Text(tr(zh: '${scale}x 修复', en: '${scale}x restored', zht: '${scale}x 修復', ja: '${scale}x 復元', es: '${scale}x restaurada', pt: '${scale}x restaurada', de: '${scale}x restauriert', fr: '${scale}x restaurée', ko: '${scale}x 복원', it: '${scale}x restaurata'), style: sys(12, FontWeight.w600, color: c.accent)),
            ]),
            const SizedBox(height: 8),
            Text(tr(zh: '在手机上离线修复', en: 'Restored offline on the phone', zht: '在手機上離線修復', ja: 'スマホ内でオフライン復元', es: 'Restaurada sin conexión en el móvil', pt: 'Restaurada offline no celular', de: 'Offline auf dem Handy restauriert', fr: 'Restaurée hors ligne sur le téléphone', ko: '휴대폰에서 오프라인으로 복원', it: 'Restaurata offline sul telefono'), style: sys(10, FontWeight.w400, color: c.muted)),
          ]),
        ),
      ),
    );
  }
}

class _ZoomView extends StatelessWidget {
  const _ZoomView({required this.file, required this.aspectRatio});
  final File file;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: ColoredBox(
        color: cs.surfaceContainerHighest,
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 6,
            // Up to 4096 px on the long side: enough for 6x zoom on a phone
            // without holding a 24 MP bitmap (~96 MB) in memory.
            child: Image(
              image: ResizeImage(FileImage(file), width: 4096, height: 4096, policy: ResizeImagePolicy.fit, allowUpscaling: false),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}

class _MissingCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
          color: cs.surfaceContainerLow, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          Icon(Icons.broken_image_outlined, size: 40, color: cs.onSurfaceVariant),
          const SizedBox(height: 10),
          Text(
            tr(zh: '结果文件已不存在(可能被系统清理)。可以删除这条记录。',
                en: 'The result file is gone (the system may have cleaned it up). You can delete this entry.', zht: '結果檔案已不存在（可能被系統清理）。可以刪除這筆紀錄。', ja: '結果ファイルが見つかりません（システムに削除された可能性があります）。この項目は削除できます。', es: 'El archivo del resultado ya no existe (puede que el sistema lo haya borrado). Puedes eliminar esta entrada.', pt: 'O arquivo do resultado não existe mais (o sistema pode tê-lo apagado). Você pode excluir esta entrada.', de: 'Die Ergebnisdatei ist weg (vielleicht vom System bereinigt). Du kannst diesen Eintrag löschen.', fr: 'Le fichier du résultat n\'existe plus (le système l\'a peut-être nettoyé). Vous pouvez supprimer cette entrée.', ko: '결과 파일이 없습니다(시스템이 정리했을 수 있습니다). 이 항목은 삭제할 수 있습니다.', it: 'Il file del risultato non c’è più (forse il sistema lo ha eliminato). Puoi eliminare questa voce.'),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _HalfClipper extends CustomClipper<Rect> {
  const _HalfClipper();
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width / 2, size.height);
  @override
  bool shouldReclip(_HalfClipper old) => false;
}

/// Largest print at 300 dpi (photo-lab quality), in inches and centimetres.
String printSize(int w, int h) {
  if (w <= 0 || h <= 0) return '—';
  final wi = w / 300, hi = h / 300;
  String f(double v) => v >= 10 ? v.round().toString() : v.toStringAsFixed(1);
  return '${f(wi)} × ${f(hi)} in · ${f(wi * 2.54)} × ${f(hi * 2.54)} cm';
}
