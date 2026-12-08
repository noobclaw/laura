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
            en: 'Median stacking is a Pro feature: it drops anything that appears in only a few frames — aircraft, satellite trails, hot pixels.'),
        StackMode.kappaSigma => tr(
            zh: 'κ-σ 剪切是 Pro 功能:它按每个像素自己的统计量剔除异常值,既去掉飞机卫星,又比中值多留住降噪效果。',
            en: 'Kappa-sigma is a Pro feature: it rejects outliers by each pixel\'s own statistics, removing aircraft and satellites while keeping more of the noise reduction than median does.'),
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
            en: 'Dark and flat calibration is a Pro feature: darks subtract the sensor\'s thermal noise and hot pixels, flats even out vignetting and dust shadows.',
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
                    label: tr(zh: '去设置', en: 'Settings'),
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
              en: 'Those calibration frames are ${result.frames.first.width}×${result.frames.first.height} while this stack is $_refWidth×$_refHeight, so they cannot be used.',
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
              en: 'Using ${(good.length).clamp(0, kMaxCalibrationFrames)}; skipped ${wrong + dropped} (unreadable, wrong pixel size, or over the $kMaxCalibrationFrames-frame cap).',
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
            en: 'Up to $kProFrameLimit frames per stack — the first $kProFrameLimit are kept.',
          ));
      return;
    }
    showProSheet(context,
        reason: tr(
          zh: '免费版一次最多叠 $kFreeFrameLimit 张,你选了 ${_frames.length} 张 —— 已为你保留前 $kFreeFrameLimit 张,其余先取消了勾选。',
          en: 'The free tier stacks $kFreeFrameLimit frames at a time and you picked ${_frames.length}. The first $kFreeFrameLimit are kept; the rest are unticked for now.',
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
            en: 'This frame is ${f.width}×${f.height} while the rest are $_refWidth×$_refHeight — it cannot be stacked with them.',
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
              en: 'Up to $kProFrameLimit frames per stack.',
            ));
      } else {
        showProSheet(context,
            reason: tr(
              zh: '免费版一次最多叠 $kFreeFrameLimit 张,你选的还有更多。',
              en: 'The free tier stacks up to $kFreeFrameLimit frames at a time, and you picked more.',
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
            en: 'Pick at least two photos to stack.',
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
          appBar: DsTopBar(title: tr(zh: '这一叠照片', en: 'This stack')),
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
                          child: Text(tr(zh: '${included.length} 张', en: '${included.length} frames'),
                              style: display(40, FontWeight.w600, color: c.ink, tabular: true)),
                        ),
                        DsTag(store.pro
                            ? tr(zh: 'Pro · 最多 $kProFrameLimit', en: 'Pro · up to $kProFrameLimit')
                            : tr(zh: '免费上限 $kFreeFrameLimit', en: 'Free limit $kFreeFrameLimit')),
                      ]),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          zh: '$_refWidth × $_refHeight · 预计临时占用 ${formatBytes(_scratchBytes)}',
                          en: '$_refWidth × $_refHeight · estimated scratch ${formatBytes(_scratchBytes)}',
                        ),
                        style: sys(12, FontWeight.w400, color: c.muted, tabular: true),
                      ),
                      const SizedBox(height: 18),
                      SectionCard(
                        title: tr(zh: '叠加方式', en: 'Combine'),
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
                          Expanded(child: Text(tr(zh: '工作分辨率', en: 'Working resolution'), style: sys(13, FontWeight.w400, color: c.ink))),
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
                                    ? tr(zh: '校准 · 可选', en: 'Calibration · optional')
                                    : tr(zh: '校准 · 暗场 ${_darks.length} · 平场 ${_flats.length}', en: 'Calibration · ${_darks.length} dark · ${_flats.length} flat'),
                                style: sys(13, FontWeight.w400, color: c.ink),
                              ),
                            ),
                            Text(tr(zh: '暗场 / 平场', en: 'Dark / flat frames'), style: sys(13, FontWeight.w600, color: c.accent)),
                            Icon(Icons.chevron_right, size: 18, color: c.accent),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                        Expanded(child: Text(tr(zh: '已选照片', en: 'Selected photos'), style: display(24, FontWeight.w600, color: c.ink))),
                        Text(tr(zh: '点缩略图设为参考帧', en: 'Tap a thumbnail to set reference'), style: sys(11, FontWeight.w400, color: c.muted)),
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
                        ? tr(zh: '正在启动…', en: 'Starting…')
                        : tr(zh: '叠加 ${included.length} 张', en: 'Stack ${included.length} photos'),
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
                label: frames.isEmpty ? tr(zh: '选择', en: 'Pick') : tr(zh: '清除', en: 'Clear'),
                onPressed: () => frames.isEmpty ? onPick(slot) : onClear(slot),
              ),
            ]),
            const SizedBox(height: 6),
            Text(hint, style: sys(12, FontWeight.w400, height: 18, color: c.muted)),
            const SizedBox(height: 10),
            Text(
              frames.isEmpty
                  ? tr(zh: '未选择', en: 'None selected')
                  : tr(zh: '已选 ${frames.length} 张 · ${frames.first.width} × ${frames.first.height}', en: '${frames.length} selected · ${frames.first.width} × ${frames.first.height}'),
              style: sys(12, FontWeight.w400, color: c.ink, tabular: true),
            ),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '校准帧', en: 'Calibration frames')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                Row(children: [
                  Expanded(child: Text(tr(zh: '可选的校准', en: 'Optional calibration'), style: display(36, FontWeight.w600, color: c.ink))),
                  if (!store.pro) const DsTag('Pro'),
                ]),
                const SizedBox(height: 8),
                Text(
                  tr(
                    zh: '不选也能叠。校准帧用来去掉热噪、坏点、暗角和灰尘印。',
                    en: 'Stacks work without it. Calibration helps with thermal noise, hot pixels, vignetting and dust.',
                  ),
                  style: sys(13, FontWeight.w400, height: 19, color: c.muted),
                ),
                const SizedBox(height: 20),
                set(
                  tr(zh: '暗场', en: 'Dark frames'),
                  tr(zh: '盖上镜头,用和主帧相同的 ISO 与快门拍几张。', en: 'Lens covered. Use the same ISO and shutter as the light frames.'),
                  darks,
                  CalibrationSlot.dark,
                ),
                set(
                  tr(zh: '平场', en: 'Flat frames'),
                  tr(zh: '对着均匀的亮面拍,不要重新对焦。', en: 'Evenly lit surface. Do not refocus.'),
                  flats,
                  CalibrationSlot.flat,
                ),
                DsNote(
                  text: tr(
                    zh: '尺寸不对的校准帧不能用于这一叠。读不出来或超出 $kMaxCalibrationFrames 张的会先计数并说明原因,再开始。',
                    en: 'Wrong-size frames cannot calibrate this stack. Unreadable or excess files (over $kMaxCalibrationFrames) are counted and explained before starting.',
                  ),
                ),
                const SizedBox(height: 14),
                Text(tr(zh: '当前这一叠:$width × $height', en: 'Current stack: $width × $height'), style: sys(12, FontWeight.w400, color: c.muted, tabular: true)),
                const SizedBox(height: 4),
                Text(tr(zh: '校准帧与主帧分开保存。', en: 'Calibration selections are separate from your light frames.'), style: sys(12, FontWeight.w400, color: c.muted)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
            child: DsButton(label: tr(zh: '使用这些校准帧', en: 'Use these calibration frames'), onPressed: () => Navigator.of(context).pop()),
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
        ? (tr(zh: '尺寸不符', en: 'Size differs'), status.bad)
        : isReference
            ? (tr(zh: '参考帧', en: 'Reference'), null)
            : !included
                ? (tr(zh: '已排除', en: 'Excluded'), c.muted)
                : precheck == FramePrecheck.exposureOutlier
                    ? (tr(zh: '曝光不同', en: 'Exposure differs'), status.warn)
                    : (tr(zh: '已纳入', en: 'Included'), null);
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(children: [
        Semantics(
          button: true,
          label: tr(zh: '设为参考帧', en: 'Use as the reference frame'),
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
                  ? tr(zh: '画幅 ${frame.width}×${frame.height} 与其余不一致,不能叠加', en: '${frame.width}×${frame.height} does not match the rest; cannot be stacked')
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
          label: tr(zh: '纳入这一张', en: 'Include this frame'),
          child: IconButton(
            onPressed: broken ? null : onToggle,
            icon: Icon(included ? Icons.check : Icons.add, size: 20, color: included ? c.ink : c.muted),
          ),
        ),
      ]),
    );
  }
}
