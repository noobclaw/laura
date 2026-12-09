import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../app_theme.dart';
import '../engine/output.dart';
import '../engine/picker.dart';
import '../pro.dart';
import '../store.dart';
import 'frames_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';

/// Shoot the burst inside the app instead of switching to the camera app and
/// back.
///
/// The point is not a better camera — the phone's own is better — it is that
/// **every frame in the burst is shot with the same settings**. Focus and
/// exposure are locked before the first shot and stay locked to the last, so
/// the stack does not have to throw away frames the camera decided to
/// re-meter halfway through. What it deliberately does *not* claim: it cannot
/// set a long exposure. Flutter's camera plugin exposes no shutter control on
/// either platform, so each frame is whatever the phone chooses.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, required this.store});
  final AstroStore store;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

/// Burst lengths offered. All of them are always shown; the ones above the
/// user's tier limit carry a lock and open the unlock sheet, the same way the
/// stacking modes do. Hiding them instead left a free user looking at a lone
/// "4" with no way to find out the others exist.
const List<int> kBurstCounts = [2, 4, 6, 16, 32];

/// Gap between shots. Long enough that the sensor is not still reading out
/// the previous frame, short enough that a 32-frame burst is under a minute.
const Duration kBurstGap = Duration(milliseconds: 400);

class _CaptureScreenState extends State<CaptureScreen> with WidgetsBindingObserver {
  CameraController? _controller;

  /// Set when the camera could not be opened: shown on screen with the reason
  /// rather than leaving a black rectangle.
  String? _error;
  bool _permanentlyDenied = false;

  int _count = 6;
  bool _shooting = false;
  bool _stopRequested = false;
  int _shot = 0;

  /// Keep the individual frames in Photos, not only the stack made from them.
  ///
  /// Default on, and deliberately so: anything that opens a camera is
  /// expected to keep what it shot. The burst otherwise lives in a scratch
  /// folder the frames screen deletes on the way out, and a user who stacked
  /// 32 frames and then went back would have lost all 32 originals with no
  /// warning.
  bool _keepOriginals = true;

