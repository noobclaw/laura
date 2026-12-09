import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n.dart';
import '../core/review_prompt.dart';
import 'app_theme.dart';
import 'models.dart';
import 'recording_controller.dart';
import 'store.dart';
import 'ui/ds_tokens.dart';
import 'ui/ds_widgets.dart';
import 'ui/format.dart';
import 'ui/report_screen.dart';
import 'ui/ridge.dart';

enum _Phase { requesting, denied, permanentlyDenied, recording, error }

/// Full-screen recording session. Handles the microphone permission flow
/// (explicit request, visible denial, settings out — no silent failure), keeps
/// the screen on via the controller, and on stop saves the night and shows the
/// report.
class RecordingScreen extends StatefulWidget {
  const RecordingScreen({super.key, required this.store});

  final AutoSnoreStore store;

  /// End-to-end test seam: builds the engine instead of the real
  /// microphone-backed one. Never set by the app.
  @visibleForTesting
  static RecordingController Function(double sensitivity)? debugControllerFactory;

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen>
    with WidgetsBindingObserver {
  late final RecordingController controller;
  _Phase _phase = _Phase.requesting;
  bool _saved = false;
  SleepSession? _pending;
  BuildContext? _themed;

  /// Checkpoints the night to disk once a minute (see store.inProgress).
  Timer? _checkpoint;

  @override
  void initState() {
    super.initState();
    final make = RecordingScreen.debugControllerFactory;
    controller = make != null
        ? make(widget.store.sensitivity)
        : RecordingController(sensitivity: widget.store.sensitivity);
    WidgetsBinding.instance.addObserver(this);
    _begin();
  }

  Future<void> _begin() async {
    final perm = await controller.ensurePermission();
    if (!mounted) return;
    if (perm == MicPermission.granted) {
      final ok = await controller.start();
      if (!mounted) return;
      setState(() => _phase = ok ? _Phase.recording : _Phase.error);
      if (ok) {
        _checkpoint = Timer.periodic(const Duration(minutes: 1), (_) {
          if (controller.running && !_saved) {
            widget.store.saveInProgress(controller.snapshotSession());
          }
        });
      }
    } else {
      setState(() => _phase = perm == MicPermission.permanentlyDenied
          ? _Phase.permanentlyDenied
          : _Phase.denied);
    }
  }

  /// A single tap or a stray back-swipe on the nightstand used to end the
  /// night with no way back. Stopping is now a deliberate act: confirm, or
  /// keep recording.
  Future<void> _confirmStop() async {
    final hours = controller.elapsedMs / 3600000;
    final short = hours < 4;
    final ok = await dsSheet<bool>(
      // Inside the forced-dark Theme: the sheet stays dim at night.
      _themed ?? context,
      title: tr(zh: '结束今晚的记录?', en: 'End tonight’s recording?'),
      builder: (ctx) {
        final c = DsColors.of(ctx);
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            short
                ? tr(zh: '目前只记录了 ${_fmtH(hours)}。停止后报告就定稿了,不能接着录。', en: 'Only ${_fmtH(hours)} recorded so far. Stopping makes the report final; it can’t be resumed.')
                : tr(zh: '已记录 ${_fmtH(hours)}。停止后生成报告。', en: '${_fmtH(hours)} recorded. Stopping makes the report.'),
            style: sys(15, FontWeight.w400, height: 21, color: c.muted),
          ),
          const SizedBox(height: 20),
          DsButton(label: tr(zh: '继续记录', en: 'Keep recording'), onPressed: () => Navigator.pop(ctx, false)),
          const SizedBox(height: 10),
          DsButton(label: tr(zh: '停止并看报告', en: 'Stop & see report'), secondary: true, onPressed: () => Navigator.pop(ctx, true)),
        ]);
      },
    );
    if (ok == true && mounted) await _finish(navigate: true);
  }

  static String _fmtH(double h) {
    final m = (h * 60).round();
    if (m < 60) return tr(zh: '$m 分钟', en: '$m min');
    return tr(
      zh: '${m ~/ 60} 小时 ${m % 60} 分',
      en: '${m ~/ 60} h ${m % 60} min',
    );
  }

  Future<void> _finish({required bool navigate, bool endedEarly = false}) async {
    if (_saved) return;
    _saved = true;
    _checkpoint?.cancel();
    final s = await controller.stop(endedEarly: endedEarly);
    if (s != null && s.durationMs > 500) {
      widget.store.addSession(s);
      // G8b-7: a saved night with its morning report is the core action —
      // a real night (an hour or more), not a quick test at the desk.
      if (s.listenedMs >= const Duration(hours: 1).inMilliseconds) {
        unawaited(ReviewPrompt.noteCoreAction());
      }
      _pending = s;
    } else {
      widget.store.clearInProgress();
    }
    if (navigate) _goReport();
  }

  void _goReport() {
    if (!mounted) return;
    final s = _pending;
    if (s == null) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => ReportScreen(session: s, store: widget.store),
    ));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        _phase == _Phase.recording &&
        !_saved &&
        // iOS keeps the mic alive in the background (UIBackgroundModes
        // audio), so locking the phone is exactly what a user should do.
        // Android has no foreground service in v1: the OS cuts background
        // microphone access, so leaving the app ends the night gracefully,
        // flagged as an early stop so the report doesn't overstate coverage.
        !Platform.isIOS) {
      _finish(navigate: false, endedEarly: true);
    } else if (state == AppLifecycleState.resumed &&
        _saved &&
        _pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goReport());
    }
  }

  @override
  void dispose() {
    _checkpoint?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase != _Phase.recording,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _phase == _Phase.recording) _confirmStop();
      },
      child: Theme(
        // The dim recording screen is always the warm-grey dark palette.
        data: buildAppTheme(Brightness.dark),
        child: Builder(builder: (context) {
          _themed = context;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Scaffold(
        backgroundColor: DsColors.of(context).bg,
        body: SafeArea(
          // Phases (permission -> recording -> error) cross-fade instead of
          // snapping; each branch is keyed so the switcher sees a change.
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: KeyedSubtree(key: ValueKey(_phase), child: _body()),
          ),
        ),
      ));
        }),
      ),
    );
  }

  Widget _body() {
    switch (_phase) {
      case _Phase.requesting:
        return const SizedBox.expand();
      case _Phase.denied:
        return _PermissionPanel(
          message: tr(
            zh: '需要麦克风权限才能记录鼾声。录音只在本机分析,不会上传。',
            en: 'Microphone access is needed to record snoring. Audio is '
                'analysed on-device and never uploaded.',
          ),
          primaryLabel: tr(zh: '重新授权', en: 'Grant access'),
          onPrimary: () {
            setState(() => _phase = _Phase.requesting);
            _begin();
          },
        );
      case _Phase.permanentlyDenied:
        return _PermissionPanel(
          message: tr(
            zh: '麦克风权限已被永久拒绝。请到系统设置中开启。',
            en: 'Microphone access is permanently denied. Enable it in system '
                'settings.',
          ),
          primaryLabel: tr(zh: '去系统设置', en: 'Open settings'),
          onPrimary: () => controller.openSettings(),
        );
      case _Phase.error:
        return _PermissionPanel(
          message: tr(
            zh: '无法启动麦克风录音。请结束通话、关闭其他正在使用麦克风的 App 后重试。',
            en: 'Could not start microphone recording. End any call or close other apps using the microphone, then retry.',
          ),
          primaryLabel: tr(zh: '重试', en: 'Retry'),
          onPrimary: () {
            setState(() => _phase = _Phase.requesting);
            _begin();
          },
        );
      case _Phase.recording:
        return RecordingView(
          source: _ControllerSource(controller),
          onStop: _confirmStop,
        );
    }
  }
}

