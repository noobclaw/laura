import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../app_theme.dart';
import '../engine/output.dart';
import '../engine/picker.dart';
import '../engine/stack.dart';
import '../models.dart';
import '../pro.dart';
import '../store.dart';
import 'run_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';

/// The frames the user picked, what is wrong with any of them, and the two
/// decisions that matter before a run: which frame is the reference, and how
/// the rest are combined.
class FramesScreen extends StatefulWidget {
  const FramesScreen({
    super.key,
    required this.store,
    required this.frames,
    this.scratchDir,
  });
  final AstroStore store;
  final List<SourceFrame> frames;

  /// Directory of HEIC renditions written during import, owned by this
  /// screen: it is deleted when the screen goes away, rather than waiting
  /// for the next cold start to sweep it.
  final String? scratchDir;

  @override
  State<FramesScreen> createState() => _FramesScreenState();
}

class _FramesScreenState extends State<FramesScreen> {
  late final List<SourceFrame> _frames = List.of(widget.frames);
  final Set<String> _excluded = {};
  String? _referenceId;

  // Plain defaults, not `late`: `_recompute` calls `_precheck` while it is
  // still deciding the majority exposure, so these must be readable before
  // they are final. An empty majority simply means "no exposure opinion yet".
  int _refWidth = 0;
  /// Bumped whenever the calibration sets change, so the pushed
  /// calibration page rebuilds with them.
  final ValueNotifier<int> _calibRev = ValueNotifier<int>(0);
  int _refHeight = 0;
  String _majorityExposure = '';

  /// Frames the tier limit removed from the selection, so the user is told
  /// rather than left wondering why some boxes are unticked.
  int _trimmedByLimit = 0;
  final Set<String> _trimmedIds = {};
  bool _starting = false;
  late bool _wasPro = widget.store.pro;

  /// Optional calibration sets (Pro). Kept here rather than in the store: a
  /// dark frame is only meaningful for the burst it was shot alongside, so
  /// remembering it across sessions would be a trap.
  final List<SourceFrame> _darks = [];
  final List<SourceFrame> _flats = [];
  final List<String> _calibrationScratch = [];
  final FrameImporter _calibrationImporter = FrameImporter();
  bool _pickingCalibration = false;

  @override
  void initState() {
    super.initState();
    _recompute();
    widget.store.addListener(_onStoreChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _announceTrim());
  }

  @override
  void dispose() {
    _calibRev.dispose();
    widget.store.removeListener(_onStoreChanged);
    for (final scratch in [widget.scratchDir, ..._calibrationScratch]) {
      if (scratch == null) continue;
      Directory(scratch).delete(recursive: true).catchError((Object e) {
        debugPrint('import cleanup skipped: $e');
        return Directory(scratch);
      });
    }
    super.dispose();
  }

  /// One reason line per gated mode — a paywall that says "this is Pro" and
  /// nothing else does not help anyone decide.
  String _modeGateReason(StackMode m) => switch (m) {
        StackMode.median => tr(
            zh: '中值叠加是 Pro 功能:它会自动丢掉只出现在少数帧里的东西 —— 飞机、卫星拖线、热噪点。',
            en: 'Median stacking is a Pro feature: it drops anything that appears in only a few frames — aircraft, satellite trails, hot pixels.', zht: '中值疊加是 Pro 功能：它會自動丟掉只出現在少數幀裡的東西——飛機、衛星拖線、熱噪點。', ja: '中央値合成は Pro の機能です。少数のフレームにしか写らないもの(飛行機、人工衛星の筋、ホットピクセル)を取り除きます。', ko: '중앙값 합성은 Pro 기능입니다. 몇 프레임에만 나타난 비행기·위성 궤적·핫 픽셀을 지웁니다.', de: 'Median-Stapeln ist eine Pro-Funktion: Es entfernt alles, was nur in wenigen Bildern auftaucht – Flugzeuge, Satellitenspuren, Hotpixel.', fr: 'L’empilement médiane fait partie de Pro : il supprime ce qui n’apparaît que sur quelques images – avions, traînées de satellites, pixels chauds.', es: 'El apilado por mediana es de Pro: elimina lo que aparece en pocos fotogramas, como aviones, trazas de satélites y píxeles calientes.', pt: 'O empilhamento por mediana é do Pro: remove o que aparece em poucos quadros, como aviões, rastros de satélites e pixels quentes.', it: 'L’impilamento mediana è una funzione Pro: elimina ciò che compare in pochi fotogrammi, come aerei, scie di satelliti e pixel caldi.'),
        StackMode.kappaSigma => tr(
            zh: 'κ-σ 剪切是 Pro 功能:它按每个像素自己的统计量剔除异常值,既去掉飞机卫星,又比中值多留住降噪效果。',
            en: 'Kappa-sigma is a Pro feature: it rejects outliers by each pixel\'s own statistics, removing aircraft and satellites while keeping more of the noise reduction than median does.', zht: 'κ-σ 剪裁是 Pro 功能：依每個像素自己的統計量剔除異常值，既去掉飛機衛星，又比中值保留更多降噪效果。', ja: 'κ-σ クリップは Pro の機能です。画素ごとの統計で外れ値を除き、飛行機や衛星を消しながら中央値よりノイズ低減を多く残します。', ko: 'κ-σ 클리핑은 Pro 기능입니다. 픽셀마다 통계로 이상값을 버려 비행기·위성을 지우면서 중앙값보다 노이즈 감소를 더 지킵니다.', de: 'Kappa-Sigma ist eine Pro-Funktion: Es verwirft Ausreißer anhand der Statistik jedes Pixels, entfernt Flugzeuge und Satelliten und behält mehr Rauschminderung als Median.', fr: 'Le kappa-sigma fait partie de Pro : il rejette les valeurs aberrantes selon les statistiques de chaque pixel, supprime avions et satellites et garde plus de réduction du bruit que la médiane.', es: 'Kappa-sigma es de Pro: descarta valores atípicos según la estadística de cada píxel, quita aviones y satélites y conserva más reducción de ruido que la mediana.', pt: 'Kappa-sigma é do Pro: descarta valores fora da curva pela estatística de cada pixel, remove aviões e satélites e mantém mais redução de ruído que a mediana.', it: 'Kappa-sigma è una funzione Pro: scarta i valori anomali in base alle statistiche di ogni pixel, toglie aerei e satelliti e conserva più riduzione del rumore della mediana.'),
        StackMode.mean || StackMode.max => '',
      };

