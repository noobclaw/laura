import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/review_prompt.dart';
import 'eta.dart';
import 'job_runner.dart';
import 'media.dart';
import 'models.dart';
import 'pro.dart';
import 'result_screen.dart';
import 'store.dart';
import 'ui/ds_tokens.dart';
import 'ui/ds_widgets.dart';
import 'tiling.dart';
import 'upscaler.dart';

/// Configure and run one photo: preview, 2x/4x, denoise, the size/time
/// estimate, then the progress ring with ETA and cancel.
class LiftScreen extends StatefulWidget {
  const LiftScreen({
    super.key,
    required this.photo,
    required this.store,
    required this.runner,
  });

  final PickedPhoto photo;
  final PhotoLiftStore store;
  final LiftJobRunner runner;

  @override
  State<LiftScreen> createState() => _LiftScreenState();
}

enum _Phase { configure, running }

class _LiftScreenState extends State<LiftScreen> with SingleTickerProviderStateMixin {
  int _scale = 2;
  late DenoiseLevel _denoise = widget.store.defaultDenoise;
  _Phase _phase = _Phase.configure;
  UpscaleProgress _progress = const UpscaleProgress(done: 0, total: 1, stage: 'decode');
  DateTime? _startedAt;
  double _estimateSec = 0;
  Timer? _ticker;
  bool _cancelling = false;
  /// Drives the light band around the progress ring (one lap per cycle).
  /// Built in initState, not lazily: a `late final` initialiser would first
  /// run from dispose() when the user leaves the configure page without
  /// starting, and creating a Ticker from a deactivated element asserts.
  late final AnimationController _sweep;

  @override
  void initState() {
    super.initState();
    // 2.4 s per lap: slow enough that the per-frame ring repaint does not
    // compete with the CPU-only engine for cores during a multi-minute run.
    _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
    // Know before the run whether the AI engine is there, so the setup page
    // never promises AI and then delivers a basic resize.
    widget.runner.engine().then((e) {
      if (mounted) setState(() => _fallback = e.isFallback);
    });
  }

  bool? _fallback;

  IntSize get _fit => fitInput(widget.photo.width, widget.photo.height, _scale);
  IntSize get _outSize => IntSize(_fit.width * _scale, _fit.height * _scale);
  bool get _willDownscale =>
      _fit.width != widget.photo.width || _fit.height != widget.photo.height;

  @override
  void dispose() {
    _ticker?.cancel();
    _sweep.dispose();
    super.dispose();
  }

  void _setPhase(_Phase phase) {
    _phase = phase;
    // No decorative loop: progress moves only with real engine callbacks.
    _sweep.stop();
  }

  void _pickScale(int s) {
    if (s == 4 && !widget.store.pro) {
      showProSheet(context,
          store: widget.store,
          reason: tr(zh: '4x 放大是 Pro 功能;免费版可用 2x。',
              en: '4x upscaling is a Pro feature; the free tier offers 2x.', zht: '4x 放大是 Pro 功能；免費版可用 2x。', ja: '4x 拡大は Pro の機能です。無料版は 2x まで使えます。', es: 'Ampliar 4x es una función Pro; la versión gratis ofrece 2x.', pt: 'Ampliar 4x é um recurso Pro; a versão grátis oferece 2x.', de: '4x-Vergrößerung ist eine Pro-Funktion; gratis gibt es 2x.', fr: 'L\'agrandissement 4x est une fonction Pro ; la version gratuite offre 2x.'));
      return;
    }
    setState(() => _scale = s);
  }

