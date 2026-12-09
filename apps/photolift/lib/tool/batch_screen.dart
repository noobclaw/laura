import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/review_prompt.dart';
import 'job_runner.dart';
import 'media.dart';
import 'models.dart';
import 'packs.dart';
import 'result_screen.dart';
import 'store.dart';
import 'ui/ds_tokens.dart';
import 'ui/ds_widgets.dart';
import 'ui/pack_ui.dart';
import 'upscaler.dart';

/// Batch restore (Pro): one set of settings, every picked photo in turn,
/// then one tap to save them all. Each result also lands in the history.
class BatchScreen extends StatefulWidget {
  const BatchScreen({super.key, required this.photos, required this.store, required this.runner});

  final List<PickedPhoto> photos;
  final PhotoLiftStore store;
  final LiftJobRunner runner;

  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

enum _ItemState { waiting, running, done, failed, skipped }

class _Item {
  _Item(this.photo);
  final PickedPhoto photo;
  _ItemState state = _ItemState.waiting;
  double progress = 0;
  LiftRecord? record;
  String? error;
}

class _BatchScreenState extends State<BatchScreen> {
  late final List<_Item> _items = [for (final p in widget.photos) _Item(p)];
  int _scale = 2;
  late DenoiseLevel _denoise = widget.store.defaultDenoise;
  bool _faces = false;
  bool _colorize = false;
  bool _running = false;
  bool _stop = false;
  bool _finished = false;
  bool _saving = false;
  int _saved = 0;

  bool get _packs => PackManager.instance.supported;

  @override
  void initState() {
    super.initState();
    PackManager.instance.init().then((_) {
      if (mounted) setState(() => _faces = PackManager.instance.installed(PackFeature.faces));
    });
  }

  Future<void> _run() async {
    if (_running) return;
    setState(() {
      _running = true;
      _stop = false;
    });
    final options = LiftOptions(
      faces: _faces && PackManager.instance.installed(PackFeature.faces),
      colorize: _colorize && PackManager.instance.installed(PackFeature.color),
    );
    for (final it in _items) {
      if (_stop) break;
      if (it.state == _ItemState.done) continue;
      setState(() {
        it.state = _ItemState.running;
        it.progress = 0;
      });
      try {
        it.record = await widget.runner.run(
          photo: it.photo,
          scale: _scale,
          denoise: _denoise,
          options: options,
          onProgress: (p) {
            if (mounted) setState(() => it.progress = p.fraction);
          },
        );
        it.state = _ItemState.done;
      } on UpscaleCancelled {
        it.state = _ItemState.skipped;
      } catch (e) {
        it.state = _ItemState.failed;
        it.error = describeUpscaleError(e);
      }
      if (mounted) setState(() {});
    }
    if (!mounted) return;
    setState(() {
      _running = false;
      _finished = true;
      for (final it in _items) {
        if (it.state == _ItemState.waiting) it.state = _ItemState.skipped;
      }
    });
    if (_items.any((i) => i.state == _ItemState.done)) unawaited(ReviewPrompt.noteCoreAction());
  }

  Future<void> _cancel() async {
    setState(() => _stop = true);
    await widget.runner.cancel();
  }