  /// Pick a dark or flat set. Both go through the same system picker as the
  /// lights, so neither needs a storage permission.
  Future<void> _pickCalibration(CalibrationSlot slot) async {
    if (_pickingCalibration) return;
    if (!widget.store.canCalibrate) {
      showProSheet(context,
          reason: tr(
            zh: '暗场/平场校准是 Pro 功能:暗场扣掉传感器的热噪与坏点,平场抹平暗角和镜头上的灰尘印。',
            en: 'Dark and flat calibration is a Pro feature: darks subtract the sensor\'s thermal noise and hot pixels, flats even out vignetting and dust shadows.', zht: '暗場/平場校正是 Pro 功能：暗場扣掉感光元件的熱雜訊與壞點，平場抹平暗角和鏡頭上的灰塵印。', ja: 'ダーク/フラット補正は Pro の機能です。ダークはセンサーの熱ノイズとホットピクセルを、フラットは周辺減光とゴミの影を取り除きます。', ko: '다크/플랫 보정은 Pro 기능입니다. 다크는 센서의 열 노이즈와 핫 픽셀을, 플랫은 주변부 감광과 먼지 그림자를 없앱니다.', de: 'Dark-/Flat-Kalibrierung ist eine Pro-Funktion: Darks ziehen Wärmerauschen und Hotpixel ab, Flats gleichen Vignettierung und Staubschatten aus.', fr: 'Le calibrage dark/flat fait partie de Pro : les darks retirent le bruit thermique et les pixels chauds, les flats corrigent le vignetage et les poussières.', es: 'La calibración dark/flat es de Pro: los darks restan el ruido térmico y los píxeles calientes, los flats corrigen el viñeteo y las sombras de polvo.', pt: 'A calibração dark/flat é do Pro: darks removem ruído térmico e pixels quentes, flats corrigem vinheta e sombras de poeira.', it: 'La calibrazione dark/flat è una funzione Pro: i dark tolgono rumore termico e pixel caldi, i flat correggono vignettatura e ombre di polvere.',
          ));
      return;
    }
    setState(() => _pickingCalibration = true);
    try {
      final result = await _calibrationImporter.pickFromLibrary(limit: kMaxCalibrationFrames);
      if (!mounted) return;
      if (result.scratchDir != null) _calibrationScratch.add(result.scratchDir!);
      if (result.error != null) {
        showNotice(context, result.error!,
            action: result.permissionDenied
                ? SnackBarAction(
                    label: tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
                    onPressed: openSystemSettings)
                : null);
        return;
      }
      if (result.frames.isEmpty) {
        // Nothing usable: say why instead of silently doing nothing.
        if (result.skipped.isNotEmpty) showNotice(context, result.skipped.take(3).join('\n'));
        return;
      }
      // Wrong-size calibration frames are rejected here, with the numbers in
      // the message — finding out after a five-minute run would be worse.
      final good = [
        for (final f in result.frames)
          if (f.width == _refWidth && f.height == _refHeight) f
      ];
      final wrong = result.frames.length - good.length;
      if (good.isEmpty) {
        showNotice(
            context,
            tr(
              zh: '这些校准帧是 ${result.frames.first.width}×${result.frames.first.height},和这组照片的 $_refWidth×$_refHeight 不一致,用不了。',
              en: 'Those calibration frames are ${result.frames.first.width}×${result.frames.first.height} while this stack is $_refWidth×$_refHeight, so they cannot be used.', zht: '這些校正幀是 ${result.frames.first.width}×${result.frames.first.height}，和這組照片的 $_refWidth×$_refHeight 不一致，無法使用。', ja: 'このキャリブレーション画像は ${result.frames.first.width}×${result.frames.first.height} で、このセットの $_refWidth×$_refHeight と合わないため使えません。', ko: '이 보정 프레임은 ${result.frames.first.width}×${result.frames.first.height}로, 이 세트의 $_refWidth×$_refHeight와 맞지 않아 쓸 수 없습니다.', de: 'Diese Kalibrierbilder sind ${result.frames.first.width}×${result.frames.first.height}, der Stapel aber $_refWidth×$_refHeight – sie passen nicht.', fr: 'Ces images de calibrage font ${result.frames.first.width}×${result.frames.first.height} alors que la pile fait $_refWidth×$_refHeight : inutilisables.', es: 'Estos fotogramas de calibración son de ${result.frames.first.width}×${result.frames.first.height} y la pila de $_refWidth×$_refHeight, así que no sirven.', pt: 'Estes quadros de calibração têm ${result.frames.first.width}×${result.frames.first.height} e a pilha $_refWidth×$_refHeight, então não servem.', it: 'Questi fotogrammi di calibrazione sono ${result.frames.first.width}×${result.frames.first.height}, la pila è $_refWidth×$_refHeight: non utilizzabili.',
            ));
        return;
      }
      setState(() {
        final target = slot == CalibrationSlot.dark ? _darks : _flats;
        target
          ..clear()
          ..addAll(good.take(kMaxCalibrationFrames));
      });
      final dropped = good.length - (good.length.clamp(0, kMaxCalibrationFrames)) + result.skipped.length;
      if (wrong > 0 || dropped > 0) {
        showNotice(
            context,
            tr(
              zh: '已采用 ${(good.length).clamp(0, kMaxCalibrationFrames)} 张,跳过 ${wrong + dropped} 张(无法读取、画幅不符或超过 $kMaxCalibrationFrames 张上限)。',
              en: 'Using ${(good.length).clamp(0, kMaxCalibrationFrames)}; skipped ${wrong + dropped} (unreadable, wrong pixel size, or over the $kMaxCalibrationFrames-frame cap).', zht: '已採用 ${(good.length).clamp(0, kMaxCalibrationFrames)} 張，略過 ${wrong + dropped} 張（無法讀取、尺寸不符或超過 $kMaxCalibrationFrames 張上限）。', ja: '${(good.length).clamp(0, kMaxCalibrationFrames)} 枚を使用、${wrong + dropped} 枚を除外(読めない、サイズ違い、または上限 $kMaxCalibrationFrames 枚超え)。', ko: '${(good.length).clamp(0, kMaxCalibrationFrames)}장 사용, ${wrong + dropped}장 제외(읽기 불가, 크기 불일치, 또는 $kMaxCalibrationFrames장 초과).', de: '${(good.length).clamp(0, kMaxCalibrationFrames)} verwendet; ${wrong + dropped} übersprungen (unlesbar, falsche Größe oder über $kMaxCalibrationFrames).', fr: '${(good.length).clamp(0, kMaxCalibrationFrames)} utilisées ; ${wrong + dropped} ignorées (illisibles, mauvaise taille ou au-delà de $kMaxCalibrationFrames).', es: 'Se usan ${(good.length).clamp(0, kMaxCalibrationFrames)}; se omiten ${wrong + dropped} (ilegibles, de otro tamaño o por encima de $kMaxCalibrationFrames).', pt: 'Usando ${(good.length).clamp(0, kMaxCalibrationFrames)}; ${wrong + dropped} ignorados (ilegíveis, tamanho errado ou acima de $kMaxCalibrationFrames).', it: 'Usati ${(good.length).clamp(0, kMaxCalibrationFrames)}; saltati ${wrong + dropped} (illeggibili, dimensione errata o oltre $kMaxCalibrationFrames).',
            ));
      }
    } finally {
      if (mounted) {
        setState(() => _pickingCalibration = false);
        _calibRev.value++;
      }
    }
  }

