import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../engine/pipeline.dart';
import '../engine/stack.dart';
import '../models.dart';
import '../store.dart';
import 'result_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';

/// Runs the stack and shows it happening.
///
/// Two things are on screen at once on purpose: the ring, which answers "how
/// long", and the growing list of per-frame verdicts, which answers "is this
/// going to be any good". The second one is the product.
class RunScreen extends StatefulWidget {
  const RunScreen({
    super.key,
    required this.store,
    required this.frames,
    required this.referenceIndex,
    required this.settings,
    this.darkFrames = const [],
    this.flatFrames = const [],
  });

  final AstroStore store;
  final List<SourceFrame> frames;
  final int referenceIndex;
  final StackSettings settings;

  /// Optional calibration sets, already checked against the light frames'
  /// pixel size on the frames screen.
  final List<SourceFrame> darkFrames;
  final List<SourceFrame> flatFrames;

  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen> {
  final StackRunner _runner = StackRunner();
  bool _handedOff = false;

  /// The verdict list is an [AnimatedList]: rows slide in as the isolate
  /// hands them back, rather than the whole list re-rendering. [_shown] is
  /// how many rows the list has been told about.
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _runner.addListener(_syncList);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _syncList() {
    final n = _runner.reports.length;
    final list = _listKey.currentState;
    if (list == null) {
      _shown = n;
      return;
    }
    while (_shown < n) {
      list.insertItem(_shown, duration: animMs(context, 320));
      _shown++;
    }
  }

  @override
  void dispose() {
    _runner.removeListener(_syncList);
    _runner.cancel();
    // The result screen takes ownership of the scratch files; if we never
    // got there, they are ours to delete.
    if (!_handedOff) _runner.disposeRun();
    _runner.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final outcome = await _runner.run(
      frames: widget.frames,
      referenceIndex: widget.referenceIndex,
      settings: widget.settings,
      darkFrames: widget.darkFrames,
      flatFrames: widget.flatFrames,
    );
    if (!mounted || outcome == null) return;
    widget.store.addStacked();
    // G8b-7: a finished stack is this app's core action (PLAN.md 评价弹窗).
    unawaited(ReviewPrompt.noteCoreAction());
    // From here the result screen owns the scratch directory and deletes it.
    _handedOff = true;
    await Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => ResultScreen(store: widget.store, outcome: outcome),
    ));
  }

  String get _phaseLabel {
    if (_runner.isStopping) {
      // The frame already in flight has to finish; say so instead of letting
      // the button look unresponsive for the seconds that takes.
      return tr(
        zh: '正在停止 —— 当前这一张处理完就停',
        en: 'Stopping — it finishes the frame it is on first',
      );
    }
    switch (_runner.phase) {
      case RunPhase.preparing:
        return tr(zh: '正在读取参考帧', en: 'Reading the reference frame');
      case RunPhase.calibrating:
        return tr(
          zh: '正在合成校准帧 ${_runner.current}/${_runner.total}',
          en: 'Building the calibration masters ${_runner.current}/${_runner.total}',
        );
      case RunPhase.aligning:
        return widget.settings.mode.isTrails
            ? tr(
                zh: '正在读取 ${_runner.current}/${_runner.total} 张',
                en: 'Reading ${_runner.current} of ${_runner.total}',
              )
            : tr(
                zh: '正在对齐 ${_runner.current}/${_runner.total} 张',
                en: 'Aligning ${_runner.current} of ${_runner.total}',
              );
      case RunPhase.stacking:
        return tr(
          zh: '正在合成 ${_runner.current}/${_runner.total} 条',
          en: 'Combining band ${_runner.current} of ${_runner.total}',
        );
      case RunPhase.finishing:
        return tr(zh: '正在收尾', en: 'Finishing up');
      case RunPhase.cancelled:
        return tr(zh: '已停止', en: 'Stopped');
      case RunPhase.failed:
        return tr(zh: '叠加没有完成', en: 'The stack did not finish');
      case RunPhase.done:
      case RunPhase.idle:
        return tr(zh: '完成', en: 'Done');
    }
  }

  int get _stage => switch (_runner.phase) {
        RunPhase.idle || RunPhase.preparing || RunPhase.calibrating => 1,
        RunPhase.aligning => widget.settings.mode.isTrails ? 1 : 2,
        _ => 3,
      };

  String get _stageTag => switch (_runner.phase) {
        RunPhase.idle || RunPhase.preparing => tr(zh: '准备中', en: 'Preparing'),
        RunPhase.calibrating => tr(zh: '校准中', en: 'Calibrating'),
        RunPhase.aligning => widget.settings.mode.isTrails ? tr(zh: '读取中', en: 'Reading') : tr(zh: '对齐中', en: 'Aligning'),
        RunPhase.stacking || RunPhase.finishing => tr(zh: '合成中', en: 'Combining'),
        RunPhase.cancelled => tr(zh: '已停止', en: 'Stopped'),
        RunPhase.failed => tr(zh: '未完成', en: 'Not finished'),
        RunPhase.done => tr(zh: '完成', en: 'Done'),
      };

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: _runner,
      builder: (context, _) {
        final running = _runner.isRunning;
        final n = widget.frames.length;
        final reports = _runner.reports;
        final dropped = reports.where((r) => !r.ok).toList();
        final aligning = _runner.phase == RunPhase.aligning;
        final current = aligning ? _runner.current.clamp(1, n) : reports.length.clamp(0, n);
        final shownFrame = widget.frames[(current - 1).clamp(0, n - 1)];
        final ref = widget.frames[widget.referenceIndex.clamp(0, n - 1)];
        final f = _runner.overallFraction.clamp(0.0, 1.0);
        return PopScope(
          canPop: !running,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && running) _runner.cancel();
          },
          child: Scaffold(
            backgroundColor: c.bg,
            appBar: DsTopBar(
              title: tr(zh: '正在本机叠加', en: 'Stacking on this device'),
              onBack: running ? _runner.cancel : null,
            ),
            body: SafeArea(
              top: false,
              child: Column(children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    children: [
                      Row(children: [
                        DsTag(_stageTag),
                        const Spacer(),
                        Text(tr(zh: '第 $_stage / 3 步', en: 'Stage $_stage of 3'), style: sys(12, FontWeight.w400, color: c.muted)),
                      ]),
                      const SizedBox(height: 14),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          aligning ? tr(zh: '第 $current / $n 张', en: 'Frame $current of $n') : _phaseLabel,
                          style: display(36, FontWeight.w600, color: c.ink, tabular: true),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        aligning && !widget.settings.mode.isTrails
                            ? tr(zh: '用参考帧 ${ref.name} 匹配星点', en: 'Matching stars against reference ${ref.name}')
                            : _phaseLabel,
                        style: sys(13, FontWeight.w400, color: c.muted),
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(DsRadius.card),
                        child: AspectRatio(
                          aspectRatio: 4 / 3,
                          child: ColoredBox(
                            color: const Color(0xFF1B2023),
                            child: Image.file(
                              File(shownFrame.path),
                              fit: BoxFit.cover,
                              cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round(),
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) => const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: f),
                        duration: animMs(context, 280),
                        builder: (context, v, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(value: v, minHeight: 4, color: c.accent, backgroundColor: c.line),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                          child: Text(
                            tr(zh: '已处理 ${reports.length} · 丢弃 ${dropped.length}', en: '${reports.length} processed · ${dropped.length} rejected'),
                            style: sys(12, FontWeight.w400, color: c.muted, tabular: true),
                          ),
                        ),
                        Text('${(f * 100).round()}%', style: sys(12, FontWeight.w400, color: c.muted, tabular: true)),
                      ]),
                      const SizedBox(height: 20),
                      ResidualBars(reports: reports, total: n),
                      if (_runner.phase == RunPhase.failed && _runner.failure != null) ...[
                        const SizedBox(height: 16),
                        DsNote(icon: Icons.error_outline, text: runFailureText(_runner.failure!, _runner.failureDetail)),
                      ],
                      // A failed run has no report to open, so every dropped
                      // frame and its reason is listed here instead.
                      if (dropped.isNotEmpty && _runner.phase == RunPhase.failed) ...[
                        const SizedBox(height: 16),
                        DsNote(
                          text: [
                            for (final d in dropped) '${d.name}: ${alignFailureText(d.failure!)}',
                          ].join('\n'),
                        ),
                      ] else if (dropped.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        DsNote(
                          text: tr(
                            zh: '${dropped.first.name}:${alignFailureText(dropped.first.failure!)}。其余帧继续处理;报告会解释每一张的结果。',
                            en: '${dropped.first.name}: ${alignFailureText(dropped.first.failure!)}. The other frames continue; the report explains each result.',
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        tr(
                          zh: '接下来:合成已对齐的像素,然后导出。\n处理期间请保持本页在前台。原图不会被改动。',
                          en: 'Next: combine aligned pixels, then export.\nKeep the app open. Original photos are unchanged.',
                        ),
                        style: sys(11, FontWeight.w400, height: 17, color: c.muted),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: running
                      ? DsButton(
                          label: _runner.isStopping ? tr(zh: '正在停止…', en: 'Stopping…') : tr(zh: '停止叠加', en: 'Stop stacking'),
                          icon: Icons.stop_outlined,
                          secondary: true,
                          onPressed: _runner.isStopping ? null : _runner.cancel,
                        )
                      : DsButton(label: tr(zh: '返回', en: 'Back'), onPressed: () => Navigator.of(context).pop()),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}