class _PermissionPanel extends StatelessWidget {
  const _PermissionPanel({
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
  });

  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Icon(Icons.mic_off_outlined, size: 40, color: c.muted),
          const SizedBox(height: 20),
          Text(message, textAlign: TextAlign.center, style: sys(16, FontWeight.w400, height: 23, color: c.ink)),
          const Spacer(),
          DsButton(label: primaryLabel, onPressed: onPrimary),
          const SizedBox(height: 10),
          DsButton(label: tr(zh: '取消', en: 'Cancel'), secondary: true, onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}

/// What the live view reads from the engine. Narrow on purpose: the screen
/// only needs a few numbers plus change notifications, and a fake can drive
/// it under test without touching the microphone plugins.
abstract class LiveRecordingSource implements Listenable {
  double get level;
  bool get stalled;
  int get elapsedMs;
  int get eventCount;
  double get currentDb;
}

/// Adapts the real controller to [LiveRecordingSource] without changing the
/// engine's class declaration.
class _ControllerSource implements LiveRecordingSource {
  _ControllerSource(this.c);
  final RecordingController c;

  @override
  double get level => c.level;
  @override
  bool get stalled => c.stalled;
  @override
  int get elapsedMs => c.elapsedMs;
  @override
  int get eventCount => c.eventCount;
  @override
  double get currentDb => c.currentDb;
  @override
  void addListener(VoidCallback listener) => c.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => c.removeListener(listener);
}

class RecordingView extends StatefulWidget {
  const RecordingView({super.key, required this.source, required this.onStop});