  void _clearCalibration(CalibrationSlot slot) {
    setState(() => (slot == CalibrationSlot.dark ? _darks : _flats).clear());
    _calibRev.value++;
  }

  /// Buying Pro from this screen must put the frames the free limit unticked
  /// straight back in — otherwise the purchase looks like it did nothing.
  void _onStoreChanged() {
    if (_wasPro || !widget.store.pro) return;
    _wasPro = true;
    if (_trimmedIds.isEmpty) return;
    setState(() {
      _excluded.removeAll(_trimmedIds);
      _recompute();
    });
  }

  void _announceTrim() {
    if (!mounted || _trimmedByLimit <= 0) return;
    if (widget.store.pro) {
      showNotice(
          context,
          tr(
            zh: '一次最多叠 $kProFrameLimit 张,已保留前 $kProFrameLimit 张。',
            en: 'Up to $kProFrameLimit frames per stack — the first $kProFrameLimit are kept.', zht: '一次最多疊 $kProFrameLimit 張，已保留前 $kProFrameLimit 張。', ja: '1 回最大 $kProFrameLimit 枚です。最初の $kProFrameLimit 枚を残しました。', ko: '한 번에 최대 $kProFrameLimit장이라 처음 $kProFrameLimit장을 남겼습니다.', de: 'Höchstens $kProFrameLimit Bilder pro Stapel – die ersten $kProFrameLimit bleiben.', fr: '$kProFrameLimit images maximum par pile – les $kProFrameLimit premières sont gardées.', es: 'Máximo $kProFrameLimit por pila: se conservan los primeros $kProFrameLimit.', pt: 'Até $kProFrameLimit por pilha – os primeiros $kProFrameLimit foram mantidos.', it: 'Massimo $kProFrameLimit per pila: restano i primi $kProFrameLimit.',
          ));
      return;
    }
    showProSheet(context,
        reason: tr(
          zh: '免费版一次最多叠 $kFreeFrameLimit 张,你选了 ${_frames.length} 张 —— 已为你保留前 $kFreeFrameLimit 张,其余先取消了勾选。',
          en: 'The free tier stacks $kFreeFrameLimit frames at a time and you picked ${_frames.length}. The first $kFreeFrameLimit are kept; the rest are unticked for now.', zht: '免費版一次最多疊 $kFreeFrameLimit 張，你選了 ${_frames.length} 張——已為你保留前 $kFreeFrameLimit 張，其餘先取消勾選。', ja: '無料版は一度に $kFreeFrameLimit 枚までで、${_frames.length} 枚選ばれています。最初の $kFreeFrameLimit 枚を残し、残りはいったん外しました。', ko: '무료 버전은 한 번에 $kFreeFrameLimit장까지인데 ${_frames.length}장을 골랐습니다. 처음 $kFreeFrameLimit장을 남기고 나머지는 선택을 해제했습니다.', de: 'Kostenlos werden $kFreeFrameLimit Bilder auf einmal gestapelt, gewählt hast du ${_frames.length}. Die ersten $kFreeFrameLimit bleiben, der Rest ist vorerst abgewählt.', fr: 'La version gratuite empile $kFreeFrameLimit images à la fois et vous en avez choisi ${_frames.length}. Les $kFreeFrameLimit premières sont gardées, les autres décochées.', es: 'La versión gratuita apila $kFreeFrameLimit a la vez y elegiste ${_frames.length}. Se conservan los primeros $kFreeFrameLimit; el resto queda sin marcar.', pt: 'A versão grátis empilha $kFreeFrameLimit por vez e você escolheu ${_frames.length}. Os primeiros $kFreeFrameLimit ficam; o resto foi desmarcado.', it: 'La versione gratuita impila $kFreeFrameLimit fotogrammi alla volta e ne hai scelti ${_frames.length}. Restano i primi $kFreeFrameLimit, gli altri sono deselezionati.',
        ));
  }

  /// The size most frames share wins: a burst with one stray screenshot must
  /// not decide that the burst is the odd one out.
  void _recompute() {
    final sizeCount = <String, int>{};
    for (final f in _frames) {
      final k = '${f.width}x${f.height}';
      sizeCount[k] = (sizeCount[k] ?? 0) + 1;
    }
    var bestKey = '';
    var bestN = -1;
    sizeCount.forEach((k, n) {
      if (n > bestN) {
        bestN = n;
        bestKey = k;
      }
    });
    final parts = bestKey.split('x');
    _refWidth = int.tryParse(parts.first) ?? 0;
    _refHeight = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

    final expCount = <String, int>{};
    for (final f in _frames) {
      if (_precheck(f) == FramePrecheck.sizeMismatch) continue;
      expCount[f.exposureKey] = (expCount[f.exposureKey] ?? 0) + 1;
    }
    var expKey = '';
    var expN = -1;
    expCount.forEach((k, n) {
      if (n > expN) {
        expN = n;
        expKey = k;
      }
    });
    _majorityExposure = expKey;

    // Auto-exclude what cannot be stacked, and trim to the tier's limit.
    _excluded.removeWhere((id) => !_frames.any((f) => f.id == id));
    for (final f in _frames) {
      if (_precheck(f) == FramePrecheck.sizeMismatch) _excluded.add(f.id);
    }
    final limit = widget.store.frameLimit;
    var kept = 0;
    _trimmedByLimit = 0;
    _trimmedIds.clear();
    for (final f in _frames) {
      if (_excluded.contains(f.id)) continue;
      kept++;
      if (kept > limit) {
        _excluded.add(f.id);
        _trimmedIds.add(f.id);
        _trimmedByLimit++;
      }
    }
    if (_referenceId == null || _excluded.contains(_referenceId)) {
      _referenceId = _included.isEmpty ? null : _included.first.id;
    }
  }

