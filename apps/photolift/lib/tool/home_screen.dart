import 'dart:async';

import 'dart:io';

import 'package:flutter/material.dart';

import '../core/branding.dart';
import '../core/l10n.dart';
import 'batch_screen.dart';
import 'compare_slider.dart';
import 'job_runner.dart';
import 'lift_screen.dart';
import 'media.dart';
import 'models.dart';
import 'packs.dart';
import 'pro.dart';
import 'result_screen.dart';
import 'store.dart';
import 'ui/ds_tokens.dart';
import 'ui/ds_widgets.dart';
import 'ui/settings_screen.dart';

String scaleRestored(int s) => tr(zh: '${s}x 修复', en: '${s}x restored', zht: '${s}x 修復', ja: '${s}x 復元', es: '${s}x restaurada', pt: '${s}x restaurada', de: '${s}x restauriert', fr: '${s}x restaurée', ko: '${s}x 복원', it: '${s}x restaurata');

/// Home: the last result as a before/after split with the 100% loupe, the
/// day's free allowance, recent restorations and one primary action.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store, required this.runner});

  final PhotoLiftStore store;
  final LiftJobRunner runner;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _picking = false;

  PhotoLiftStore get store => widget.store;

  StreamSubscription<PickedPhoto>? _incomingSub;

  @override
  void initState() {
    super.initState();
    // A photo sent from Shortcuts or the share sheet opens straight on the
    // restore setup, exactly as if it had been picked here.
    _incomingSub = MediaBridge.incoming.listen(_openIncoming);
    // Learn early whether model packs / batch exist on this platform.
    unawaited(PackManager.instance.init());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final p = await MediaBridge.takeIncoming();
      if (p != null) _openIncoming(p);
    });
  }

  @override
  void dispose() {
    _incomingSub?.cancel();
    super.dispose();
  }

  void _openIncoming(PickedPhoto photo) {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => LiftScreen(photo: photo, store: store, runner: widget.runner),
    ));
  }

  /// Batch restore (iOS, Pro): many photos, one set of settings.
  Future<void> _pickBatch() async {
    if (!store.pro) {
      showProSheet(context,
          store: store,
          reason: tr(zh: '批量修复是 Pro 功能:一次选最多 50 张,同样的设置依次处理。', en: 'Batch restore is a Pro feature: pick up to 50 photos and restore them in one go.', zht: '批次修復是 Pro 功能：一次選最多 50 張，同樣的設定依序處理。', ja: '一括復元は Pro の機能です。最大 50 枚をまとめて復元できます。', es: 'Restaurar por lotes es una función Pro: elige hasta 50 fotos y restáuralas de una vez.', pt: 'Restaurar em lote é um recurso Pro: escolha até 50 fotos e restaure de uma vez.', de: 'Stapel-Restaurierung ist eine Pro-Funktion: bis zu 50 Fotos auf einmal.', fr: 'La restauration par lot est une fonction Pro : jusqu’à 50 photos d’un coup.', ko: '일괄 복원은 Pro 기능입니다. 최대 50장을 골라 한 번에 복원하세요.', it: 'Il restauro in lotto è una funzione Pro: scegli fino a 50 foto e restaurale in un colpo.'));
      return;
    }
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final photos = await MediaBridge.pickMany(limit: 50);
      if (photos.isEmpty || !mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => photos.length == 1
            ? LiftScreen(photo: photos.first, store: store, runner: widget.runner)
            : BatchScreen(photos: photos, store: store, runner: widget.runner),
      ));
    } catch (e) {
      if (!mounted) return;
      dsToast(context, describeUpscaleError(e), long: true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pick() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final photo = await MediaBridge.pick();
      if (photo == null || !mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => LiftScreen(photo: photo, store: store, runner: widget.runner),
      ));
    } catch (e) {
      if (!mounted) return;
      dsToast(context, describeUpscaleError(e), long: true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _open(LiftRecord r) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ResultScreen(record: r, store: store, fresh: false),
      ));

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            if (!store.loaded) return const SizedBox.shrink();
            final remaining = store.remainingToday();
            final last = store.history.isEmpty ? null : store.history.first;
            final lastOk = last != null && File(store.outputPath(last)).existsSync() && File(store.sourcePath(last)).existsSync();
            return Column(children: [
              SizedBox(
                height: 56,
                child: Row(children: [
                  const SizedBox(width: 24),
                  Expanded(child: Text(Branding.appName, style: display(19, FontWeight.w600, color: c.ink))),
                  if (!store.pro)
                    Flexible(child: InkWell(
                      onTap: () => showProSheet(context, store: store),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                        child: Text(
                          tr(
                            zh: '今天还剩 $remaining/${PhotoLiftStore.freeDailyLimit} 张',
                            en: '$remaining of ${PhotoLiftStore.freeDailyLimit} free left today',
                            zht: '今天還剩 $remaining/${PhotoLiftStore.freeDailyLimit} 張',
                            ja: '本日の無料残り $remaining/${PhotoLiftStore.freeDailyLimit}',
                            es: 'Hoy quedan $remaining de ${PhotoLiftStore.freeDailyLimit} gratis',
                            pt: 'Hoje restam $remaining de ${PhotoLiftStore.freeDailyLimit} grátis',
                            de: 'Heute noch $remaining von ${PhotoLiftStore.freeDailyLimit} gratis',
                            fr: 'Encore $remaining sur ${PhotoLiftStore.freeDailyLimit} gratuites aujourd’hui', ko: '오늘 무료 $remaining/${PhotoLiftStore.freeDailyLimit}장 남음', it: 'Oggi ne restano $remaining su ${PhotoLiftStore.freeDailyLimit} gratis',
                          ),
                          maxLines: 2,
                          textAlign: TextAlign.right,
                          style: sys(11, FontWeight.w400, color: c.muted, tabular: true),
                        ),
                      ),
                    )),
                  IconButton(
                    tooltip: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', es: 'Ajustes', pt: 'Ajustes', de: 'Einstellungen', fr: 'Réglages', ko: '설정', it: 'Impostazioni'),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store))),
                    icon: Icon(Icons.more_horiz, color: c.muted),
                  ),
                  const SizedBox(width: 8),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
                  children: [
                    Text(
                      tr(zh: '修复一张照片。', en: 'Restore a photo.', zht: '修復一張照片。', ja: '写真を復元する。', es: 'Restaura una foto.', pt: 'Restaure uma foto.', de: 'Ein Foto restaurieren.', fr: 'Restaurez une photo.', ko: '사진을 복원하세요.', it: 'Restaura una foto.'),
                      style: display(28, FontWeight.w600, height: 34, color: c.ink),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tr(zh: '细节在本机修复，不上传任何东西。', en: 'Details restored on your device. Nothing uploaded.', zht: '細節在本機修復，不上傳任何東西。', ja: '細部はこの端末で復元。何もアップロードしません。', es: 'Detalles restaurados en tu dispositivo. Nada se sube.', pt: 'Detalhes restaurados no seu aparelho. Nada é enviado.', de: 'Details werden auf deinem Gerät restauriert. Nichts wird hochgeladen.', fr: 'Détails restaurés sur votre appareil. Rien n’est envoyé.', ko: '디테일은 기기에서 복원됩니다. 아무것도 업로드하지 않습니다.', it: 'Dettagli restaurati sul dispositivo. Nulla viene caricato.'),
                      style: sys(13, FontWeight.w400, color: c.muted),
                    ),
                    const SizedBox(height: 22),
                    if (lastOk) ...[
                      CompareSlider(
                        before: File(store.sourcePath(last)),
                        after: File(store.outputPath(last)),
                        aspectRatio: 1.45,
                        afterLabel: scaleRestored(last.scale),
                        loupeSize: Size(last.outWidth.toDouble(), last.outHeight.toDouble()),
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                          child: Text(
                            tr(zh: '最近一次修复 · ${last.outWidth} × ${last.outHeight}', en: 'Last restored · ${last.outWidth} × ${last.outHeight}', zht: '最近一次修復 · ${last.outWidth} × ${last.outHeight}', ja: '前回の復元 · ${last.outWidth} × ${last.outHeight}', es: 'Última restaurada · ${last.outWidth} × ${last.outHeight}', pt: 'Última restaurada · ${last.outWidth} × ${last.outHeight}', de: 'Zuletzt restauriert · ${last.outWidth} × ${last.outHeight}', fr: 'Dernière restaurée · ${last.outWidth} × ${last.outHeight}', ko: '최근 복원 · ${last.outWidth} × ${last.outHeight}', it: 'Ultima restaurata · ${last.outWidth} × ${last.outHeight}'),
                            style: sys(12, FontWeight.w400, color: c.muted, tabular: true),
                          ),
                        ),
                        DsLink(label: tr(zh: '打开', en: 'Open', zht: '打開', ja: '開く', es: 'Abrir', pt: 'Abrir', de: 'Öffnen', fr: 'Ouvrir', ko: '열기', it: 'Apri'), onPressed: () => _open(last)),
                      ]),
                    ] else
                      const _EmptyStage(),
                    if (store.history.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      Row(children: [
                        Expanded(
                          child: Text(
                            tr(zh: '最近修复', en: 'Recent restorations', zht: '最近修復', ja: '最近の復元', es: 'Restauraciones recientes', pt: 'Restaurações recentes', de: 'Letzte Restaurierungen', fr: 'Restaurations récentes', ko: '최근 복원', it: 'Restauri recenti'),
                            style: display(18, FontWeight.w600, color: c.ink),
                          ),
                        ),
                        Text('${store.history.length}', style: sys(13, FontWeight.w400, color: c.muted, tabular: true)),
                      ]),
                      const SizedBox(height: 12),
                      GridView.count(
                        crossAxisCount: 3,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 1.2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [for (final r in store.history) _Tile(record: r, store: store, onTap: () => _open(r))],
                      ),
                    ],
                    if (!store.pro) ...[
                      const SizedBox(height: 14),
                      Text(
                        tr(
                          zh: '免费版：每天 ${PhotoLiftStore.freeDailyLimit} 张，2 倍放大。原图不会被改动。',
                          en: 'Free: ${PhotoLiftStore.freeDailyLimit} photos daily, 2x scale. Originals are unchanged.',
                          zht: '免費版：每天 ${PhotoLiftStore.freeDailyLimit} 張，2 倍放大。原圖不會被改動。',
                          ja: '無料版：1日 ${PhotoLiftStore.freeDailyLimit} 枚・2倍拡大。元の写真は変更されません。',
                          es: 'Gratis: ${PhotoLiftStore.freeDailyLimit} fotos al día, escala 2x. Los originales no cambian.',
                          pt: 'Grátis: ${PhotoLiftStore.freeDailyLimit} fotos por dia, escala 2x. Os originais não mudam.',
                          de: 'Gratis: ${PhotoLiftStore.freeDailyLimit} Fotos pro Tag, 2-fach. Originale bleiben unverändert.',
                          fr: 'Gratuit : ${PhotoLiftStore.freeDailyLimit} photos par jour, échelle 2x. Les originaux restent intacts.', ko: '무료: 하루 ${PhotoLiftStore.freeDailyLimit}장, 2배 확대. 원본은 바뀌지 않습니다.', it: 'Gratis: ${PhotoLiftStore.freeDailyLimit} foto al giorno, scala 2x. Gli originali non cambiano.',
                        ),
                        style: sys(11, FontWeight.w400, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 6, 24, 2),
                child: DsButton(
                  label: _picking
                      ? tr(zh: '正在打开相册…', en: 'Opening Photos…', zht: '正在開啟相簿…', ja: '写真を開いています…', es: 'Abriendo Fotos…', pt: 'Abrindo Fotos…', de: 'Fotos wird geöffnet …', fr: 'Ouverture de Photos…', ko: '사진 여는 중…', it: 'Apertura di Foto…')
                      : tr(zh: '选择照片', en: 'Choose a photo', zht: '選擇照片', ja: '写真を選ぶ', es: 'Elegir una foto', pt: 'Escolher uma foto', de: 'Foto auswählen', fr: 'Choisir une photo', ko: '사진 선택', it: 'Scegli una foto'),
                  icon: Icons.photo_outlined,
                  onPressed: _picking ? null : _pick,
                ),
              ),
              ListenableBuilder(
                listenable: PackManager.instance,
                builder: (context, _) => !PackManager.instance.supported
                    ? const SizedBox.shrink()
                    : DsLink(
                        label: store.pro
                            ? tr(zh: '批量修复', en: 'Batch restore', zht: '批次修復', ja: '一括復元', es: 'Restaurar por lotes', pt: 'Restaurar em lote', de: 'Stapel-Restaurierung', fr: 'Restauration par lot', ko: '일괄 복원', it: 'Restauro in lotto')
                            : tr(zh: '批量修复 · Pro', en: 'Batch restore · Pro', zht: '批次修復 · Pro', ja: '一括復元 · Pro', es: 'Restaurar por lotes · Pro', pt: 'Restaurar em lote · Pro', de: 'Stapel-Restaurierung · Pro', fr: 'Restauration par lot · Pro', ko: '일괄 복원 · Pro', it: 'Restauro in lotto · Pro'),
                        icon: Icons.burst_mode_outlined,
                        onPressed: _picking ? null : _pickBatch,
                      ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: DsLink(
                  label: tr(zh: '关于本机修复', en: 'About on-device restoration', zht: '關於本機修復', ja: '端末内での復元について', es: 'Sobre la restauración en el dispositivo', pt: 'Sobre a restauração no aparelho', de: 'Über die Restaurierung auf dem Gerät', fr: 'À propos de la restauration sur l’appareil', ko: '기기 내 복원에 대하여', it: 'Info sul restauro sul dispositivo'),
                  onPressed: () => openTextPage(
                    context,
                    tr(zh: '关于本机修复', en: 'About on-device restoration', zht: '關於本機修復', ja: '端末内での復元について', es: 'Sobre la restauración en el dispositivo', pt: 'Sobre a restauração no aparelho', de: 'Über die Restaurierung auf dem Gerät', fr: 'À propos de la restauration sur l’appareil', ko: '기기 내 복원에 대하여', it: 'Info sul restauro sul dispositivo'),
                    Branding.aboutText,
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _EmptyStage extends StatelessWidget {
  const _EmptyStage();

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 220),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.compare_outlined, size: 34, color: c.muted),
        const SizedBox(height: 14),
        Text(
          tr(zh: '还没有修复过的照片', en: 'Nothing restored yet', zht: '還沒有修復過的照片', ja: 'まだ復元した写真はありません', es: 'Aún no has restaurado nada', pt: 'Nada restaurado ainda', de: 'Noch nichts restauriert', fr: 'Rien de restauré pour l\'instant', ko: '아직 복원한 사진이 없습니다', it: 'Ancora nessun restauro'),
          style: display(17, FontWeight.w600, color: c.ink),
        ),
        const SizedBox(height: 8),
        Text(
          tr(zh: '选一张模糊的翻拍或扫描老照片，修复后会在这里前后对比。', en: 'Pick a blurry scan or re-photographed print. The before and after will appear here.', zht: '選一張模糊的翻拍或掃描老照片，修復後會在這裡前後對比。', ja: 'ぼやけたスキャンやプリントの写真を選ぶと、ここでビフォー・アフターを比べられます。', es: 'Elige un escaneo borroso o una foto impresa fotografiada. Aquí verás el antes y el después.', pt: 'Escolha um scan borrado ou uma foto impressa refotografada. O antes e depois aparece aqui.', de: 'Wähle einen unscharfen Scan oder abfotografierten Abzug. Vorher und Nachher erscheinen hier.', fr: 'Choisissez un scan flou ou un tirage rephotographié. L’avant et l’après apparaîtront ici.', ko: '흐린 스캔이나 다시 찍은 인화 사진을 골라 보세요. 전후 비교가 여기에 표시됩니다.', it: 'Scegli una scansione sfocata o una stampa rifotografata. Qui vedrai il prima e il dopo.'),
          textAlign: TextAlign.center,
          style: sys(13, FontWeight.w400, height: 19, color: c.muted),
        ),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.record, required this.store, required this.onTap});
  final LiftRecord record;
  final PhotoLiftStore store;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Semantics(
      button: true,
      label: '${scaleRestored(record.scale)}${record.engine.isAi ? '' : ' · ${record.engine.label}'}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DsRadius.control),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(DsRadius.control),
          child: Stack(fit: StackFit.expand, children: [
            ColoredBox(color: c.line),
            Image.file(
              File(store.outputPath(record)),
              fit: BoxFit.cover,
              cacheWidth: (140 * MediaQuery.devicePixelRatioOf(context)).round(),
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: c.muted),
            ),
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
                child: Text('${record.scale}x${record.engine.isAi ? '' : ' ·'}', style: sys(10, FontWeight.w700, color: c.accent)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