  Future<void> _start() async {
    // The Start button stays hit-testable while the options card fades out,
    // so a double tap used to launch a second run: it bounced off the native
    // "busy" guard and flipped the screen back to "configure" with the first
    // job still running underneath.
    if (_phase == _Phase.running) return;
    final store = widget.store;
    if (!store.canStart(scale: _scale)) {
      showProSheet(context,
          store: widget.store,
          reason: tr(
              zh: '今天的 ${PhotoLiftStore.freeDailyLimit} 张免费额度已用完。明天再来,或升级 Pro 不限张数。',
              en: 'Today\'s ${PhotoLiftStore.freeDailyLimit} free photos are used up. Come back tomorrow, or go Pro for unlimited.', zht: '今天的 ${PhotoLiftStore.freeDailyLimit} 張免費額度已用完。明天再來，或升級 Pro 不限張數。', ja: '今日の無料枠（${PhotoLiftStore.freeDailyLimit} 枚）を使い切りました。明日またどうぞ。Pro なら枚数無制限です。', es: 'Ya usaste las ${PhotoLiftStore.freeDailyLimit} fotos gratis de hoy. Vuelve mañana o hazte Pro para no tener límite.', pt: 'As ${PhotoLiftStore.freeDailyLimit} fotos grátis de hoje acabaram. Volte amanhã ou seja Pro para não ter limite.', de: 'Die ${PhotoLiftStore.freeDailyLimit} Gratis-Fotos für heute sind aufgebraucht. Komm morgen wieder oder hol dir Pro für unbegrenzt viele.', fr: 'Les ${PhotoLiftStore.freeDailyLimit} photos gratuites du jour sont épuisées. Revenez demain ou passez à Pro pour l\'illimité.'));
      return;
    }
    setState(() {
      _setPhase(_Phase.running);
      _startedAt = DateTime.now();
      _estimateSec = store.estimateSeconds(_outSize.pixels, _scale);
      _progress = const UpscaleProgress(done: 0, total: 1, stage: 'decode');
      _cancelling = false;
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    try {
      final rec = await widget.runner.run(
        photo: widget.photo,
        scale: _scale,
        denoise: _denoise,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      // Core action for the store-rating prompt (PLAN.md G8b-7): one photo
      // lifted successfully. Cancels and failures land in the handlers below.
      unawaited(ReviewPrompt.noteCoreAction());
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ResultScreen(record: rec, store: store, fresh: true),
      ));
    } on UpscaleCancelled {
      if (!mounted) return;
      _ticker?.cancel();
      setState(() => _setPhase(_Phase.configure));
      dsToast(context, tr(zh: '已取消，原图没有改动', en: 'Cancelled. Your original is unchanged.', zht: '已取消，原圖沒有改動', ja: 'キャンセルしました。元の写真は変更されていません。', es: 'Cancelado. Tu original no cambió.', pt: 'Cancelado. Seu original não mudou.', de: 'Abgebrochen. Dein Original ist unverändert.', fr: 'Annulé. Votre original est intact.'));
    } catch (e) {
      if (!mounted) return;
      _ticker?.cancel();
      setState(() => _setPhase(_Phase.configure));
      final retry = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr(zh: '处理失败', en: 'Processing failed', zht: '處理失敗', ja: '処理に失敗しました', es: 'Falló el procesamiento', pt: 'Falha no processamento', de: 'Verarbeitung fehlgeschlagen', fr: 'Échec du traitement')),
          content: Text(describeUpscaleError(e)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr(zh: '好', en: 'OK', zht: '好', ja: 'OK', es: 'OK', pt: 'OK', de: 'OK', fr: 'OK'))),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr(zh: '重试', en: 'Retry', zht: '重試', ja: '再試行', es: 'Reintentar', pt: 'Tentar de novo', de: 'Erneut versuchen', fr: 'Réessayer'))),
          ],
        ),
      );
      // Nothing was charged against the daily quota; the original is intact.
      if (retry == true && mounted) {
        // Started after this call's finally has run, so that finally cannot
        // cancel the retried run's progress ticker.
        unawaited(Future<void>(_start));
        return;
      }
    } finally {
      _ticker?.cancel();
    }
  }

  Future<void> _cancel() async {
    if (_cancelling) return;
    setState(() => _cancelling = true);
    await widget.runner.cancel();
  }

  String get _scaleWord => '${_scale}x';

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final running = _phase == _Phase.running;
    return PopScope(
      canPop: !running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && running) _cancel();
      },
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: DsTopBar(
          title: running
              ? tr(zh: '正在本机修复', en: 'Restoring on this device', zht: '正在本機修復', ja: 'この端末で復元中', es: 'Restaurando en este dispositivo', pt: 'Restaurando neste aparelho', de: 'Wird auf diesem Gerät restauriert', fr: 'Restauration sur cet appareil')
              : tr(zh: '修复设置', en: 'Restore settings', zht: '修復設定', ja: '復元の設定', es: 'Ajustes de restauración', pt: 'Ajustes de restauração', de: 'Restaurierung einstellen', fr: 'Réglages de restauration'),
          onBack: running ? _cancel : null,
        ),
        body: SafeArea(
          top: false,
          child: running ? _buildProgress(context) : _buildOptions(context),
        ),
      ),
    );
  }

  Widget _row(DsColors c, String k, String v) => Container(
        constraints: const BoxConstraints(minHeight: 46),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [
          Expanded(child: Text(k, style: sys(14, FontWeight.w500, color: c.ink))),
          Text(v, style: sys(14, FontWeight.w400, color: c.ink, tabular: true)),
        ]),
      );

  Widget _choice(DsColors c, String label, bool selected, VoidCallback onTap) => Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(DsRadius.control),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 44,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: selected ? c.soft : c.paper,
                borderRadius: BorderRadius.circular(DsRadius.control),
                border: Border.all(color: selected ? c.accent : c.line, width: selected ? 1.5 : 1),
              ),
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sys(14, selected ? FontWeight.w600 : FontWeight.w400, color: selected ? c.accent : c.ink, tabular: true)),
            ),
          ),
        ),
      );

  Widget _buildOptions(BuildContext context) {
    final c = DsColors.of(context);
    final store = widget.store;
    final eta = store.estimateSeconds(_outSize.pixels, _scale);
    final p = widget.photo;
    final mp = (p.width * p.height / 1e6).toStringAsFixed(2);
    final out2 = IntSize(fitInput(p.width, p.height, 2).width * 2, fitInput(p.width, p.height, 2).height * 2);
    final out4 = IntSize(fitInput(p.width, p.height, 4).width * 4, fitInput(p.width, p.height, 4).height * 4);
    final outMp = (_outSize.width * _outSize.height / 1e6).toStringAsFixed(2);
    return Column(children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          children: [
            _Preview(photo: p),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: Text(p.path.split('/').last,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: sys(14, FontWeight.w500, color: c.ink)),
              ),
              const SizedBox(width: 12),
              Text('${p.width} × ${p.height} · $mp MP', style: sys(11, FontWeight.w400, color: c.muted, tabular: true)),
            ]),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(child: Text(tr(zh: '放大倍数', en: 'Scale', zht: '放大倍數', ja: '拡大倍率', es: 'Escala', pt: 'Escala', de: 'Skalierung', fr: 'Échelle'), style: display(17, FontWeight.w600, color: c.ink))),
              Text(tr(zh: '输出 JPEG', en: 'Output JPEG', zht: '輸出 JPEG', ja: 'JPEG で出力', es: 'Salida JPEG', pt: 'Saída JPEG', de: 'Ausgabe JPEG', fr: 'Sortie JPEG'), style: sys(11, FontWeight.w400, color: c.muted)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _choice(c, '2× · ${out2.width} × ${out2.height}', _scale == 2, () => _pickScale(2)),
              const SizedBox(width: 10),
              _choice(c, store.pro ? '4× · ${out4.width} × ${out4.height}' : '4× · Pro', _scale == 4, () => _pickScale(4)),
            ]),
            if (_willDownscale) ...[
              const SizedBox(height: 8),
              Text(
                tr(
                  zh: '原图较大,会先缩到 ${_fit.width} × ${_fit.height} 再放大,以免占满内存。',
                  en: 'The source is large; it is first reduced to ${_fit.width} × ${_fit.height} so the result fits in memory.', zht: '原圖較大，會先縮到 ${_fit.width} × ${_fit.height} 再放大，以免佔滿記憶體。', ja: '元画像が大きいため、メモリに収まるよう先に ${_fit.width} × ${_fit.height} に縮小します。', es: 'La imagen original es grande; primero se reduce a ${_fit.width} × ${_fit.height} para que el resultado quepa en memoria.', pt: 'A imagem original é grande; ela é reduzida primeiro para ${_fit.width} × ${_fit.height} para o resultado caber na memória.', de: 'Das Original ist groß; es wird zuerst auf ${_fit.width} × ${_fit.height} verkleinert, damit das Ergebnis in den Speicher passt.', fr: 'L\'original est grand ; il est d\'abord réduit à ${_fit.width} × ${_fit.height} pour que le résultat tienne en mémoire.'),
                style: sys(12, FontWeight.w400, height: 17, color: c.muted),
              ),
            ],
            const SizedBox(height: 24),
            Text(tr(zh: '降噪', en: 'Denoise', zht: '降噪', ja: 'ノイズ除去', es: 'Reducir ruido', pt: 'Reduzir ruído', de: 'Entrauschen', fr: 'Débruitage'), style: display(17, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 12),
            Row(children: [
              for (final d in DenoiseLevel.values) ...[
                if (d != DenoiseLevel.values.first) const SizedBox(width: 10),
                _choice(c, d.label, _denoise == d, () => setState(() => _denoise = d)),
              ],
            ]),
            const SizedBox(height: 8),
            Text(
              tr(
                zh: '翻拍、扫描件、老手机照片多带噪点,建议「轻度」;非常脏的照片再用「强」。',
                en: 'Scans, re-photographed prints and old phone shots are usually noisy — start with Light; use Strong only for very dirty photos.', zht: '翻拍、掃描檔、舊手機照片多帶雜訊，建議「輕度」；非常髒的照片再用「強」。', ja: 'スキャン画像・撮り直したプリント・昔のケータイ写真はノイズが多めです。まずは「弱」、汚れがひどい写真だけ「強」を使ってください。', es: 'Los escaneos, las fotos impresas fotografiadas y las de móviles antiguos suelen tener ruido: empieza con Suave y usa Fuerte solo en fotos muy sucias.', pt: 'Scans, fotos impressas refotografadas e fotos de celulares antigos costumam ter ruído — comece com Leve e use Forte só em fotos muito sujas.', de: 'Scans, abfotografierte Abzüge und alte Handyfotos rauschen meist – beginne mit Leicht und nimm Stark nur bei sehr verschmutzten Fotos.', fr: 'Les scans, tirages rephotographiés et photos d\'anciens téléphones sont souvent bruités — commencez par Léger et réservez Fort aux photos très sales.'),
              style: sys(12, FontWeight.w400, height: 17, color: c.muted),
            ),
            const SizedBox(height: 18),
            _row(c, tr(zh: '输出尺寸', en: 'Output size', zht: '輸出尺寸', ja: '出力サイズ', es: 'Tamaño de salida', pt: 'Tamanho de saída', de: 'Ausgabegröße', fr: 'Taille de sortie'), '${_outSize.width} × ${_outSize.height} · $outMp MP'),
            _row(c, tr(zh: '预计用时', en: 'Estimated time', zht: '預計用時', ja: '予想時間', es: 'Tiempo estimado', pt: 'Tempo estimado', de: 'Geschätzte Dauer', fr: 'Durée estimée'), formatEta(eta)),
            _row(c, tr(zh: '引擎', en: 'Engine', zht: '引擎', ja: 'エンジン', es: 'Motor', pt: 'Motor', de: 'Engine', fr: 'Moteur'),
                _fallback == null ? '…' : (_fallback! ? EngineKind.dartFallback.label : (store.lastEngine.isAi ? store.lastEngine.label : EngineKind.ncnnCpu.label))),
            if (_fallback == true) ...[
              const SizedBox(height: 12),
              DsNote(
                icon: Icons.warning_amber_rounded,
                text: tr(
                  zh: '这台设备上 AI 引擎不可用,这次会用基础放大,效果弱于 AI 修复。',
                  en: 'The AI engine is not available on this device. This run uses a basic resize, which is weaker than an AI restore.',
                  zht: '這台裝置上 AI 引擎無法使用，這次會用基礎放大，效果弱於 AI 修復。',
                  ja: 'この端末では AI エンジンを使えません。今回は標準の拡大になり、AI 復元より効果は弱くなります。',
                  es: 'El motor de IA no está disponible en este dispositivo. Se usará una ampliación básica, más débil que la restauración con IA.',
                  pt: 'O motor de IA não está disponível neste aparelho. Será usada uma ampliação básica, mais fraca que a restauração com IA.',
                  de: 'Die KI-Engine ist auf diesem Gerät nicht verfügbar. Es wird einfach skaliert, schwächer als eine KI-Restaurierung.',
                  fr: 'Le moteur IA n’est pas disponible sur cet appareil. Un agrandissement simple sera utilisé, moins efficace qu’une restauration IA.',
                ),
              ),
            ],
            if (!store.pro) ...[
              const SizedBox(height: 16),
              DsNote(
                text: tr(
                  zh: '免费版结果角落带一个小小的 PixelLift 标签;Pro 去掉标签并解锁 4 倍。',
                  en: 'Small PixelLift tag on free results. Pro removes the tag and unlocks 4×.', zht: '免費版結果角落帶一個小小的 PixelLift 標籤；Pro 會去掉標籤並解鎖 4 倍。', ja: '無料版の結果には小さな PixelLift ロゴが入ります。Pro ではロゴがなくなり、4倍も使えます。', es: 'Los resultados gratis llevan una pequeña marca PixelLift. Pro la quita y desbloquea 4×.', pt: 'Os resultados grátis têm uma pequena marca PixelLift. O Pro remove a marca e libera 4×.', de: 'Gratis-Ergebnisse tragen ein kleines PixelLift-Zeichen. Pro entfernt es und schaltet 4× frei.', fr: 'Petite marque PixelLift sur les résultats gratuits. Pro la retire et débloque 4×.'),
              ),
            ],
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
        child: DsButton(
          label: tr(zh: '开始修复', en: 'Restore photo', zht: '開始修復', ja: '復元する', es: 'Restaurar foto', pt: 'Restaurar foto', de: 'Foto restaurieren', fr: 'Restaurer la photo'),
          icon: Icons.arrow_forward,
          onPressed: _start,
        ),
      ),
    ]);
  }

  Widget _buildProgress(BuildContext context) {
    final c = DsColors.of(context);
    final elapsed = _startedAt == null
        ? 0.0
        : DateTime.now().difference(_startedAt!).inMilliseconds / 1000.0;
    // Tile progress once inference starts; before that, time-based.
    final infer = _progress.stage != 'decode';
    final frac = infer
        ? (0.05 + 0.9 * _progress.fraction).clamp(0.0, 0.98)
        : (elapsed / math.max(_estimateSec, 1) * 0.05).clamp(0.0, 0.05);
    final remaining = infer && _progress.done > 0
        ? math.max(0.0, elapsed / _progress.fraction - elapsed)
        : math.max(0.0, _estimateSec - elapsed);
    final stageTag = switch (_progress.stage) {
      'decode' => tr(zh: '读取中', en: 'Reading', zht: '讀取中', ja: '読み込み', es: 'Leyendo', pt: 'Lendo', de: 'Lesen', fr: 'Lecture'),
      'encode' => tr(zh: '保存中', en: 'Saving', zht: '儲存中', ja: '保存中', es: 'Guardando', pt: 'Salvando', de: 'Sichern', fr: 'Enregistrement'),
      _ => tr(zh: '增强中', en: 'Enhancing', zht: '增強中', ja: '補正中', es: 'Mejorando', pt: 'Melhorando', de: 'Verbessern', fr: 'Amélioration'),
    };
    final current = math.min(_progress.done + 1, _progress.total);
    final heading = switch (_progress.stage) {
      'decode' => tr(zh: '读取照片…', en: 'Reading photo…', zht: '讀取照片…', ja: '写真を読み込み中…', es: 'Leyendo la foto…', pt: 'Lendo a foto…', de: 'Foto wird gelesen …', fr: 'Lecture de la photo…'),
      'encode' => tr(zh: '正在保存结果…', en: 'Saving the result…', zht: '正在儲存結果…', ja: '結果を保存中…', es: 'Guardando el resultado…', pt: 'Salvando o resultado…', de: 'Ergebnis wird gesichert …', fr: 'Enregistrement du résultat…'),
      _ => tr(zh: '第 $current / ${_progress.total} 块', en: 'Tile $current of ${_progress.total}', zht: '第 $current / ${_progress.total} 塊', ja: 'ブロック $current / ${_progress.total}', es: 'Bloque $current de ${_progress.total}', pt: 'Bloco $current de ${_progress.total}', de: 'Kachel $current von ${_progress.total}', fr: 'Bloc $current sur ${_progress.total}'),
    };
    final arrow = ' → ';
    final steps = _progress.stage == 'decode'
        ? tr(zh: '读取照片…', en: 'Reading the photo…', zht: '讀取照片…', ja: '写真を読み込み中…', es: 'Leyendo la foto…', pt: 'Lendo a foto…', de: 'Foto wird gelesen …', fr: 'Lecture de la photo…')
        : [
      tr(zh: '读取完成', en: 'Reading complete', zht: '讀取完成', ja: '読み込み完了', es: 'Lectura completa', pt: 'Leitura concluída', de: 'Gelesen', fr: 'Lecture terminée'),
      tr(zh: '增强', en: 'enhancing', zht: '增強', ja: '補正', es: 'mejora', pt: 'melhoria', de: 'verbessern', fr: 'amélioration'),
      tr(zh: '保存', en: 'saving', zht: '儲存', ja: '保存', es: 'guardado', pt: 'salvamento', de: 'sichern', fr: 'enregistrement'),
          ].join(arrow);
    return Column(children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          children: [
            _Preview(photo: widget.photo, tiles: infer ? _progress : null, tileSize: Platform.isIOS || !widget.store.useGpu ? kTileCpu : kTileGpu, fit: _fit),
            const SizedBox(height: 22),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
                child: Text(stageTag, style: sys(11, FontWeight.w600, color: c.accent)),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(liveRegion: true, child: Text(heading, style: display(28, FontWeight.w600, color: c.ink, tabular: true))),
            const SizedBox(height: 10),
            Text(
              tr(zh: '$_scaleWord 放大 · ${_denoise.label}降噪', en: '$_scaleWord scale · ${_denoise.label} denoise', zht: '$_scaleWord 放大 · ${_denoise.label}降噪', ja: '$_scaleWord 拡大 · ノイズ除去 ${_denoise.label}', es: 'Escala $_scaleWord · ruido ${_denoise.label}', pt: 'Escala $_scaleWord · ruído ${_denoise.label}', de: '$_scaleWord · Entrauschen ${_denoise.label}', fr: 'Échelle $_scaleWord · débruitage ${_denoise.label}'),
              style: sys(15, FontWeight.w400, color: c.muted),
            ),
            const SizedBox(height: 22),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: frac),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 280),
              builder: (context, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(value: v, minHeight: 4, color: c.accent, backgroundColor: c.soft),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Text('${(frac * 100).round()}%', style: sys(12, FontWeight.w400, color: c.muted, tabular: true)),
              const Spacer(),
              Text(
                _progress.stage == 'encode'
                    ? tr(zh: '快好了', en: 'almost done', zht: '快好了', ja: 'まもなく完了', es: 'ya casi', pt: 'quase pronto', de: 'fast fertig', fr: 'presque fini')
                    : tr(zh: '剩余 ${formatEta(remaining)}', en: '${formatEta(remaining)} remaining', zht: '剩餘 ${formatEta(remaining)}', ja: '残り ${formatEta(remaining)}', es: 'quedan ${formatEta(remaining)}', pt: 'faltam ${formatEta(remaining)}', de: 'noch ${formatEta(remaining)}', fr: 'encore ${formatEta(remaining)}'),
                style: sys(12, FontWeight.w400, color: c.muted, tabular: true),
              ),
            ]),
            const SizedBox(height: 22),
            Text(
              '$steps\n${tr(zh: '原图不会被改动。处理期间请保持 PixelLift 在前台。', en: 'Your original photo is unchanged. Keep PixelLift open while it works.', zht: '原圖不會被改動。處理期間請保持 PixelLift 在前景。', ja: '元の写真は変更されません。処理中は PixelLift を開いたままにしてください。', es: 'Tu foto original no cambia. Mantén PixelLift abierta mientras trabaja.', pt: 'Sua foto original não muda. Mantenha o PixelLift aberto enquanto ele trabalha.', de: 'Dein Originalfoto bleibt unverändert. Lass PixelLift währenddessen geöffnet.', fr: 'Votre photo d’origine reste intacte. Gardez PixelLift ouvert pendant le traitement.')}',
              style: sys(12, FontWeight.w400, height: 18, color: c.muted),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
        child: DsButton(
          label: _cancelling
              ? tr(zh: '正在停止…', en: 'Stopping…', zht: '正在停止…', ja: '停止中…', es: 'Deteniendo…', pt: 'Parando…', de: 'Wird gestoppt …', fr: 'Arrêt…')
              : tr(zh: '取消修复', en: 'Cancel restoration', zht: '取消修復', ja: '復元をキャンセル', es: 'Cancelar restauración', pt: 'Cancelar restauração', de: 'Restaurierung abbrechen', fr: 'Annuler la restauration'),
          icon: Icons.close,
          secondary: true,
          onPressed: _cancelling ? null : _cancel,
        ),
      ),
    ]);
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.photo, this.tiles, this.tileSize = kTileCpu, this.fit});
  final PickedPhoto photo;
  final UpscaleProgress? tiles;
  final int tileSize;
  final IntSize? fit;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final aspect = photo.width > 0 && photo.height > 0 ? photo.width / photo.height : 4 / 3;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final screenW = MediaQuery.sizeOf(context).width;
    return ClipRRect(
      borderRadius: BorderRadius.circular(DsRadius.card),
      child: ColoredBox(
        color: c.line,
        child: AspectRatio(
          aspectRatio: aspect.clamp(0.75, 2.0),
          child: Stack(fit: StackFit.expand, children: [
            Image.file(File(photo.path), fit: BoxFit.cover, cacheWidth: (screenW * dpr).round()),
            if (tiles != null)
              CustomPaint(painter: _TileGrid(tiles!, fit ?? IntSize(photo.width, photo.height), tileSize, c.accent)),
          ]),
        ),
      ),
    );
  }
}