  Future<void> _saveAll() async {
    setState(() {
      _saving = true;
      _saved = 0;
    });
    var failed = 0;
    Object? lastError;
    for (final it in _items) {
      final r = it.record;
      if (r == null) continue;
      try {
        await MediaBridge.saveToGallery(widget.store.outputPath(r), displayName: 'PixelLift_${r.id}');
        if (mounted) setState(() => _saved++);
      } catch (e) {
        failed++;
        lastError = e;
        if (e is MediaException && e.code == 'permission_denied') break;
      }
    }
    if (!mounted) return;
    setState(() => _saving = false);
    // No access to Photos: say so and offer the way out, as the single save does.
    if (lastError is MediaException && lastError.code == 'permission_denied') {
      dsToast(
        context,
        tr(zh: '没有写入相册的权限,请在系统设置里允许「添加照片」。',
            en: 'Permission to add to Photos was denied — allow "Add Photos" in Settings.', zht: '沒有寫入相簿的權限，請在系統設定裡允許「加入照片」。', ja: '写真への追加が許可されていません。設定で「写真を追加」を許可してください。', es: 'Se denegó el permiso para añadir a Fotos: permite "Añadir fotos" en Ajustes.', pt: 'A permissão para adicionar a Fotos foi negada — permita "Adicionar fotos" em Ajustes.', de: 'Die Berechtigung zum Hinzufügen zu Fotos wurde verweigert – erlaube „Fotos hinzufügen“ in den Einstellungen.', fr: 'L\'autorisation d\'ajouter à Photos a été refusée — autorisez « Ajouter des photos » dans Réglages.', ko: '사진에 추가할 권한이 거부되었습니다. 설정에서 "사진 추가"를 허용하세요.', it: 'Il permesso di aggiungere a Foto è stato negato: consenti "Aggiungi foto" nelle Impostazioni.'),
        action: tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', es: 'Ajustes', pt: 'Ajustes', de: 'Einstellungen', fr: 'Réglages', ko: '설정', it: 'Impostazioni'),
        onAction: MediaBridge.openSettings,
        long: true,
      );
      return;
    }
    dsToast(
      context,
      failed == 0
          ? tr(zh: '已保存 $_saved 张到相册', en: 'Saved $_saved photos to Photos', zht: '已儲存 $_saved 張到相簿', ja: '$_saved 枚を写真に保存しました', es: '$_saved fotos guardadas en Fotos', pt: '$_saved fotos salvas no Fotos', de: '$_saved Fotos in Fotos gesichert', fr: '$_saved photos enregistrées dans Photos', ko: '사진 $_saved장을 사진 앱에 저장했습니다', it: '$_saved foto salvate in Foto')
          : '${tr(zh: '已保存 $_saved 张,$failed 张没保存成功', en: 'Saved $_saved; $failed could not be saved', zht: '已儲存 $_saved 張，$failed 張沒儲存成功', ja: '$_saved 枚を保存、$failed 枚は保存できませんでした', es: '$_saved guardadas; $failed no se pudieron guardar', pt: '$_saved salvas; $failed não puderam ser salvas', de: '$_saved gesichert; $failed nicht', fr: '$_saved enregistrées ; $failed n’ont pas pu l’être', ko: '$_saved장 저장, $failed장은 저장하지 못했습니다', it: '$_saved salvate; $failed non salvate')} · ${describeUpscaleError(lastError!)}',
      long: failed > 0,
    );
  }