  FramePrecheck _precheck(SourceFrame f) {
    if (f.width != _refWidth || f.height != _refHeight) {
      return FramePrecheck.sizeMismatch;
    }
    if (_majorityExposure.isNotEmpty && f.exposureKey != _majorityExposure) {
      return FramePrecheck.exposureOutlier;
    }
    return FramePrecheck.ok;
  }

  List<SourceFrame> get _included =>
      [for (final f in _frames) if (!_excluded.contains(f.id)) f];

  int get _referenceIndex {
    final list = _included;
    final i = list.indexWhere((f) => f.id == _referenceId);
    return i < 0 ? 0 : i;
  }

  /// Bytes of scratch space this run will need: one aligned copy of every
  /// included frame, plus the stacked result.
  int get _scratchBytes {
    final n = _included.length;
    if (n == 0 || _refWidth == 0) return 0;
    final d = widget.store.scale.divisor;
    final px = (_refWidth ~/ d) * (_refHeight ~/ d);
    // Calibration frames are decoded to raw too, though only until their
    // master is built; while they are on disk this is the real high-water
    // mark, and understating it is how a run dies at frame 20.
    final calibration =
        widget.store.canCalibrate ? _darks.length + _flats.length + 2 : 0;
    return px * 3 * (n + 1 + calibration);
  }

  void _toggle(SourceFrame f) {
    final pre = _precheck(f);
    if (pre == FramePrecheck.sizeMismatch) {
      showNotice(
          context,
          tr(
            zh: '这张的画幅是 ${f.width}×${f.height},与其余 $_refWidth×$_refHeight 不一致,无法一起叠加。',
            en: 'This frame is ${f.width}×${f.height} while the rest are $_refWidth×$_refHeight — it cannot be stacked with them.', zht: '這張的尺寸是 ${f.width}×${f.height}，與其餘的 $_refWidth×$_refHeight 不一致，無法一起疊加。', ja: 'このフレームは ${f.width}×${f.height}、ほかは $_refWidth×$_refHeight のため一緒に重ねられません。', ko: '이 프레임은 ${f.width}×${f.height}, 나머지는 $_refWidth×$_refHeight라 함께 합성할 수 없습니다.', de: 'Dieses Bild ist ${f.width}×${f.height}, die übrigen $_refWidth×$_refHeight – es lässt sich nicht mitstapeln.', fr: 'Cette image fait ${f.width}×${f.height}, les autres $_refWidth×$_refHeight : impossible de l’empiler avec elles.', es: 'Este fotograma es de ${f.width}×${f.height} y el resto de $_refWidth×$_refHeight: no se puede apilar con ellos.', pt: 'Este quadro tem ${f.width}×${f.height} e os outros $_refWidth×$_refHeight: não dá para empilhar junto.', it: 'Questo fotogramma è ${f.width}×${f.height}, gli altri $_refWidth×$_refHeight: non si può impilare con loro.',
          ));
      return;
    }
    final adding = _excluded.contains(f.id);
    if (adding && _included.length >= widget.store.frameLimit) {
      if (widget.store.pro) {
        showNotice(
            context,
            tr(
              zh: '一次最多叠 $kProFrameLimit 张。',
              en: 'Up to $kProFrameLimit frames per stack.', zht: '一次最多疊 $kProFrameLimit 張。', ja: '1 回最大 $kProFrameLimit 枚です。', ko: '한 번에 최대 $kProFrameLimit장.', de: 'Höchstens $kProFrameLimit Bilder pro Stapel.', fr: '$kProFrameLimit images maximum par pile.', es: 'Máximo $kProFrameLimit por pila.', pt: 'Até $kProFrameLimit por pilha.', it: 'Massimo $kProFrameLimit per pila.',
            ));
      } else {
        showProSheet(context,
            reason: tr(
              zh: '免费版一次最多叠 $kFreeFrameLimit 张,你选的还有更多。',
              en: 'The free tier stacks up to $kFreeFrameLimit frames at a time, and you picked more.', zht: '免費版一次最多疊 $kFreeFrameLimit 張，你選的還有更多。', ja: '無料版は一度に $kFreeFrameLimit 枚までです。それ以上選ばれています。', ko: '무료 버전은 한 번에 $kFreeFrameLimit장까지인데 더 많이 골랐습니다.', de: 'Kostenlos werden bis zu $kFreeFrameLimit Bilder gestapelt, du hast mehr gewählt.', fr: 'La version gratuite empile jusqu’à $kFreeFrameLimit images, vous en avez choisi plus.', es: 'La versión gratuita apila hasta $kFreeFrameLimit y elegiste más.', pt: 'A versão grátis empilha até $kFreeFrameLimit e você escolheu mais.', it: 'La versione gratuita impila fino a $kFreeFrameLimit fotogrammi e ne hai scelti di più.',
            ));
      }
      return;
    }
    setState(() {
      if (adding) {
        _excluded.remove(f.id);
      } else {
        _excluded.add(f.id);
        if (_referenceId == f.id) {
          _referenceId = _included.isEmpty ? null : _included.first.id;
        }
      }
    });
  }