/// The engine's real tile plan drawn over the photo; the tile in work is
/// tinted. Falls back to an even grid when the plan does not match the count
/// the engine reports.
class _TileGrid extends CustomPainter {
  _TileGrid(this.p, this.fit, this.tile, this.accent);
  final UpscaleProgress p;
  final IntSize fit;
  final int tile;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    var cols = (fit.width + tile - 1) ~/ tile;
    var rows = (fit.height + tile - 1) ~/ tile;
    if (cols * rows != p.total || p.total <= 0) {
      final a = size.width / size.height;
      cols = math.max(1, math.sqrt(p.total * a).round());
      rows = math.max(1, (p.total / cols).ceil());
    }
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .55)
      ..strokeWidth = 1;
    final cw = size.width / cols, ch = size.height / rows;
    for (var i = 1; i < cols; i++) {
      canvas.drawLine(Offset(i * cw, 0), Offset(i * cw, size.height), line);
    }
    for (var j = 1; j < rows; j++) {
      canvas.drawLine(Offset(0, j * ch), Offset(size.width, j * ch), line);
    }
    final cur = math.min(p.done, cols * rows - 1);
    final r = Rect.fromLTWH((cur % cols) * cw, (cur ~/ cols) * ch, cw, ch);
    canvas.drawRect(r, Paint()..color = accent.withValues(alpha: .45));
    canvas.drawRect(r, Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(covariant _TileGrid old) => old.p.done != p.done || old.p.total != p.total;
}