  Widget _choice(DsColors c, String label, bool selected, VoidCallback? onTap) => Expanded(
        child: DsChip(label: label, selected: selected, onTap: onTap),
      );

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final done = _items.where((i) => i.state == _ItemState.done).length;
    return PopScope(
      canPop: !_running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _running) _cancel();
      },
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: DsTopBar(
          title: tr(zh: '批量修复 · ${_items.length} 张', en: 'Batch · ${_items.length} photos', zht: '批次修復 · ${_items.length} 張', ja: '一括復元 · ${_items.length} 枚', es: 'Lote · ${_items.length} fotos', pt: 'Lote · ${_items.length} fotos', de: 'Stapel · ${_items.length} Fotos', fr: 'Lot · ${_items.length} photos', ko: '일괄 복원 · ${_items.length}장', it: 'Lotto · ${_items.length} foto'),
          onBack: _running ? _cancel : null,
        ),
        body: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                children: [
                  if (!_running && !_finished) ...[
                    Text(tr(zh: '放大倍数', en: 'Scale', zht: '放大倍數', ja: '拡大倍率', es: 'Escala', pt: 'Escala', de: 'Skalierung', fr: 'Échelle', ko: '확대 배율', it: 'Scala'), style: display(17, FontWeight.w600, color: c.ink)),
                    const SizedBox(height: 12),
                    Row(children: [
                      _choice(c, '2×', _scale == 2, () => setState(() => _scale = 2)),
                      const SizedBox(width: 10),
                      _choice(c, '4×', _scale == 4, () => setState(() => _scale = 4)),
                    ]),
                    const SizedBox(height: 20),
                    Text(tr(zh: '降噪', en: 'Denoise', zht: '降噪', ja: 'ノイズ除去', es: 'Reducir ruido', pt: 'Reduzir ruído', de: 'Entrauschen', fr: 'Débruitage', ko: '노이즈 제거', it: 'Riduzione rumore'), style: display(17, FontWeight.w600, color: c.ink)),
                    const SizedBox(height: 12),
                    Row(children: [
                      for (final d in DenoiseLevel.values) ...[
                        if (d != DenoiseLevel.values.first) const SizedBox(width: 10),
                        _choice(c, d.label, _denoise == d, () => setState(() => _denoise = d)),
                      ],
                    ]),
                    if (_packs) ...[
                      const SizedBox(height: 12),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        activeTrackColor: c.accent,
                        title: Text(tr(zh: '修复人脸(自然)', en: 'Restore faces (natural)', zht: '修復人臉（自然）', ja: '顔を補正（自然）', es: 'Restaurar rostros (natural)', pt: 'Restaurar rostos (natural)', de: 'Gesichter restaurieren (natürlich)', fr: 'Restaurer les visages (naturel)', ko: '얼굴 보정(자연스럽게)', it: 'Restaura volti (naturale)'), style: sys(15, FontWeight.w600, color: c.ink)),
                        value: _faces,
                        onChanged: (v) async {
                          if (v && !await ensurePack(context, PackFeature.faces)) return;
                          if (mounted) setState(() => _faces = v);
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        activeTrackColor: c.accent,
                        title: Text(tr(zh: '黑白照片上色', en: 'Colorize black & white', zht: '黑白照片上色', ja: '白黒写真をカラー化', es: 'Colorear blanco y negro', pt: 'Colorir preto e branco', de: 'Schwarzweiß kolorieren', fr: 'Coloriser le noir et blanc', ko: '흑백 사진 컬러화', it: 'Colora il bianco e nero'), style: sys(15, FontWeight.w600, color: c.ink)),
                        value: _colorize,
                        onChanged: (v) async {
                          if (v && !await ensurePack(context, PackFeature.color)) return;
                          if (mounted) setState(() => _colorize = v);
                        },
                      ),
                    ],
                    const SizedBox(height: 16),
                  ],
                  if (_running || _finished) ...[
                    Text(
                      tr(zh: '完成 $done / ${_items.length}', en: '$done of ${_items.length} done', zht: '完成 $done / ${_items.length}', ja: '${_items.length} 枚中 $done 枚完了', es: '$done de ${_items.length} listas', pt: '$done de ${_items.length} prontas', de: '$done von ${_items.length} fertig', fr: '$done sur ${_items.length} terminées', ko: '${_items.length}장 중 $done장 완료', it: '$done di ${_items.length} completate'),
                      style: display(24, FontWeight.w600, color: c.ink, tabular: true),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr(zh: '处理期间请保持 PixelLift 在前台。原图不会被改动。', en: 'Keep PixelLift open while it works. Your originals are unchanged.', zht: '處理期間請保持 PixelLift 在前景。原圖不會被改動。', ja: '処理中は PixelLift を開いたままにしてください。元の写真は変わりません。', es: 'Mantén PixelLift abierta mientras trabaja. Tus originales no cambian.', pt: 'Mantenha o PixelLift aberto enquanto trabalha. Seus originais não mudam.', de: 'Lass PixelLift währenddessen geöffnet. Deine Originale bleiben unverändert.', fr: 'Gardez PixelLift ouvert pendant le traitement. Vos originaux restent intacts.', ko: '처리하는 동안 PixelLift를 열어 두세요. 원본은 바뀌지 않습니다.', it: 'Tieni aperta PixelLift durante l’elaborazione. Gli originali non cambiano.'),
                      style: sys(12, FontWeight.w400, height: 17, color: c.muted),
                    ),
                    const SizedBox(height: 16),
                  ],
                  for (final it in _items) _row(context, c, it),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
              child: _running
                  ? DsButton(
                      label: _stop
                          ? tr(zh: '正在停止…', en: 'Stopping…', zht: '正在停止…', ja: '停止中…', es: 'Deteniendo…', pt: 'Parando…', de: 'Wird gestoppt …', fr: 'Arrêt…', ko: '중지하는 중…', it: 'Interruzione…')
                          : tr(zh: '全部停止', en: 'Stop all', zht: '全部停止', ja: 'すべて停止', es: 'Detener todo', pt: 'Parar tudo', de: 'Alle stoppen', fr: 'Tout arrêter', ko: '모두 중지', it: 'Ferma tutto'),
                      icon: Icons.close,
                      secondary: true,
                      onPressed: _stop ? null : _cancel,
                    )
                  : _finished
                      ? DsButton(
                          label: _saving
                              ? tr(zh: '正在保存 $_saved / $done…', en: 'Saving $_saved of $done…', zht: '正在儲存 $_saved / $done…', ja: '保存中 $_saved / $done…', es: 'Guardando $_saved de $done…', pt: 'Salvando $_saved de $done…', de: 'Sichere $_saved von $done …', fr: 'Enregistrement $_saved sur $done…', ko: '$done장 중 $_saved장 저장 중…', it: 'Salvataggio $_saved di $done…')
                              : tr(zh: '全部存入相册 · $done 张', en: 'Save all to Photos · $done', zht: '全部存入相簿 · $done 張', ja: 'すべて写真に保存 · $done 枚', es: 'Guardar todo en Fotos · $done', pt: 'Salvar tudo no Fotos · $done', de: 'Alle in Fotos sichern · $done', fr: 'Tout enregistrer dans Photos · $done', ko: '모두 사진에 저장 · $done장', it: 'Salva tutto in Foto · $done'),
                          icon: Icons.download,
                          onPressed: _saving || done == 0 ? null : _saveAll,
                        )
                      : DsButton(
                          label: tr(zh: '开始修复 ${_items.length} 张', en: 'Restore ${_items.length} photos', zht: '開始修復 ${_items.length} 張', ja: '${_items.length} 枚を復元', es: 'Restaurar ${_items.length} fotos', pt: 'Restaurar ${_items.length} fotos', de: '${_items.length} Fotos restaurieren', fr: 'Restaurer ${_items.length} photos', ko: '${_items.length}장 복원', it: 'Restaura ${_items.length} foto'),
                          icon: Icons.arrow_forward,
                          onPressed: _run,
                        ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, DsColors c, _Item it) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final (icon, color, text) = switch (it.state) {
      _ItemState.waiting => (Icons.schedule, c.muted, tr(zh: '等待中', en: 'Waiting', zht: '等待中', ja: '待機中', es: 'En espera', pt: 'Aguardando', de: 'Wartet', fr: 'En attente', ko: '대기 중', it: 'In attesa')),
      _ItemState.running => (Icons.autorenew, c.accent, '${(it.progress * 100).round()}%'),
      _ItemState.done => (Icons.check_circle, c.accent, '${it.record!.outWidth} × ${it.record!.outHeight}'),
      _ItemState.failed => (Icons.error_outline, c.danger, it.error ?? ''),
      _ItemState.skipped => (Icons.remove_circle_outline, c.muted, tr(zh: '已跳过', en: 'Skipped', zht: '已略過', ja: 'スキップ', es: 'Omitida', pt: 'Pulada', de: 'Übersprungen', fr: 'Ignorée', ko: '건너뜀', it: 'Saltata')),
    };
    return InkWell(
      onTap: it.record == null
          ? null
          : () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ResultScreen(record: it.record!, store: widget.store, fresh: false),
              )),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(DsRadius.control),
            child: SizedBox(
              width: 52,
              height: 52,
              child: Image.file(File(it.photo.path), fit: BoxFit.cover, cacheWidth: (52 * dpr).round()),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${it.photo.width} × ${it.photo.height}', style: sys(14, FontWeight.w500, color: c.ink, tabular: true)),
              const SizedBox(height: 2),
              Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: sys(12, FontWeight.w400, color: color, tabular: true)),
              if (it.state == _ItemState.running) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(value: it.progress, minHeight: 3, color: c.accent, backgroundColor: c.soft),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          Icon(icon, color: color, size: 22),
        ]),
      ),
    );
  }
}