  final LiveRecordingSource source;
  final VoidCallback onStop;

  /// Touch-free time before the screen goes night-quiet.
  static const Duration dimAfter = Duration(seconds: 60);

  @override
  State<RecordingView> createState() => _RecordingViewState();
}

/// The dim live screen: elapsed time, events so far, the live level as
/// mirrored bars fed by the controller's real level (10 Hz) and one Stop.
/// No breathing or glowing loop. After [RecordingView.dimAfter] without a
/// touch it goes night-quiet (content faded, sampling at 2 Hz); the first
/// touch only wakes it and never reaches Stop.
class _RecordingViewState extends State<RecordingView> with WidgetsBindingObserver {
  static const int _bars = 64;
  static const Duration _sampleEvery = Duration(milliseconds: 100);
  static const Duration _sampleEveryQuiet = Duration(milliseconds: 500);

  final List<double> _history = List<double>.filled(_bars, 0, growable: true);
  late final int _startedAt = DateTime.now().millisecondsSinceEpoch - widget.source.elapsedMs;
  Timer? _sampler;
  Timer? _dimTimer;
  double _smooth = 0;
  bool _dimmed = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startSampler();
    _armDimTimer();
  }

  void _startSampler() {
    _sampler?.cancel();
    if (!_foreground) return; // nobody is looking: no redraws under a locked screen
    _sampler = Timer.periodic(_dimmed ? _sampleEveryQuiet : _sampleEvery, (_) => _sample());
  }

  void _armDimTimer() {
    _dimTimer?.cancel();
    _dimTimer = Timer(RecordingView.dimAfter, _enterQuiet);
  }

  void _enterQuiet() {
    if (!mounted || _dimmed) return;
    setState(() => _dimmed = true);
    _startSampler();
  }

  void _wake() {
    _armDimTimer();
    if (!_dimmed) return;
    setState(() => _dimmed = false);
    _startSampler();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _startSampler();
  }