  Future<void> _start() async {
    // Without this guard a double tap pushes two runs, each with its own
    // isolate and its own ~1 GB of scratch files.
    if (_starting) return;
    final list = _included;
    if (list.length < kMinStackFramesUi) {
      showNotice(
          context,
          tr(
            zh: '至少要选 2 张照片才能叠加。',
            en: 'Pick at least two photos to stack.', zht: '至少要選 2 張照片才能疊加。', ja: '重ねるには 2 枚以上選んでください。', ko: '합성하려면 사진을 2장 이상 고르세요.', de: 'Wähle mindestens zwei Fotos zum Stapeln.', fr: 'Choisissez au moins deux photos à empiler.', es: 'Elige al menos dos fotos para apilar.', pt: 'Escolha pelo menos duas fotos para empilhar.', it: 'Scegli almeno due foto da impilare.',
          ));
      return;
    }
    setState(() => _starting = true);
    try {
      final calibrate = widget.store.canCalibrate;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => RunScreen(
          store: widget.store,
          frames: list,
          referenceIndex: _referenceIndex,
          settings: widget.store.settings,
          darkFrames: calibrate ? List.of(_darks) : const [],
          flatFrames: calibrate ? List.of(_flats) : const [],
        ),
      ));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _openCalibration() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ValueListenableBuilder<int>(
        valueListenable: _calibRev,
        builder: (context, _, _) => _CalibrationPage(
          store: widget.store,
          darks: _darks,
          flats: _flats,
          width: _refWidth,
          height: _refHeight,
          onPick: _pickCalibration,
          onClear: _clearCalibration,
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final included = _included;
        final store = widget.store;
        final calibCount = _darks.length + _flats.length;
        return Scaffold(
          backgroundColor: c.bg,
          appBar: DsTopBar(title: tr(zh: '这一叠照片', en: 'This stack', zht: '這一疊照片', ja: 'このセット', ko: '이번 합성', de: 'Dieser Stapel', fr: 'Cette pile', es: 'Esta pila', pt: 'Esta pilha', it: 'Questa pila')),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(tr(zh: '${included.length} 张', en: '${included.length} frames', zht: '${included.length} 張', ja: '${included.length} 枚', ko: '${included.length}장', de: '${included.length} Bilder', fr: '${included.length} images', es: '${included.length} fotos', pt: '${included.length} quadros', it: '${included.length} foto'),
                              style: display(40, FontWeight.w600, color: c.ink, tabular: true)),
                        ),
                        DsTag(store.pro
                            ? tr(zh: 'Pro · 最多 $kProFrameLimit', en: 'Pro · up to $kProFrameLimit', zht: 'Pro · 最多 $kProFrameLimit', ja: 'Pro · 最大 $kProFrameLimit', ko: 'Pro · 최대 $kProFrameLimit', de: 'Pro · bis $kProFrameLimit', fr: 'Pro · jusqu’à $kProFrameLimit', es: 'Pro · hasta $kProFrameLimit', pt: 'Pro · até $kProFrameLimit', it: 'Pro · fino a $kProFrameLimit')
                            : tr(zh: '免费上限 $kFreeFrameLimit', en: 'Free limit $kFreeFrameLimit', zht: '免費上限 $kFreeFrameLimit', ja: '無料は $kFreeFrameLimit 枚まで', ko: '무료 한도 $kFreeFrameLimit', de: 'Gratis-Limit $kFreeFrameLimit', fr: 'Limite gratuite $kFreeFrameLimit', es: 'Límite gratis $kFreeFrameLimit', pt: 'Limite grátis $kFreeFrameLimit', it: 'Limite gratis $kFreeFrameLimit')),
                      ]),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          zh: '$_refWidth × $_refHeight · 预计临时占用 ${formatBytes(_scratchBytes)}',
                          en: '$_refWidth × $_refHeight · estimated scratch ${formatBytes(_scratchBytes)}', zht: '$_refWidth × $_refHeight · 預計暫存 ${formatBytes(_scratchBytes)}', ja: '$_refWidth × $_refHeight · 一時領域 約 ${formatBytes(_scratchBytes)}', ko: '$_refWidth × $_refHeight · 임시 공간 약 ${formatBytes(_scratchBytes)}', de: '$_refWidth × $_refHeight · ca. ${formatBytes(_scratchBytes)} Zwischenspeicher', fr: '$_refWidth × $_refHeight · env. ${formatBytes(_scratchBytes)} temporaires', es: '$_refWidth × $_refHeight · ~${formatBytes(_scratchBytes)} temporales', pt: '$_refWidth × $_refHeight · ~${formatBytes(_scratchBytes)} temporários', it: '$_refWidth × $_refHeight · ~${formatBytes(_scratchBytes)} temporanei',
                        ),
                        style: sys(12, FontWeight.w400, color: c.muted, tabular: true),
                      ),
                      const SizedBox(height: 18),
                      SectionCard(
                        title: tr(zh: '叠加方式', en: 'Combine', zht: '疊加方式', ja: '合成方法', ko: '합성 방식', de: 'Kombinieren', fr: 'Combinaison', es: 'Combinación', pt: 'Combinação', it: 'Combinazione'),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          LayoutBuilder(
                            builder: (context, box) {
                              final w = (box.maxWidth - 10) / 2;
                              return Wrap(spacing: 10, runSpacing: 10, children: [
                                for (final m in StackMode.values)
                                  SizedBox(
                                    width: w,
                                    child: DsChip(
                                      label: m.needsPro && !store.pro ? '${stackModeLabel(m)} · Pro' : stackModeLabel(m),
                                      selected: store.settings.mode == m,
                                      onTap: () {
                                        if (m.needsPro && !store.pro) {
                                          showProSheet(context, reason: _modeGateReason(m));
                                          return;
                                        }
                                        store.setMode(m);
                                      },
                                    ),
                                  ),
                              ]);
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(stackModeBlurb(store.settings.mode), style: sys(12, FontWeight.w400, height: 18, color: c.muted)),
                        ]),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                        child: Row(children: [
                          Expanded(child: Text(tr(zh: '工作分辨率', en: 'Working resolution', zht: '工作解析度', ja: '処理解像度', ko: '작업 해상도', de: 'Auflösung', fr: 'Résolution', es: 'Resolución', pt: 'Resolução', it: 'Risoluzione'), style: sys(13, FontWeight.w400, color: c.ink))),
                          for (final s in WorkScale.values) ...[
                            const SizedBox(width: 8),
                            DsChip(label: workScaleLabel(s), selected: store.scale == s, onTap: () => store.setScale(s)),
                          ],
                        ]),
                      ),
                      InkWell(
                        onTap: _openCalibration,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 52),
                          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                          child: Row(children: [
                            Expanded(
                              child: Text(
                                calibCount == 0
                                    ? tr(zh: '校准 · 可选', en: 'Calibration · optional', zht: '校正 · 選用', ja: 'キャリブレーション · 任意', ko: '보정 · 선택', de: 'Kalibrierung · optional', fr: 'Calibrage · facultatif', es: 'Calibración · opcional', pt: 'Calibração · opcional', it: 'Calibrazione · facoltativa')
                                    : tr(zh: '校准 · 暗场 ${_darks.length} · 平场 ${_flats.length}', en: 'Calibration · ${_darks.length} dark · ${_flats.length} flat', zht: '校正 · 暗場 ${_darks.length} · 平場 ${_flats.length}', ja: '補正 · ダーク ${_darks.length} · フラット ${_flats.length}', ko: '보정 · 다크 ${_darks.length} · 플랫 ${_flats.length}', de: 'Kalibrierung · ${_darks.length} Dark · ${_flats.length} Flat', fr: 'Calibrage · ${_darks.length} dark · ${_flats.length} flat', es: 'Calibración · ${_darks.length} dark · ${_flats.length} flat', pt: 'Calibração · ${_darks.length} dark · ${_flats.length} flat', it: 'Calibrazione · ${_darks.length} dark · ${_flats.length} flat'),
                                style: sys(13, FontWeight.w400, color: c.ink),
                              ),
                            ),
                            Text(tr(zh: '暗场 / 平场', en: 'Dark / flat frames', zht: '暗場 / 平場', ja: 'ダーク / フラット', ko: '다크 / 플랫', de: 'Darks / Flats', fr: 'Darks / flats', es: 'Darks / flats', pt: 'Darks / flats', it: 'Dark / flat'), style: sys(13, FontWeight.w600, color: c.accent)),
                            Icon(Icons.chevron_right, size: 18, color: c.accent),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                        Expanded(child: Text(tr(zh: '已选照片', en: 'Selected photos', zht: '已選照片', ja: '選んだ写真', ko: '선택한 사진', de: 'Ausgewählte Fotos', fr: 'Photos choisies', es: 'Fotos elegidas', pt: 'Fotos escolhidas', it: 'Foto scelte'), style: display(24, FontWeight.w600, color: c.ink))),
                        Text(tr(zh: '点缩略图设为参考帧', en: 'Tap a thumbnail to set reference', zht: '點縮圖設為參考幀', ja: 'サムネイルで基準を選択', ko: '썸네일을 눌러 기준 지정', de: 'Vorschau tippen = Referenz', fr: 'Touchez une vignette : référence', es: 'Toca una miniatura para referencia', pt: 'Toque a miniatura p/ referência', it: 'Tocca una miniatura: riferimento'), style: sys(11, FontWeight.w400, color: c.muted)),
                      ]),
                      const SizedBox(height: 6),
                      for (final (i, f) in _frames.indexed)
                        _FrameRow(
                          key: ValueKey(f.id),
                          index: i,
                          frame: f,
                          precheck: _precheck(f),
                          included: !_excluded.contains(f.id),
                          isReference: f.id == _referenceId,
                          onToggle: () => _toggle(f),
                          onMakeReference: () {
                            if (_excluded.contains(f.id)) {
                              _toggle(f);
                              if (_excluded.contains(f.id)) return;
                            }
                            setState(() => _referenceId = f.id);
                          },
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: DsButton(
                    label: _starting
                        ? tr(zh: '正在启动…', en: 'Starting…', zht: '正在啟動…', ja: '開始しています…', ko: '시작하는 중…', de: 'Startet …', fr: 'Démarrage…', es: 'Iniciando…', pt: 'Iniciando…', it: 'Avvio…')
                        : tr(zh: '叠加 ${included.length} 张', en: 'Stack ${included.length} photos', zht: '疊加 ${included.length} 張', ja: '${included.length} 枚を重ねる', ko: '${included.length}장 합성', de: '${included.length} Fotos stapeln', fr: 'Empiler ${included.length} photos', es: 'Apilar ${included.length} fotos', pt: 'Empilhar ${included.length} fotos', it: 'Impila ${included.length} foto'),
                    icon: Icons.arrow_forward,
                    onPressed: included.length >= kMinStackFramesUi && !_starting ? _start : null,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Two frames is the smallest thing worth calling a stack.
const int kMinStackFramesUi = 2;

/// Calibration frames accepted per set. Past about a dozen the master stops
/// improving measurably, and every extra one is another full-frame decode
/// plus its scratch copy before the stack has even started.
const int kMaxCalibrationFrames = 12;

enum CalibrationSlot { dark, flat }

/// Optional calibration (design 09): dark and flat sets, picked or cleared
/// here; lights and calibration stay separate lists.
class _CalibrationPage extends StatelessWidget {
  const _CalibrationPage({
    required this.store,
    required this.darks,
    required this.flats,
    required this.width,
    required this.height,
    required this.onPick,
    required this.onClear,
  });

  final AstroStore store;
  final List<SourceFrame> darks;
  final List<SourceFrame> flats;
  final int width;
  final int height;
  final void Function(CalibrationSlot) onPick;
  final void Function(CalibrationSlot) onClear;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget set(String title, String hint, List<SourceFrame> frames, CalibrationSlot slot) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(DsRadius.card), border: Border.all(color: c.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: display(22, FontWeight.w600, color: c.ink))),
              DsLink(
                label: frames.isEmpty ? tr(zh: '选择', en: 'Pick', zht: '選擇', ja: '選ぶ', ko: '선택', de: 'Wählen', fr: 'Choisir', es: 'Elegir', pt: 'Escolher', it: 'Scegli') : tr(zh: '清除', en: 'Clear', zht: '清除', ja: '消去', ko: '지우기', de: 'Löschen', fr: 'Effacer', es: 'Borrar', pt: 'Apagar', it: 'Cancella'),
                onPressed: () => frames.isEmpty ? onPick(slot) : onClear(slot),
              ),
            ]),
            const SizedBox(height: 6),
            Text(hint, style: sys(12, FontWeight.w400, height: 18, color: c.muted)),
            const SizedBox(height: 10),
            Text(
              frames.isEmpty
                  ? tr(zh: '未选择', en: 'None selected', zht: '未選擇', ja: '未選択', ko: '선택 안 함', de: 'Nichts gewählt', fr: 'Aucune', es: 'Ninguno', pt: 'Nenhum', it: 'Nessuno')
                  : tr(zh: '已选 ${frames.length} 张 · ${frames.first.width} × ${frames.first.height}', en: '${frames.length} selected · ${frames.first.width} × ${frames.first.height}', zht: '已選 ${frames.length} 張 · ${frames.first.width} × ${frames.first.height}', ja: '${frames.length} 枚選択 · ${frames.first.width} × ${frames.first.height}', ko: '${frames.length}장 선택 · ${frames.first.width} × ${frames.first.height}', de: '${frames.length} gewählt · ${frames.first.width} × ${frames.first.height}', fr: '${frames.length} choisies · ${frames.first.width} × ${frames.first.height}', es: '${frames.length} elegidos · ${frames.first.width} × ${frames.first.height}', pt: '${frames.length} escolhidos · ${frames.first.width} × ${frames.first.height}', it: '${frames.length} scelti · ${frames.first.width} × ${frames.first.height}'),
              style: sys(12, FontWeight.w400, color: c.ink, tabular: true),
            ),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '校准帧', en: 'Calibration frames', zht: '校正幀', ja: 'キャリブレーション画像', ko: '보정 프레임', de: 'Kalibrierbilder', fr: 'Images de calibrage', es: 'Fotogramas de calibración', pt: 'Quadros de calibração', it: 'Fotogrammi di calibrazione')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                Row(children: [
                  Expanded(child: Text(tr(zh: '可选的校准', en: 'Optional calibration', zht: '選用的校正', ja: '任意の補正', ko: '선택형 보정', de: 'Optionale Kalibrierung', fr: 'Calibrage facultatif', es: 'Calibración opcional', pt: 'Calibração opcional', it: 'Calibrazione facoltativa'), style: display(36, FontWeight.w600, color: c.ink))),
                  if (!store.pro) const DsTag('Pro'),
                ]),
                const SizedBox(height: 8),
                Text(
                  tr(
                    zh: '不选也能叠。校准帧用来去掉热噪、坏点、暗角和灰尘印。',
                    en: 'Stacks work without it. Calibration helps with thermal noise, hot pixels, vignetting and dust.', zht: '不選也能疊。校正幀用來去掉熱雜訊、壞點、暗角和灰塵印。', ja: 'なくても重ねられます。補正は熱ノイズ、ホットピクセル、周辺減光、ゴミに効きます。', ko: '없어도 합성할 수 있습니다. 보정은 열 노이즈, 핫 픽셀, 주변부 감광, 먼지에 도움이 됩니다.', de: 'Stapeln geht auch ohne. Kalibrierung hilft gegen Wärmerauschen, Hotpixel, Vignettierung und Staub.', fr: 'L’empilement fonctionne sans. Le calibrage aide contre le bruit thermique, les pixels chauds, le vignetage et la poussière.', es: 'Se puede apilar sin ella. La calibración ayuda con el ruido térmico, los píxeles calientes, el viñeteo y el polvo.', pt: 'Dá para empilhar sem ela. A calibração ajuda com ruído térmico, pixels quentes, vinheta e poeira.', it: 'Si può impilare anche senza. La calibrazione aiuta contro rumore termico, pixel caldi, vignettatura e polvere.',
                  ),
                  style: sys(13, FontWeight.w400, height: 19, color: c.muted),
                ),
                const SizedBox(height: 20),
                set(
                  tr(zh: '暗场', en: 'Dark frames', zht: '暗場', ja: 'ダーク', ko: '다크 프레임', de: 'Darks', fr: 'Darks', es: 'Darks', pt: 'Darks', it: 'Dark'),
                  tr(zh: '盖上镜头,用和主帧相同的 ISO 与快门拍几张。', en: 'Lens covered. Use the same ISO and shutter as the light frames.', zht: '蓋上鏡頭蓋，用和主幀相同的 ISO 與快門拍幾張。', ja: 'レンズを覆い、本番と同じ ISO とシャッター速度で撮ります。', ko: '렌즈를 가리고 본 촬영과 같은 ISO·셔터로 찍으세요.', de: 'Objektiv abdecken; gleiche ISO und Belichtungszeit wie die Lights.', fr: 'Objectif couvert, même ISO et même vitesse que les images.', es: 'Objetivo tapado, mismo ISO y velocidad que las tomas.', pt: 'Lente tampada, mesmo ISO e velocidade das fotos.', it: 'Obiettivo coperto, stessi ISO e tempo degli scatti.'),
                  darks,
                  CalibrationSlot.dark,
                ),
                set(
                  tr(zh: '平场', en: 'Flat frames', zht: '平場', ja: 'フラット', ko: '플랫 프레임', de: 'Flats', fr: 'Flats', es: 'Flats', pt: 'Flats', it: 'Flat'),
                  tr(zh: '对着均匀的亮面拍,不要重新对焦。', en: 'Evenly lit surface. Do not refocus.', zht: '對著均勻的亮面拍，不要重新對焦。', ja: '均一に明るい面を撮り、ピントは動かさないでください。', ko: '고르게 밝은 면을 찍고 초점은 바꾸지 마세요.', de: 'Gleichmäßig helle Fläche, nicht neu fokussieren.', fr: 'Surface uniformément éclairée, sans refaire la mise au point.', es: 'Superficie iluminada por igual, sin reenfocar.', pt: 'Superfície iluminada por igual, sem refocar.', it: 'Superficie illuminata in modo uniforme, senza rifocheggiare.'),
                  flats,
                  CalibrationSlot.flat,
                ),
                DsNote(
                  text: tr(
                    zh: '尺寸不对的校准帧不能用于这一叠。读不出来或超出 $kMaxCalibrationFrames 张的会先计数并说明原因,再开始。',
                    en: 'Wrong-size frames cannot calibrate this stack. Unreadable or excess files (over $kMaxCalibrationFrames) are counted and explained before starting.', zht: '尺寸不對的校正幀不能用於這一疊。讀不出來或超過 $kMaxCalibrationFrames 張的會先計數並說明原因，再開始。', ja: 'サイズの違う画像はこのセットの補正に使えません。読めないものや $kMaxCalibrationFrames 枚を超えた分は、開始前に数えて理由を示します。', ko: '크기가 다른 프레임은 이번 합성 보정에 쓸 수 없습니다. 읽을 수 없거나 $kMaxCalibrationFrames장을 넘는 파일은 시작 전에 세어 이유를 알려 줍니다.', de: 'Bilder in falscher Größe können diesen Stapel nicht kalibrieren. Unlesbare oder überzählige Dateien (über $kMaxCalibrationFrames) werden vor dem Start gezählt und erklärt.', fr: 'Des images de mauvaise taille ne peuvent pas calibrer cette pile. Les fichiers illisibles ou en trop (au-delà de $kMaxCalibrationFrames) sont comptés et expliqués avant le départ.', es: 'Los fotogramas de otro tamaño no pueden calibrar esta pila. Los ilegibles o sobrantes (más de $kMaxCalibrationFrames) se cuentan y se explican antes de empezar.', pt: 'Quadros de tamanho errado não calibram esta pilha. Arquivos ilegíveis ou em excesso (acima de $kMaxCalibrationFrames) são contados e explicados antes de começar.', it: 'I fotogrammi di dimensione errata non possono calibrare questa pila. I file illeggibili o in eccesso (oltre $kMaxCalibrationFrames) vengono contati e spiegati prima di iniziare.',
                  ),
                ),
                const SizedBox(height: 14),
                Text(tr(zh: '当前这一叠:$width × $height', en: 'Current stack: $width × $height', zht: '目前這一疊：$width × $height', ja: 'このセット:$width × $height', ko: '현재 합성: $width × $height', de: 'Aktueller Stapel: $width × $height', fr: 'Pile actuelle : $width × $height', es: 'Pila actual: $width × $height', pt: 'Pilha atual: $width × $height', it: 'Pila attuale: $width × $height'), style: sys(12, FontWeight.w400, color: c.muted, tabular: true)),
                const SizedBox(height: 4),
                Text(tr(zh: '校准帧与主帧分开保存。', en: 'Calibration selections are separate from your light frames.', zht: '校正幀與主幀分開保存。', ja: '補正用画像は本番の写真とは別に扱います。', ko: '보정 프레임은 본 사진과 따로 관리합니다.', de: 'Kalibrierbilder werden getrennt von deinen Lights geführt.', fr: 'Les images de calibrage restent séparées de vos images.', es: 'La calibración va aparte de tus fotos principales.', pt: 'A calibração fica separada das suas fotos principais.', it: 'La calibrazione resta separata dalle foto principali.'), style: sys(12, FontWeight.w400, color: c.muted)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
            child: DsButton(label: tr(zh: '使用这些校准帧', en: 'Use these calibration frames', zht: '使用這些校正幀', ja: 'この補正画像を使う', ko: '이 보정 프레임 사용', de: 'Diese Kalibrierbilder nutzen', fr: 'Utiliser ces images', es: 'Usar estos fotogramas', pt: 'Usar estes quadros', it: 'Usa questi fotogrammi'), onPressed: () => Navigator.of(context).pop()),
          ),
        ]),
      ),
    );
  }
}

