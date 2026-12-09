import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../app_theme.dart';
import '../engine/output.dart';
import '../engine/pipeline.dart';
import '../engine/stretch.dart';
import '../models.dart';
import '../store.dart';
import 'report_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';

/// The finished stack: a live preview, three tone controls, the report, and
/// the two ways out (Photos / Share).
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.store, required this.outcome});
  final AstroStore store;
  final StackOutcome outcome;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  StackPreview? _preview;
  ui.Image? _image;
  StretchParams _params = StretchParams.neutral;
  String? _loadError;

  Timer? _debounce;
  bool _rendering = false;
  bool _dirty = false;

  /// The JPEG written for the current [_params], reused when the user saves
  /// and then shares.
  String? _exportedPath;
  StretchParams? _exportedFor;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _image?.dispose();
    // The scratch directory belongs to this screen once the run handed over.
    final dir = File(widget.outcome.rawPath).parent;
    dir.delete(recursive: true).catchError((Object e) {
      debugPrint('result cleanup skipped: $e');
      return dir;
    });
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await buildPreview(widget.outcome);
      if (!mounted) return;
      setState(() {
        _preview = p;
        _params = autoStretch(p.stats);
      });
      await _render();
      unawaited(_keepForHome());
    } catch (e) {
      debugPrint('preview failed: $e');
      if (!mounted) return;
      setState(() => _loadError =
          '${tr(zh: '无法生成预览', en: 'Could not build the preview', zht: '無法產生預覽', ja: 'プレビューを作れませんでした', ko: '미리보기를 만들지 못했습니다', de: 'Vorschau konnte nicht erstellt werden', fr: 'Impossible de créer l’aperçu', es: 'No se pudo crear la vista previa', pt: 'Não foi possível criar a prévia', it: 'Impossibile creare l’anteprima')}: $e');
    }
  }

  /// The home screen shows the latest stack and its residual strip.
  Future<void> _keepForHome() async {
    final img = _image;
    if (img == null) return;
    try {
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      await widget.store.recordLast(data.buffer.asUint8List(), widget.outcome);
    } catch (e) {
      debugPrint('home preview skipped: $e');
    }
  }

  /// Re-apply the tone curve to the small preview. Cheap enough (about a
  /// megapixel) to stay on this isolate, guarded so a fast drag coalesces
  /// into one render instead of queuing dozens.
  Future<void> _render() async {
    final p = _preview;
    if (p == null) return;
    if (_rendering) {
      _dirty = true;
      return;
    }
    _rendering = true;
    try {
      final out = Uint8List(p.rgb.length);
      applyStretch(p.rgb, out, _params, p.stats.skyLevel);
      final image = await rgbToUiImage(out, p.width, p.height);
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = image;
      });
    } catch (e) {
      debugPrint('render failed: $e');
      // Without this the screen spins forever and both export buttons stay
      // disabled, with nothing on screen saying why.
      if (mounted) {
        setState(() => _loadError =
            '${tr(zh: '无法生成预览', en: 'Could not build the preview', zht: '無法產生預覽', ja: 'プレビューを作れませんでした', ko: '미리보기를 만들지 못했습니다', de: 'Vorschau konnte nicht erstellt werden', fr: 'Impossible de créer l’aperçu', es: 'No se pudo crear la vista previa', pt: 'Não foi possível criar a prévia', it: 'Impossibile creare l’anteprima')}: $e');
      }
    } finally {
      _rendering = false;
      if (_dirty) {
        _dirty = false;
        // The screen may have been popped while this render was in flight;
        // a follow-up render would then decode into a disposed state.
        if (mounted) unawaited(_render());
      }
    }
  }

  void _onParams(StretchParams p) {
    setState(() {
      _params = p;
      _exportedPath = null;
      _exportedFor = null;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 60), _render);
  }

  Future<String?> _ensureExported() async {
    if (_exportedPath != null && _exportedFor == _params) return _exportedPath;
    final p = _preview;
    if (p == null) return null;
    final dir = File(widget.outcome.rawPath).parent.path;
    final name = 'AstroPile_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final path = await exportJpeg(
      outcome: widget.outcome,
      params: _params,
      skyLevel: p.stats.skyLevel,
      outPath: '$dir/$name',
    );
    _exportedPath = path;
    _exportedFor = _params;
    return path;
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await _ensureExported();
      if (path == null) return;
      final outcome = await saveToPhotos(path);
      if (!mounted) return;
      if (outcome.saved) {
        showNotice(context, tr(zh: '已保存到相册', en: 'Saved to Photos', zht: '已儲存到相簿', ja: '写真に保存しました', ko: '사진에 저장했습니다', de: 'In Fotos gesichert', fr: 'Enregistrée dans Photos', es: 'Guardada en Fotos', pt: 'Salva em Fotos', it: 'Salvata in Foto'));
      } else {
        showNotice(
          context,
          outcome.error ?? tr(zh: '保存失败', en: 'Save failed', zht: '儲存失敗', ja: '保存できませんでした', ko: '저장하지 못했습니다', de: 'Sichern fehlgeschlagen', fr: 'Échec de l’enregistrement', es: 'No se pudo guardar', pt: 'Falha ao salvar', it: 'Salvataggio non riuscito'),
          action: outcome.permanentlyDenied
              ? SnackBarAction(
                  label: tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
                  onPressed: openSystemSettings,
                )
              : null,
        );
      }
    } catch (e) {
      debugPrint('save failed: $e');
      if (mounted) {
        showNotice(context, '${tr(zh: '保存失败', en: 'Save failed', zht: '儲存失敗', ja: '保存できませんでした', ko: '저장하지 못했습니다', de: 'Sichern fehlgeschlagen', fr: 'Échec de l’enregistrement', es: 'No se pudo guardar', pt: 'Falha ao salvar', it: 'Salvataggio non riuscito')}: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    final origin = shareOriginOf(context);
    setState(() => _busy = true);
    try {
      final path = await _ensureExported();
      if (path == null) return;
      final err = await shareFile(path, origin: origin);
      if (err != null && mounted) showNotice(context, err);
    } catch (e) {
      debugPrint('share failed: $e');
      if (mounted) showNotice(context, '${tr(zh: '分享失败', en: 'Share failed', zht: '分享失敗', ja: '共有できませんでした', ko: '공유하지 못했습니다', de: 'Teilen fehlgeschlagen', fr: 'Échec du partage', es: 'No se pudo compartir', pt: 'Falha ao compartilhar', it: 'Condivisione non riuscita')}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fullScreen() {
    final img = _image;
    if (img == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: InteractiveViewer(maxScale: 8, child: Center(child: RawImage(image: img, fit: BoxFit.contain))),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final o = widget.outcome;
    final failed = o.failedFrames;
    void report() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportScreen(outcome: o)));
    final firstDropped = o.reports.where((r) => !r.ok).firstOrNull;
    // Leaving mid-export would delete the run folder the JPEG is being
    // written from; hold the back gesture until the export is done.
    return PopScope(
      canPop: !_busy,
      child: _scaffold(context, c, o, failed, report, firstDropped),
    );
  }

  Widget _scaffold(BuildContext context, DsColors c, StackOutcome o, int failed, VoidCallback report, FrameReport? firstDropped) {
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '叠加结果', en: 'Stack result', zht: '疊加結果', ja: '合成結果', ko: '합성 결과', de: 'Ergebnis', fr: 'Résultat', es: 'Resultado', pt: 'Resultado', it: 'Risultato'),
        trailing: IconButton(
          tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
          onPressed: _preview == null || _busy ? null : _share,
          icon: Icon(Icons.ios_share, color: c.ink, size: 22),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                GestureDetector(
                  onTap: _fullScreen,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DsRadius.card),
                    child: AspectRatio(
                      aspectRatio: o.height == 0 ? 1 : (o.width / o.height).clamp(0.75, 1.6),
                      child: Container(
                        color: const Color(0xFF1B2023),
                        alignment: Alignment.center,
                        child: Stack(fit: StackFit.expand, children: [
                          if (_loadError != null)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(_loadError!, textAlign: TextAlign.center, style: sys(13, FontWeight.w400, color: AstroColors.bad)),
                              ),
                            )
                          else if (_image == null)
                            const Center(child: CircularProgressIndicator(color: AstroColors.aligned))
                          else
                            RawImage(image: _image, fit: BoxFit.cover),
                          if (_image != null)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
                                child: Text(tr(zh: '点击全屏', en: 'Tap for full screen', zht: '點一下全螢幕', ja: 'タップで全画面', ko: '탭하면 전체 화면', de: 'Tippen für Vollbild', fr: 'Toucher pour le plein écran', es: 'Toca para pantalla completa', pt: 'Toque para tela cheia', it: 'Tocca per schermo intero'), style: sys(10, FontWeight.w600, color: c.accent)),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Expanded(
                    child: Text(
                      tr(zh: '叠加 ${o.usedFrames} 张 · 丢弃 $failed 张', en: '${o.usedFrames} stacked · $failed dropped', zht: '疊加 ${o.usedFrames} 張 · 丟棄 $failed 張', ja: '${o.usedFrames} 枚合成 · $failed 枚除外', ko: '${o.usedFrames}장 합성 · $failed장 제외', de: '${o.usedFrames} gestapelt · $failed verworfen', fr: '${o.usedFrames} empilées · $failed écartées', es: '${o.usedFrames} apiladas · $failed descartadas', pt: '${o.usedFrames} empilhadas · $failed descartadas', it: '${o.usedFrames} impilate · $failed scartate'),
                      style: display(26, FontWeight.w600, color: c.ink, tabular: true),
                    ),
                  ),
                  DsLink(label: tr(zh: '查看报告', en: 'View report', zht: '查看報告', ja: 'レポートを見る', ko: '보고서 보기', de: 'Bericht ansehen', fr: 'Voir le rapport', es: 'Ver informe', pt: 'Ver relatório', it: 'Vedi rapporto'), onPressed: report),
                ]),
                const SizedBox(height: 4),
                Text('${stackModeLabel(o.mode)} · ${o.width} × ${o.height}', style: sys(12, FontWeight.w400, color: c.muted, tabular: true)),
                const SizedBox(height: 18),
                _Slider(
                  label: tr(zh: '黑点', en: 'Black point', zht: '黑點', ja: '黒レベル', ko: '블랙 포인트', de: 'Schwarzpunkt', fr: 'Point noir', es: 'Punto negro', pt: 'Ponto preto', it: 'Punto del nero'),
                  value: _params.black,
                  min: 0,
                  max: 0.9,
                  display: '${(_params.black * 100).toStringAsFixed(1)}%',
                  onChanged: (v) => _onParams(_params.copyWith(black: v)),
                ),
                _Slider(
                  label: tr(zh: '亮度', en: 'Brightness', zht: '亮度', ja: '明るさ', ko: '밝기', de: 'Helligkeit', fr: 'Luminosité', es: 'Brillo', pt: 'Brilho', it: 'Luminosità'),
                  value: _params.midtone,
                  min: 0.03,
                  max: 0.6,
                  display: '${(_params.midtone * 100).toStringAsFixed(0)}%',
                  onChanged: (v) => _onParams(_params.copyWith(midtone: v)),
                ),
                _Slider(
                  label: tr(zh: '饱和度', en: 'Saturation', zht: '飽和度', ja: '彩度', ko: '채도', de: 'Sättigung', fr: 'Saturation', es: 'Saturación', pt: 'Saturação', it: 'Saturazione'),
                  value: _params.saturation,
                  min: 0,
                  max: 2,
                  display: '${(_params.saturation * 100).round()}%',
                  onChanged: (v) => _onParams(_params.copyWith(saturation: v)),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DsLink(
                    label: tr(zh: '恢复自动值', en: 'Reset to auto', zht: '恢復自動值', ja: '自動に戻す', ko: '자동값으로', de: 'Auf Automatik', fr: 'Revenir à l’auto', es: 'Volver a automático', pt: 'Voltar ao automático', it: 'Torna all’automatico'),
                    onPressed: _preview == null ? null : () => _onParams(autoStretch(_preview!.stats)),
                  ),
                ),
                const SizedBox(height: 10),
                DsNote(
                  text: firstDropped != null
                      ? tr(
                          zh: '${firstDropped.name} 已排除:${alignFailureText(firstDropped.failure!)}。保存的图片使用 ${o.width}×${o.height} 全分辨率输出,不是这张预览。',
                          en: '${firstDropped.name} excluded: ${alignFailureText(firstDropped.failure!)}. Your saved image uses the full ${o.width}×${o.height} output, not this preview.', zht: '${firstDropped.name} 已排除：${alignFailureText(firstDropped.failure!)}。儲存的圖片使用 ${o.width}×${o.height} 全解析度輸出，不是這張預覽。', ja: '${firstDropped.name} を除外:${alignFailureText(firstDropped.failure!)}。保存される画像はこのプレビューではなく ${o.width}×${o.height} のフル解像度です。', ko: '${firstDropped.name} 제외: ${alignFailureText(firstDropped.failure!)}. 저장되는 사진은 이 미리보기가 아니라 ${o.width}×${o.height} 전체 해상도입니다.', de: '${firstDropped.name} ausgeschlossen: ${alignFailureText(firstDropped.failure!)}. Gesichert wird die volle Ausgabe mit ${o.width}×${o.height}, nicht diese Vorschau.', fr: '${firstDropped.name} exclue : ${alignFailureText(firstDropped.failure!)}. L’image enregistrée est la sortie complète ${o.width}×${o.height}, pas cet aperçu.', es: '${firstDropped.name} excluida: ${alignFailureText(firstDropped.failure!)}. La imagen guardada es la salida completa de ${o.width}×${o.height}, no esta vista previa.', pt: '${firstDropped.name} excluída: ${alignFailureText(firstDropped.failure!)}. A imagem salva é a saída completa de ${o.width}×${o.height}, não esta prévia.', it: '${firstDropped.name} esclusa: ${alignFailureText(firstDropped.failure!)}. L’immagine salvata è l’output completo ${o.width}×${o.height}, non questa anteprima.',
                        )
                      : tr(
                          zh: '预览是缩略图,保存和分享导出的都是 ${o.width}×${o.height} 全分辨率。',
                          en: 'The preview is a thumbnail; Save and Share both export at ${o.width}×${o.height}.', zht: '預覽是縮圖，儲存與分享匯出的都是 ${o.width}×${o.height} 全解析度。', ja: 'プレビューは縮小版です。保存と共有は ${o.width}×${o.height} で書き出します。', ko: '미리보기는 축소본이며 저장과 공유는 ${o.width}×${o.height}로 내보냅니다.', de: 'Die Vorschau ist verkleinert; Sichern und Teilen exportieren mit ${o.width}×${o.height}.', fr: 'L’aperçu est une vignette ; Enregistrer et Partager exportent en ${o.width}×${o.height}.', es: 'La vista previa es una miniatura; Guardar y Compartir exportan a ${o.width}×${o.height}.', pt: 'A prévia é uma miniatura; Salvar e Compartilhar exportam em ${o.width}×${o.height}.', it: 'L’anteprima è ridotta; Salva e Condividi esportano a ${o.width}×${o.height}.',
                        ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(children: [
              Expanded(
                child: DsButton(
                  label: _busy ? tr(zh: '正在导出…', en: 'Exporting…', zht: '正在匯出…', ja: '書き出し中…', ko: '내보내는 중…', de: 'Export läuft …', fr: 'Export…', es: 'Exportando…', pt: 'Exportando…', it: 'Esportazione…') : tr(zh: '保存到相册', en: 'Save to Photos', zht: '儲存到相簿', ja: '写真に保存', ko: '사진에 저장', de: 'In Fotos sichern', fr: 'Enregistrer', es: 'Guardar en Fotos', pt: 'Salvar em Fotos', it: 'Salva in Foto'),
                  onPressed: _preview == null || _busy ? null : _save,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DsButton(
                  label: tr(zh: '分享结果', en: 'Share result', zht: '分享結果', ja: '結果を共有', ko: '결과 공유', de: 'Ergebnis teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
                  icon: Icons.ios_share,
                  secondary: true,
                  onPressed: _preview == null || _busy ? null : _share,
                ),
              ),
            ]),
          ),
          // Back to the frame list with the selection intact, which is
          // where "untick the bad frame and stack again" happens.
          DsLink(
            label: tr(zh: '调整选片,重新叠加', en: 'Change frames & stack again', zht: '調整選片，重新疊加', ja: '写真を選び直して再合成', ko: '사진을 바꿔 다시 합성', de: 'Bilder ändern und neu stapeln', fr: 'Changer d’images et réempiler', es: 'Cambiar fotos y volver a apilar', pt: 'Trocar quadros e empilhar de novo', it: 'Cambia foto e reimpila'),
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
        ]),
      ),
    );
  }
}

class _Slider extends StatelessWidget {
  const _Slider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(label, style: sys(13, FontWeight.w400, color: c.ink))),
        Text(display, style: sys(13, FontWeight.w400, color: c.ink, tabular: true)),
      ]),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 3,
          activeTrackColor: c.accent,
          inactiveTrackColor: c.line,
          thumbColor: c.accent,
          overlayShape: SliderComponentShape.noOverlay,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Slider(value: value.clamp(min, max), min: min, max: max, label: display, onChanged: onChanged),
        ),
      ),
    ]);
  }
}