  /// Guards the async gap inside [_open]: a lifecycle transition that lands
  /// while `initialize()` is in flight must invalidate the controller that
  /// eventually arrives, or the screen comes back to a frozen preview it
  /// thinks is live.
  int _openGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _count = widget.store.frameLimit >= 16 ? 16 : 6;
    _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _controller = null;
    super.dispose();
  }

  /// Set when the app went to the background mid-burst: the controller
  /// cannot be torn down under an in-flight `takePicture` (that is a native
  /// crash on several Android devices), so the burst loop does it on the way
  /// out instead.
  bool _teardownAfterBurst = false;

  /// The OS hands the camera to whatever comes to the front, and a controller
  /// that was alive across that hand-off comes back dead (a frozen preview on
  /// Android, a black one on iOS). So it is torn down on the way out and
  /// rebuilt on the way back in — never merely paused.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      // Invalidate any `_open()` currently awaiting `initialize()`: the
      // controller it is about to produce belongs to a session the OS has
      // already taken the camera away from.
      _openGeneration++;
      if (_shooting) {
        _stopRequested = true;
        _teardownAfterBurst = true;
        return;
      }
      _controller = null;
      c?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && c == null && !_shooting) {
      // No "already opening" guard: an open that was in flight when we went
      // to the background never lands (its generation is stale), so the case
      // where one is outstanding is exactly the case that most needs a fresh
      // open — guarding on it left a permanent spinner.
      _open();
    }
  }

  /// Delete a burst folder nothing took ownership of. Every early exit from
  /// [_shoot] goes through here: only the path that hands the folder to the
  /// frames screen leaves it on disk, and that screen deletes it itself.
  Future<void> _discard(Directory? dir) async {
    if (dir == null) return;
    try {
      await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('burst cleanup skipped: $e');
    }
  }

  /// Finish the teardown the lifecycle handler had to defer.
  Future<void> _drainTeardown() async {
    if (!_teardownAfterBurst) return;
    _teardownAfterBurst = false;
    final c = _controller;
    _controller = null;
    await c?.dispose();
    if (mounted) setState(() {});
  }

  Future<void> _open() async {
    final generation = ++_openGeneration;
    setState(() {
      _error = null;
      _permanentlyDenied = false;
    });
    try {
      final cameras = await availableCameras();
      if (generation != _openGeneration) return;
      if (cameras.isEmpty) {
        _fail(tr(
          zh: '这台设备上找不到可用的相机。',
          en: 'No usable camera was found on this device.', zht: '這台裝置上找不到可用的相機。', ja: 'この端末に使えるカメラが見つかりません。', ko: '이 기기에서 사용할 수 있는 카메라를 찾지 못했습니다.', de: 'Auf diesem Gerät wurde keine nutzbare Kamera gefunden.', fr: 'Aucun appareil photo utilisable sur cet appareil.', es: 'No se encontró ninguna cámara utilizable en este dispositivo.', pt: 'Nenhuma câmera utilizável foi encontrada neste aparelho.', it: 'Nessuna fotocamera utilizzabile su questo dispositivo.',
        ));
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        // `ultraHigh` (~2160p, 8.3 MP), not `max`: the sensor's own maximum
        // on a 48 MP or 108 MP phone would be refused by the stacker's
        // `kMaxFramePixels` cap of 26 MP, and 8.3 MP is comfortably under it.
        // Not `veryHigh` either — that is 1080p, i.e. a 2 MP stack out of a
        // phone whose camera app shoots 12 MP, which is what shipped in the
        // first cut of this screen.
        ResolutionPreset.ultraHigh,
        // Stills only. The Android manifest strips RECORD_AUDIO to match, so
        // the store page never asks the user for a microphone.
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted || generation != _openGeneration) {
        await controller.dispose();
        return;
      }
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      setState(() {
        _controller = controller;
      });
    } on CameraException catch (e) {
      if (generation != _openGeneration) return;
      _fail(_cameraMessage(e), permanent: _isDenied(e));
    } catch (e) {
      if (generation != _openGeneration) return;
      _fail('${tr(zh: '相机打不开', en: 'The camera could not be opened', zht: '相機無法開啟', ja: 'カメラを開けませんでした', ko: '카메라를 열지 못했습니다', de: 'Die Kamera ließ sich nicht öffnen', fr: 'Impossible d’ouvrir l’appareil photo', es: 'No se pudo abrir la cámara', pt: 'Não foi possível abrir a câmera', it: 'Impossibile aprire la fotocamera')}: $e');
    }
  }

  void _fail(String message, {bool permanent = false}) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _permanentlyDenied = permanent;
      _controller = null;
    });
  }

  bool _isDenied(CameraException e) =>
      e.code == 'CameraAccessDenied' ||
      e.code == 'CameraAccessDeniedWithoutPrompt' ||
      e.code == 'CameraAccessRestricted';

  String _cameraMessage(CameraException e) {
    if (_isDenied(e)) {
      return tr(
        zh: '没有相机权限,无法连拍。你可以在系统设置里允许本应用使用相机,或者改用「从相册选择」。',
        en: 'Camera permission was denied, so the burst cannot run. Allow camera access for this app in system settings, or pick photos from the library instead.', zht: '沒有相機權限，無法連拍。你可以在系統設定中允許本應用程式使用相機，或改用「從相簿選擇」。', ja: 'カメラが許可されていないため、連写できません。設定でカメラを許可するか、ライブラリから写真を選んでください。', ko: '카메라 권한이 없어 연사를 할 수 없습니다. 설정에서 카메라를 허용하거나 보관함에서 사진을 고르세요.', de: 'Kein Kamerazugriff, daher keine Serienaufnahme. Erlaube den Kamerazugriff in den Einstellungen oder wähle Fotos aus der Mediathek.', fr: 'Accès à l’appareil photo refusé : la rafale est impossible. Autorisez-le dans Réglages ou choisissez des photos dans la photothèque.', es: 'Se denegó el permiso de cámara, así que no puede hacerse la ráfaga. Permite la cámara en Ajustes o elige fotos de la fototeca.', pt: 'A permissão de câmera foi negada, então a sequência não pode ser feita. Permita a câmera em Ajustes ou escolha fotos da biblioteca.', it: 'Permesso fotocamera negato: la raffica non può partire. Consenti la fotocamera in Impostazioni o scegli le foto dalla libreria.',
      );
    }
    return '${tr(zh: '相机打不开', en: 'The camera could not be opened', zht: '相機無法開啟', ja: 'カメラを開けませんでした', ko: '카메라를 열지 못했습니다', de: 'Die Kamera ließ sich nicht öffnen', fr: 'Impossible d’ouvrir l’appareil photo', es: 'No se pudo abrir la cámara', pt: 'Não foi possível abrir a câmera', it: 'Impossibile aprire la fotocamera')}: ${e.description ?? e.code}';
  }

  /// Lock focus and exposure, then take [_count] shots into a scratch folder.
  Future<void> _shoot() async {
    final c = _controller;
    if (c == null || _shooting) return;
    setState(() {
      _shooting = true;
      _stopRequested = false;
      _shot = 0;
    });
    Directory? dir;
    final files = <String>[];
    try {
      dir = await WorkDirs.fresh('burst');
      // Locking is best-effort: some devices report the mode as unsupported,
      // and a burst with auto-exposure is still worth having.
      for (final lock in [
        () => c.setFocusMode(FocusMode.locked),
        () => c.setExposureMode(ExposureMode.locked),
      ]) {
        try {
          await lock();
        } on CameraException catch (e) {
          debugPrint('capture lock unsupported: ${e.code}');
        }
      }
      for (var i = 0; i < _count; i++) {
        if (_stopRequested || !mounted || _controller == null) break;
        final shot = await c.takePicture();
        final path = '${dir.path}/burst-${(i + 1).toString().padLeft(3, '0')}.jpg';
        await File(shot.path).copy(path);
        try {
          await File(shot.path).delete();
        } catch (_) {}
        files.add(path);
        if (!mounted) break;
        setState(() => _shot = i + 1);
        if (i + 1 < _count) await Future<void>.delayed(kBurstGap);
      }
    } on CameraException catch (e) {
      if (mounted) showNotice(context, _cameraMessage(e));
    } catch (e) {
      if (mounted) {
        showNotice(context,
            '${tr(zh: '连拍中断', en: 'The burst stopped', zht: '連拍中斷', ja: '連写が止まりました', ko: '연사가 중단되었습니다', de: 'Die Serie wurde abgebrochen', fr: 'La rafale s’est arrêtée', es: 'La ráfaga se detuvo', pt: 'A sequência parou', it: 'La raffica si è fermata')}: $e');
      }
    } finally {
      // Hand the metering back, so leaving the screen does not leave the
      // camera locked for the next app.
      try {
        await c.setFocusMode(FocusMode.auto);
        await c.setExposureMode(ExposureMode.auto);
      } catch (_) {}
      _shooting = false;
      await _drainTeardown();
      if (mounted) setState(() {});
    }

    // The burst is a keeper unless the user said otherwise: these are the
    // originals, and the folder they live in is deleted the moment the frames
    // screen goes away.
    if (_keepOriginals && files.isNotEmpty) {
      final saved = await saveManyToPhotos(files);
      if (!mounted) return;
      if (saved.error != null) {
        showNotice(
          context,
          saved.error!,
          action: saved.permanentlyDenied
              ? SnackBarAction(
                  label: tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
                  onPressed: openSystemSettings)
              : null,
        );
      }
    }

    if (!mounted) return;
    if (files.length < kMinStackFramesUi) {
      await _discard(dir);
      if (!mounted) return;
      showNotice(
          context,
          tr(
            zh: '只拍到 ${files.length} 张,叠加至少需要 2 张。',
            en: 'Only ${files.length} frame(s) were captured; stacking needs at least two.', zht: '只拍到 ${files.length} 張，疊加至少需要 2 張。', ja: '撮れたのは ${files.length} 枚だけです。重ねるには 2 枚以上必要です。', ko: '${files.length}장만 찍혔습니다. 합성에는 2장 이상 필요합니다.', de: 'Nur ${files.length} Bild(er) aufgenommen; zum Stapeln braucht es mindestens zwei.', fr: 'Seulement ${files.length} image(s) prise(s) ; il en faut au moins deux pour empiler.', es: 'Solo se tomaron ${files.length} fotograma(s); se necesitan al menos dos.', pt: 'Só ${files.length} quadro(s) foram capturados; são necessários pelo menos dois.', it: 'Solo ${files.length} fotogramma/i scattati: ne servono almeno due.',
          ));
      return;
    }
    final imported = await FrameImporter.fromPaths(files);
    if (!mounted) return;
    if (imported.frames.length < kMinStackFramesUi) {
      await _discard(dir);
      if (!mounted) return;
      showNotice(
          context,
          tr(
            zh: '拍下的照片读不出来,请改用「从相册选择」。',
            en: 'The captured photos could not be read — pick photos from the library instead.', zht: '拍下的照片無法讀取——請改從相簿選擇。', ja: '撮影した写真を読み込めません。ライブラリから選んでください。', ko: '찍은 사진을 읽을 수 없습니다. 보관함에서 고르세요.', de: 'Die Aufnahmen ließen sich nicht lesen – wähle Fotos aus der Mediathek.', fr: 'Les photos prises sont illisibles – choisissez-les dans la photothèque.', es: 'No se pudieron leer las fotos tomadas; elige fotos de la fototeca.', pt: 'Não foi possível ler as fotos tiradas; escolha fotos da biblioteca.', it: 'Impossibile leggere le foto scattate: scegli le foto dalla libreria.',
          ));
      return;
    }
    await Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => FramesScreen(
        store: widget.store,
        frames: imported.frames,
        scratchDir: dir?.path,
      ),
    ));
  }

  // Buying Pro from a locked chip must unlock the chips right here, not
  // after the screen is reopened.
  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.store, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final ds = DsColors.of(context);
    final c = _controller;
    final limit = widget.store.frameLimit;
    return PopScope(
      canPop: !_shooting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _shooting) setState(() => _stopRequested = true);
      },
      child: Scaffold(
        backgroundColor: ds.bg,
        appBar: DsTopBar(
          title: tr(zh: '连拍一组', en: 'Capture a burst', zht: '連拍一組', ja: '連写する', ko: '연사 촬영', de: 'Serie aufnehmen', fr: 'Prendre une rafale', es: 'Hacer una ráfaga', pt: 'Fazer uma sequência', it: 'Scatta una raffica'),
          onBack: _shooting ? () => setState(() => _stopRequested = true) : null,
        ),
        body: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(DsRadius.card),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Stack(fit: StackFit.expand, children: [
                        _preview(c),
                        if (c != null && c.value.isInitialized)
                          Positioned(
                            left: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(color: ds.accent, borderRadius: BorderRadius.circular(DsRadius.control)),
                              child: Text(tr(zh: '实时相机预览', en: 'Live camera preview', zht: '即時相機預覽', ja: 'カメラのライブ映像', ko: '실시간 카메라 미리보기', de: 'Live-Kamerabild', fr: 'Aperçu caméra en direct', es: 'Vista previa en directo', pt: 'Prévia ao vivo', it: 'Anteprima dal vivo'), style: sys(10, FontWeight.w600, color: ds.onAccent)),
                            ),
                          ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(children: [
                    Expanded(child: Text(tr(zh: '拍几张?', en: 'How many frames?', zht: '拍幾張？', ja: '何枚撮りますか?', ko: '몇 장 찍을까요?', de: 'Wie viele Bilder?', fr: 'Combien d’images ?', es: '¿Cuántos fotogramas?', pt: 'Quantos quadros?', it: 'Quanti fotogrammi?'), style: display(24, FontWeight.w600, color: ds.ink))),
                    DsTag(widget.store.pro
                        ? tr(zh: 'Pro · 最多 $kProFrameLimit', en: 'Pro · up to $kProFrameLimit', zht: 'Pro · 最多 $kProFrameLimit', ja: 'Pro · 最大 $kProFrameLimit', ko: 'Pro · 최대 $kProFrameLimit', de: 'Pro · bis $kProFrameLimit', fr: 'Pro · jusqu’à $kProFrameLimit', es: 'Pro · hasta $kProFrameLimit', pt: 'Pro · até $kProFrameLimit', it: 'Pro · fino a $kProFrameLimit')
                        : tr(zh: '免费最多 $kFreeFrameLimit', en: 'Free up to $kFreeFrameLimit', zht: '免費最多 $kFreeFrameLimit', ja: '無料は最大 $kFreeFrameLimit', ko: '무료 최대 $kFreeFrameLimit', de: 'Gratis bis $kFreeFrameLimit', fr: 'Gratuit jusqu’à $kFreeFrameLimit', es: 'Gratis hasta $kFreeFrameLimit', pt: 'Grátis até $kFreeFrameLimit', it: 'Gratis fino a $kFreeFrameLimit')),
                  ]),
                  const SizedBox(height: 12),
                  // Counts above the tier limit stay on screen marked Pro,
                  // rather than vanishing, and explain themselves when tapped.
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final n in kBurstCounts)
                      DsChip(
                        label: n > limit ? '$n · Pro' : '$n',
                        selected: _count == n,
                        onTap: _shooting
                            ? null
                            : () {
                                if (n > limit) {
                                  showProSheet(context,
                                      reason: tr(
                                        zh: '免费版一次最多叠 $kFreeFrameLimit 张,所以连拍也停在这里。Pro 之后一次可以连拍并叠加 $kProFrameLimit 张。',
                                        en: 'The free tier stacks $kFreeFrameLimit frames at a time, so the burst stops there too. With Pro you can shoot and stack $kProFrameLimit.', zht: '免費版一次最多疊 $kFreeFrameLimit 張，所以連拍也停在這裡。升級 Pro 後一次可以連拍並疊加 $kProFrameLimit 張。', ja: '無料版は一度に $kFreeFrameLimit 枚まで重ねられるので、連写もそこまでです。Pro なら $kProFrameLimit 枚まで撮って重ねられます。', ko: '무료 버전은 한 번에 $kFreeFrameLimit장까지 합성하므로 연사도 거기까지입니다. Pro는 $kProFrameLimit장까지 찍고 합성합니다.', de: 'Kostenlos werden $kFreeFrameLimit Bilder auf einmal gestapelt, daher endet auch die Serie dort. Mit Pro sind $kProFrameLimit möglich.', fr: 'La version gratuite empile $kFreeFrameLimit images à la fois, la rafale s’arrête donc là. Avec Pro, vous pouvez en prendre et empiler $kProFrameLimit.', es: 'La versión gratuita apila $kFreeFrameLimit fotogramas a la vez, así que la ráfaga se detiene ahí. Con Pro puedes tomar y apilar $kProFrameLimit.', pt: 'A versão grátis empilha $kFreeFrameLimit quadros por vez, então a sequência para aí. Com o Pro você tira e empilha $kProFrameLimit.', it: 'La versione gratuita impila $kFreeFrameLimit fotogrammi alla volta, quindi anche la raffica si ferma lì. Con Pro puoi scattarne e impilarne $kProFrameLimit.',
                                      ));
                                  return;
                                }
                                setState(() => _count = n);
                              },
                      ),
                  ]),
                  const SizedBox(height: 14),
                  Container(
                    constraints: const BoxConstraints(minHeight: 52),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ds.line))),
                    child: Row(children: [
                      Expanded(child: Text(tr(zh: '把原片存进相册', en: 'Keep originals in Photos', zht: '把原片存進相簿', ja: '元の写真を写真アプリに残す', ko: '원본을 사진에 보관', de: 'Originale in Fotos behalten', fr: 'Garder les originaux dans Photos', es: 'Guardar originales en Fotos', pt: 'Manter originais em Fotos', it: 'Conserva gli originali in Foto'), style: sys(14, FontWeight.w400, color: ds.ink))),
                      Switch.adaptive(value: _keepOriginals, onChanged: _shooting ? null : (v) => setState(() => _keepOriginals = v)),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    tr(
                      zh: '把手机架稳。开始后对焦和曝光会锁住,$_count 张全部用同一组参数拍。快门时长由系统决定,这里不能设置长曝光。',
                      en: 'Brace the phone. Focus and exposure lock when the burst starts, so all $_count frames share one setting. The system chooses the shutter speed; this screen cannot set a long exposure.', zht: '把手機架穩。開始後對焦與曝光會鎖定，$_count 張全部用同一組參數拍。快門時間由系統決定，這裡不能設定長曝光。', ja: 'スマホを固定してください。開始するとピントと露出が固定され、$_count 枚すべて同じ設定で撮ります。シャッター速度はシステムが決め、この画面では長時間露光を設定できません。', ko: '휴대폰을 고정하세요. 시작하면 초점과 노출이 고정되어 $_count장 모두 같은 설정으로 찍습니다. 셔터 속도는 시스템이 정하며 이 화면에서는 장노출을 설정할 수 없습니다.', de: 'Telefon abstützen. Fokus und Belichtung werden beim Start fixiert, alle $_count Bilder haben dieselbe Einstellung. Die Verschlusszeit wählt das System; eine Langzeitbelichtung lässt sich hier nicht einstellen.', fr: 'Calez le téléphone. La mise au point et l’exposition se verrouillent au départ : les $_count images ont le même réglage. Le système choisit la vitesse ; cet écran ne peut pas régler de pose longue.', es: 'Apoya el teléfono. El enfoque y la exposición se bloquean al empezar, así que los $_count fotogramas comparten ajuste. El sistema elige la velocidad; aquí no se puede fijar una exposición larga.', pt: 'Apoie o celular. Foco e exposição travam no início, então os $_count quadros usam o mesmo ajuste. O sistema escolhe a velocidade; esta tela não define longa exposição.', it: 'Tieni fermo il telefono. Messa a fuoco ed esposizione si bloccano all’avvio: tutti i $_count fotogrammi hanno la stessa impostazione. Il tempo di scatto lo sceglie il sistema; qui non si può impostare una posa lunga.',
                    ),
                    style: sys(12, FontWeight.w400, height: 18, color: ds.muted),
                  ),
                  if (!_keepOriginals) ...[
                    const SizedBox(height: 14),
                    DsNote(
                      text: tr(
                        zh: '关掉「存进相册」时,这组照片只属于这次叠加,叠完就删除。',
                        en: 'When originals are off, burst files belong only to this stack and are deleted afterwards.', zht: '關掉「存進相簿」時，這組照片只屬於這次疊加，疊完就刪除。', ja: 'オフにすると、連写したファイルはこの合成専用になり、終わったら削除されます。', ko: '끄면 연사 파일은 이번 합성에만 쓰이고 끝나면 삭제됩니다.', de: 'Ohne Originale gehören die Serienbilder nur zu diesem Stapel und werden danach gelöscht.', fr: 'Sans originaux, les fichiers de la rafale ne servent qu’à cet empilement et sont supprimés ensuite.', es: 'Sin originales, los archivos de la ráfaga solo sirven para este apilado y se borran después.', pt: 'Sem originais, os arquivos da sequência só servem a este empilhamento e são apagados depois.', it: 'Senza originali, i file della raffica servono solo a questo impilamento e poi vengono eliminati.',
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: _shooting
                  ? DsButton(
                      label: _stopRequested ? tr(zh: '正在停止…', en: 'Stopping…', zht: '正在停止…', ja: '停止中…', ko: '중지하는 중…', de: 'Wird gestoppt …', fr: 'Arrêt…', es: 'Deteniendo…', pt: 'Parando…', it: 'Arresto…') : tr(zh: '停止 · 已拍 $_shot/$_count', en: 'Stop · $_shot of $_count shot', zht: '停止 · 已拍 $_shot/$_count', ja: '停止 · $_shot/$_count 枚', ko: '중지 · $_shot/$_count장', de: 'Stopp · $_shot von $_count', fr: 'Arrêter · $_shot sur $_count', es: 'Detener · $_shot de $_count', pt: 'Parar · $_shot de $_count', it: 'Ferma · $_shot di $_count'),
                      icon: Icons.stop_outlined,
                      secondary: true,
                      onPressed: _stopRequested ? null : () => setState(() => _stopRequested = true),
                    )
                  : DsButton(
                      label: tr(zh: '开始连拍 $_count 张', en: 'Start $_count-frame burst', zht: '開始連拍 $_count 張', ja: '$_count 枚の連写を開始', ko: '$_count장 연사 시작', de: 'Serie mit $_count Bildern', fr: 'Rafale de $_count images', es: 'Ráfaga de $_count fotogramas', pt: 'Sequência de $_count quadros', it: 'Raffica di $_count fotogrammi'),
                      icon: Icons.photo_camera_outlined,
                      onPressed: c == null ? null : _shoot,
                    ),
            ),
            DsLink(
              label: tr(zh: '改为从相册选择', en: 'Pick from Photos instead', zht: '改為從相簿選擇', ja: '写真から選ぶ', ko: '사진에서 고르기', de: 'Stattdessen aus Fotos wählen', fr: 'Choisir dans Photos', es: 'Elegir de Fotos', pt: 'Escolher em Fotos', it: 'Scegli da Foto'),
              onPressed: _shooting ? null : () => Navigator.of(context).pop('pick'),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _preview(CameraController? c) {
    final text = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final error = _error;
    if (error != null) {
      return Container(
        color: cs.surfaceContainerHigh,
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.no_photography_outlined,
                size: 40, color: AstroColors.of(context).bad),
            const SizedBox(height: 14),
            Text(error,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(height: 1.4)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (_permanentlyDenied)
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(minimumSize: const Size(96, 40)),
                    onPressed: openSystemSettings,
                    child: Text(tr(zh: '去系统设置', en: 'Open settings', zht: '開啟系統設定', ja: '設定を開く', ko: '설정 열기', de: 'Einstellungen öffnen', fr: 'Ouvrir Réglages', es: 'Abrir Ajustes', pt: 'Abrir Ajustes', it: 'Apri Impostazioni')),
                  ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(96, 40)),
                  onPressed: _open,
                  child: Text(tr(zh: '再试一次', en: 'Try again', zht: '再試一次', ja: 'もう一度試す', ko: '다시 시도', de: 'Erneut versuchen', fr: 'Réessayer', es: 'Reintentar', pt: 'Tentar de novo', it: 'Riprova')),
                ),
              ],
            ),
          ],
        ),
      );
    }
    if (c == null || !c.value.isInitialized) {
      return Container(
        color: cs.surfaceContainerHigh,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: c.value.previewSize?.height ?? 1,
            height: c.value.previewSize?.width ?? 1,
            child: CameraPreview(c),
          ),
        ),
        // A shutter flash on every frame: the only feedback that a shot
        // actually landed, since the preview itself does not change. Keyed on
        // the counter, so each shot builds a fresh tween that runs 1 → 0.
        if (_shot > 0)
          IgnorePointer(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(_shot),
              tween: Tween(begin: 1, end: 0),
              duration: animMs(context, 260),
              curve: Curves.easeOut,
              builder: (_, v, _) =>
                  Container(color: Colors.white.withValues(alpha: 0.45 * v)),
            ),
          ),
      ],
    );
  }
}