class _FrameRow extends StatelessWidget {
  const _FrameRow({
    super.key,
    required this.index,
    required this.frame,
    required this.precheck,
    required this.included,
    required this.isReference,
    required this.onToggle,
    required this.onMakeReference,
  });

  final int index;
  final SourceFrame frame;
  final FramePrecheck precheck;
  final bool included;
  final bool isReference;
  final VoidCallback onToggle;
  final VoidCallback onMakeReference;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final broken = precheck == FramePrecheck.sizeMismatch;
    final status = AstroColors.of(context);
    final (String tag, Color? tagColor) = broken
        ? (tr(zh: '尺寸不符', en: 'Size differs', zht: '尺寸不符', ja: 'サイズ違い', ko: '크기 다름', de: 'Andere Größe', fr: 'Autre taille', es: 'Otro tamaño', pt: 'Outro tamanho', it: 'Altra misura'), status.bad)
        : isReference
            ? (tr(zh: '参考帧', en: 'Reference', zht: '參考幀', ja: '基準', ko: '기준', de: 'Referenz', fr: 'Référence', es: 'Referencia', pt: 'Referência', it: 'Riferimento'), null)
            : !included
                ? (tr(zh: '已排除', en: 'Excluded', zht: '已排除', ja: '除外', ko: '제외됨', de: 'Ausgeschlossen', fr: 'Exclue', es: 'Excluida', pt: 'Excluída', it: 'Esclusa'), c.muted)
                : precheck == FramePrecheck.exposureOutlier
                    ? (tr(zh: '曝光不同', en: 'Exposure differs', zht: '曝光不同', ja: '露出が違う', ko: '노출 다름', de: 'Andere Belichtung', fr: 'Autre exposition', es: 'Otra exposición', pt: 'Outra exposição', it: 'Altra esposizione'), status.warn)
                    : (tr(zh: '已纳入', en: 'Included', zht: '已納入', ja: '使用', ko: '포함', de: 'Dabei', fr: 'Incluse', es: 'Incluida', pt: 'Incluída', it: 'Inclusa'), null);
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(children: [
        Semantics(
          button: true,
          label: tr(zh: '设为参考帧', en: 'Use as the reference frame', zht: '設為參考幀', ja: '基準フレームにする', ko: '기준 프레임으로 지정', de: 'Als Referenz verwenden', fr: 'Utiliser comme référence', es: 'Usar como referencia', pt: 'Usar como referência', it: 'Usa come riferimento'),
          child: InkWell(
            onTap: broken ? null : onMakeReference,
            child: AnimatedOpacity(
              opacity: included ? 1 : 0.4,
              duration: animMs(context, 180),
              child: FrameThumb(path: frame.path, size: 52),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(frame.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: sys(14, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 3),
            Text(
              broken
                  ? tr(zh: '画幅 ${frame.width}×${frame.height} 与其余不一致,不能叠加', en: '${frame.width}×${frame.height} does not match the rest; cannot be stacked', zht: '尺寸 ${frame.width}×${frame.height} 與其餘不一致，無法疊加', ja: '${frame.width}×${frame.height} はほかと合わず、重ねられません', ko: '${frame.width}×${frame.height}는 나머지와 달라 합성할 수 없음', de: '${frame.width}×${frame.height} passt nicht zu den anderen; nicht stapelbar', fr: '${frame.width}×${frame.height} ne correspond pas aux autres ; non empilable', es: '${frame.width}×${frame.height} no coincide con el resto; no se puede apilar', pt: '${frame.width}×${frame.height} não bate com os outros; não empilhável', it: '${frame.width}×${frame.height} non corrisponde agli altri; non impilabile')
                  : frame.exposureSummary.isEmpty
                      ? '${frame.width}×${frame.height} · ${formatBytes(frame.bytes)}'
                      : frame.exposureSummary,
              style: sys(11, FontWeight.w400, color: broken ? status.bad : c.muted),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        DsTag(tag, color: tagColor),
        Semantics(
          checked: included,
          label: tr(zh: '纳入这一张', en: 'Include this frame', zht: '納入這一張', ja: 'この写真を使う', ko: '이 프레임 포함', de: 'Dieses Bild einbeziehen', fr: 'Inclure cette image', es: 'Incluir este fotograma', pt: 'Incluir este quadro', it: 'Includi questo fotogramma'),
          child: IconButton(
            onPressed: broken ? null : onToggle,
            icon: Icon(included ? Icons.check : Icons.add, size: 20, color: included ? c.ink : c.muted),
          ),
        ),
      ]),
    );
  }
}