  void _sample() {
    // Attack fast, release slow: a snore spikes then the bar decays.
    final double target = widget.source.level;
    _smooth = target > _smooth ? target : _smooth * 0.82 + target * 0.18;
    _history.removeAt(0);
    _history.add(_smooth);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sampler?.cancel();
    _dimTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final source = widget.source;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _wake(),
      child: AnimatedOpacity(
        opacity: _dimmed ? 0.06 : 1.0,
        duration: Duration(milliseconds: reduceMotion(context) ? 0 : 600),
        curve: Curves.easeOut,
        child: IgnorePointer(
          ignoring: _dimmed,
          child: ListenableBuilder(
            listenable: source,
            builder: (context, _) => Column(children: [
              SizedBox(
                height: 56,
                child: Row(children: [
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: tr(zh: '停止', en: 'Stop'),
                    onPressed: widget.onStop,
                    icon: Icon(Icons.chevron_left, color: c.ink, size: 30),
                  ),
                  Expanded(
                    child: Text(tr(zh: '今晚记录中', en: 'Recording tonight'),
                        textAlign: TextAlign.center, style: sys(17, FontWeight.w600, color: c.ink)),
                  ),
                  const SizedBox(width: 54),
                ]),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, cons) => SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: cons.maxHeight),
                      child: IntrinsicHeight(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                          child: _column(context, c, source),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _column(BuildContext context, DsColors c, LiveRecordingSource source) {
    final db = source.currentDb;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 40),
      Semantics(
        liveRegion: true,
        child: Text(
          source.stalled
              ? tr(zh: '麦克风被打断,正在恢复…', en: 'Microphone interrupted, resuming…')
              : tr(zh: '正在这台手机上收音', en: 'Listening on this phone'),
          textAlign: TextAlign.center,
          style: sys(14, source.stalled ? FontWeight.w600 : FontWeight.w400, color: source.stalled ? c.danger : c.muted),
        ),
      ),
      const SizedBox(height: 18),
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Text(elapsed(source.elapsedMs),
            textAlign: TextAlign.center, style: display(46, FontWeight.w700, color: c.ink, tabular: true)),
      ),
      const SizedBox(height: 14),
      Text(
        tr(
          zh: '${clock(_startedAt)} 开始 · 目前 ${source.eventCount} 次鼾声',
          en: 'Started ${clock(_startedAt)} · ${source.eventCount} snore ${source.eventCount == 1 ? 'event' : 'events'} so far',
        ),
        textAlign: TextAlign.center,
        style: sys(14, FontWeight.w400, color: c.muted, tabular: true),
      ),
      const Spacer(),
      const SizedBox(height: 40),
      ExcludeSemantics(child: LiveBars(samples: _history, color: c.accent, height: 40)),
      const Spacer(),
      const SizedBox(height: 40),
      Row(children: [
        Expanded(child: Text(tr(zh: '实时声音', en: 'Live sound level'), style: sys(14, FontWeight.w400, color: c.muted))),
        Text(db <= -120 ? '—' : dbfs(db, digits: 0), style: sys(14, FontWeight.w400, color: c.ink, tabular: true)),
      ]),
      const SizedBox(height: 12),
      Divider(height: 1, color: c.line),
      const SizedBox(height: 28),
      Text(
        Platform.isIOS
            ? tr(zh: '让手机在附近充着电。\n可以锁屏,记录会在后台继续。', en: 'Keep your phone charging nearby.\nYou can lock your phone; recording continues in the background.')
            : tr(zh: '让手机在附近充着电。\n屏幕会保持常亮;按电源键锁屏会结束记录。', en: 'Keep your phone charging nearby.\nThe screen stays on; pressing the power button ends the night.'),
        textAlign: TextAlign.center,
        style: sys(14, FontWeight.w400, height: 21, color: c.muted),
      ),
      const SizedBox(height: 22),
      Text(
        tr(zh: '声音在本机分析后即丢弃。\n麦克风被打断时,中断时段会被记下。', en: 'Audio is analysed locally and discarded.\nIf the microphone is interrupted, the gap is recorded.'),
        textAlign: TextAlign.center,
        style: sys(12, FontWeight.w400, height: 18, color: c.muted),
      ),
      const SizedBox(height: 28),
      DsButton(label: tr(zh: '停止并看报告', en: 'Stop & see report'), icon: Icons.stop_outlined, onPressed: widget.onStop),
    ]);
  }
}
