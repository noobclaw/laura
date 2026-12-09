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
      title: tr(zh: '结束今晚的记录?', en: 'End tonight’s recording?', zht: '結束今晚的記錄？', ja: '今夜の記録を終了しますか？', ko: '오늘 밤 기록을 끝낼까요?', de: 'Heutige Aufzeichnung beenden?', fr: 'Terminer l’enregistrement de cette nuit\u00A0?', es: '¿Terminar el registro de esta noche?', pt: 'Encerrar o registro desta noite?', it: 'Terminare la registrazione di stanotte?'),
      builder: (ctx) {
        final c = DsColors.of(ctx);
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            short
                ? tr(zh: '目前只记录了 ${_fmtH(hours)}。停止后报告就定稿了,不能接着录。', en: 'Only ${_fmtH(hours)} recorded so far. Stopping makes the report final; it can’t be resumed.', zht: '目前只記錄了 ${_fmtH(hours)}。停止後報告就會定稿，無法接著錄。', ja: 'まだ ${_fmtH(hours)} しか記録していません。停止するとレポートが確定し、再開はできません。', ko: '지금까지 ${_fmtH(hours)}만 기록했습니다. 중지하면 리포트가 확정되며 이어서 기록할 수 없습니다.', de: 'Bisher erst ${_fmtH(hours)} aufgezeichnet. Beim Beenden wird der Bericht fertiggestellt; fortsetzen geht nicht.', fr: 'Seulement ${_fmtH(hours)} enregistrées pour l’instant. Arrêter finalise le rapport\u00A0; impossible de reprendre ensuite.', es: 'Solo se han registrado ${_fmtH(hours)} hasta ahora. Al detener, el informe queda cerrado y no se puede reanudar.', pt: 'Apenas ${_fmtH(hours)} registrados até agora. Ao parar, o relatório é finalizado e não dá para retomar.', it: 'Finora solo ${_fmtH(hours)} registrati. Fermando, il report diventa definitivo e non si può riprendere.')
                : tr(zh: '已记录 ${_fmtH(hours)}。停止后生成报告。', en: '${_fmtH(hours)} recorded. Stopping makes the report.', zht: '已記錄 ${_fmtH(hours)}。停止後會產生報告。', ja: '${_fmtH(hours)} 記録しました。停止するとレポートを作成します。', ko: '${_fmtH(hours)} 기록했습니다. 중지하면 리포트가 만들어집니다.', de: '${_fmtH(hours)} aufgezeichnet. Beim Beenden entsteht der Bericht.', fr: '${_fmtH(hours)} enregistrées. Arrêter génère le rapport.', es: 'Se han registrado ${_fmtH(hours)}. Al detener se crea el informe.', pt: '${_fmtH(hours)} registrados. Ao parar, o relatório é gerado.', it: '${_fmtH(hours)} registrati. Fermando, viene creato il report.'),
            style: sys(15, FontWeight.w400, height: 21, color: c.muted),
          ),
          const SizedBox(height: 20),
          DsButton(label: tr(zh: '继续记录', en: 'Keep recording', zht: '繼續記錄', ja: '記録を続ける', ko: '계속 기록', de: 'Weiter aufzeichnen', fr: 'Continuer', es: 'Seguir registrando', pt: 'Continuar registrando', it: 'Continua a registrare'), onPressed: () => Navigator.pop(ctx, false)),
          const SizedBox(height: 10),
          DsButton(label: tr(zh: '停止并看报告', en: 'Stop & see report', zht: '停止並查看報告', ja: '停止してレポートを見る', ko: '중지하고 리포트 보기', de: 'Beenden & Bericht ansehen', fr: 'Arrêter et voir le rapport', es: 'Detener y ver informe', pt: 'Parar e ver relatório', it: 'Ferma e vedi il report'), secondary: true, onPressed: () => Navigator.pop(ctx, true)),
        ]);
      },
    );
    if (ok == true && mounted) await _finish(navigate: true);
  }

  static String _fmtH(double h) {
    final m = (h * 60).round();
    if (m < 60) return tr(zh: '$m 分钟', en: '$m min', zht: '$m 分鐘', ja: '$m分', ko: '$m분', de: '$m Min.', fr: '$m min', es: '$m min', pt: '$m min', it: '$m min');
    return tr(
      zh: '${m ~/ 60} 小时 ${m % 60} 分',
      en: '${m ~/ 60} h ${m % 60} min',
      zht: '${m ~/ 60} 小時 ${m % 60} 分',
      ja: '${m ~/ 60}時間${m % 60}分',
      ko: '${m ~/ 60}시간 ${m % 60}분',
      de: '${m ~/ 60} Std. ${m % 60} Min.',
      fr: '${m ~/ 60} h ${m % 60} min',
      es: '${m ~/ 60} h ${m % 60} min',
      pt: '${m ~/ 60} h ${m % 60} min',
      it: '${m ~/ 60} h ${m % 60} min',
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
            zht: '需要麥克風權限才能記錄鼾聲。聲音只在本機分析，不會上傳。',
            ja: 'いびきを記録するにはマイクへのアクセスが必要です。音は端末内で解析され、アップロードされることはありません。',
            ko: '코골이를 기록하려면 마이크 접근 권한이 필요합니다. 소리는 기기에서만 분석되며 업로드되지 않습니다.',
            de: 'Zum Aufzeichnen des Schnarchens wird Mikrofonzugriff benötigt. Der Ton wird auf dem Gerät analysiert und nie hochgeladen.',
            fr: 'L’accès au micro est nécessaire pour enregistrer les ronflements. Le son est analysé sur l’appareil et jamais envoyé.',
            es: 'Se necesita acceso al micrófono para registrar los ronquidos. El sonido se analiza en el dispositivo y nunca se sube.',
            pt: 'É preciso acesso ao microfone para registrar os roncos. O som é analisado no aparelho e nunca é enviado.',
            it: 'Serve l’accesso al microfono per registrare il russare. Il suono viene analizzato sul dispositivo e mai caricato.',
          ),
          primaryLabel: tr(zh: '重新授权', en: 'Grant access', zht: '重新授權', ja: 'アクセスを許可', ko: '권한 허용', de: 'Zugriff erlauben', fr: 'Autoriser', es: 'Permitir acceso', pt: 'Permitir acesso', it: 'Consenti accesso'),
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
            zht: '麥克風權限已被永久拒絕。請到系統設定中開啟。',
            ja: 'マイクへのアクセスが永久に拒否されています。システム設定でオンにしてください。',
            ko: '마이크 접근 권한이 영구적으로 거부되었습니다. 시스템 설정에서 허용하세요.',
            de: 'Der Mikrofonzugriff wurde dauerhaft verweigert. Aktiviere ihn in den Systemeinstellungen.',
            fr: 'L’accès au micro est refusé définitivement. Activez-le dans les réglages du système.',
            es: 'El acceso al micrófono se ha denegado de forma permanente. Actívalo en los ajustes del sistema.',
            pt: 'O acesso ao microfone foi negado permanentemente. Ative-o nos ajustes do sistema.',
            it: 'L’accesso al microfono è stato negato in modo permanente. Attivalo nelle impostazioni di sistema.',
          ),
          primaryLabel: tr(zh: '去系统设置', en: 'Open settings', zht: '前往系統設定', ja: '設定を開く', ko: '설정 열기', de: 'Einstellungen öffnen', fr: 'Ouvrir les réglages', es: 'Abrir ajustes', pt: 'Abrir ajustes', it: 'Apri impostazioni'),
          onPrimary: () => controller.openSettings(),
        );
      case _Phase.error:
        return _PermissionPanel(
          message: tr(
            zh: '无法启动麦克风录音。请结束通话、关闭其他正在使用麦克风的 App 后重试。',
            en: 'Could not start microphone recording. End any call or close other apps using the microphone, then retry.',
            zht: '無法啟動麥克風錄音。請結束通話、關閉其他正在使用麥克風的 App 後重試。',
            ja: 'マイクの録音を開始できませんでした。通話を終了するか、マイクを使っている他のアプリを閉じてから再試行してください。',
            ko: '마이크 녹음을 시작할 수 없습니다. 통화를 끝내거나 마이크를 사용하는 다른 앱을 닫은 뒤 다시 시도하세요.',
            de: 'Die Mikrofonaufnahme konnte nicht starten. Beende Anrufe oder schließe andere Apps, die das Mikrofon nutzen, und versuche es erneut.',
            fr: 'Impossible de démarrer l’enregistrement du micro. Terminez tout appel ou fermez les autres apps qui utilisent le micro, puis réessayez.',
            es: 'No se pudo iniciar la grabación del micrófono. Finaliza cualquier llamada o cierra otras apps que usen el micrófono y vuelve a intentarlo.',
            pt: 'Não foi possível iniciar a gravação do microfone. Encerre chamadas ou feche outros apps que usam o microfone e tente de novo.',
            it: 'Impossibile avviare la registrazione dal microfono. Chiudi eventuali chiamate o altre app che usano il microfono, poi riprova.',
          ),
          primaryLabel: tr(zh: '重试', en: 'Retry', zht: '重試', ja: '再試行', ko: '다시 시도', de: 'Erneut versuchen', fr: 'Réessayer', es: 'Reintentar', pt: 'Tentar de novo', it: 'Riprova'),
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
          DsButton(label: tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', ko: '취소', de: 'Abbrechen', fr: 'Annuler', es: 'Cancelar', pt: 'Cancelar', it: 'Annulla'), secondary: true, onPressed: () => Navigator.of(context).pop()),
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
                    tooltip: tr(zh: '停止', en: 'Stop', zht: '停止', ja: '停止', ko: '중지', de: 'Beenden', fr: 'Arrêter', es: 'Detener', pt: 'Parar', it: 'Ferma'),
                    onPressed: widget.onStop,
                    icon: Icon(Icons.chevron_left, color: c.ink, size: 30),
                  ),
                  Expanded(
                    child: Text(tr(zh: '今晚记录中', en: 'Recording tonight', zht: '今晚記錄中', ja: '今夜の記録中', ko: '오늘 밤 기록 중', de: 'Aufzeichnung läuft', fr: 'Enregistrement en cours', es: 'Registrando esta noche', pt: 'Registrando esta noite', it: 'Registrazione in corso'),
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
              ? tr(zh: '麦克风被打断,正在恢复…', en: 'Microphone interrupted, resuming…', zht: '麥克風被中斷，正在恢復…', ja: 'マイクが中断されました。再開しています…', ko: '마이크가 중단되었습니다. 다시 시작하는 중…', de: 'Mikrofon unterbrochen, wird fortgesetzt …', fr: 'Micro interrompu, reprise en cours…', es: 'Micrófono interrumpido, reanudando…', pt: 'Microfone interrompido, retomando…', it: 'Microfono interrotto, ripresa in corso…')
              : tr(zh: '正在这台手机上收音', en: 'Listening on this phone', zht: '正在這支手機上收音', ja: 'この端末で収音中', ko: '이 휴대폰으로 듣는 중', de: 'Hört auf diesem Telefon zu', fr: 'Écoute sur ce téléphone', es: 'Escuchando en este teléfono', pt: 'Ouvindo neste celular', it: 'In ascolto su questo telefono'),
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
          zht: '${clock(_startedAt)} 開始 · 目前 ${source.eventCount} 次鼾聲',
          ja: '${clock(_startedAt)} 開始 · いびき ${source.eventCount} 回',
          ko: '${clock(_startedAt)} 시작 · 지금까지 코골이 ${source.eventCount}회',
          de: 'Start ${clock(_startedAt)} · bisher ${source.eventCount} ${source.eventCount == 1 ? 'Schnarchereignis' : 'Schnarchereignisse'}',
          fr: 'Début ${clock(_startedAt)} · ${source.eventCount} ${source.eventCount < 2 ? 'ronflement' : 'ronflements'} jusqu’ici',
          es: 'Inicio ${clock(_startedAt)} · ${source.eventCount} ${source.eventCount == 1 ? 'ronquido' : 'ronquidos'} hasta ahora',
          pt: 'Início ${clock(_startedAt)} · ${source.eventCount} ${source.eventCount == 1 ? 'ronco' : 'roncos'} até agora',
          it: 'Inizio ${clock(_startedAt)} · finora ${source.eventCount} ${source.eventCount == 1 ? 'episodio' : 'episodi'} di russamento',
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
        Expanded(child: Text(tr(zh: '实时声音', en: 'Live sound level', zht: '即時聲音', ja: 'リアルタイムの音量', ko: '실시간 소리 크기', de: 'Aktueller Pegel', fr: 'Niveau sonore en direct', es: 'Nivel de sonido en vivo', pt: 'Nível de som ao vivo', it: 'Livello sonoro in tempo reale'), style: sys(14, FontWeight.w400, color: c.muted))),
        Text(db <= -120 ? '—' : dbfs(db, digits: 0), style: sys(14, FontWeight.w400, color: c.ink, tabular: true)),
      ]),
      const SizedBox(height: 12),
      Divider(height: 1, color: c.line),
      const SizedBox(height: 28),
      Text(
        Platform.isIOS
            ? tr(zh: '让手机在附近充着电。\n可以锁屏,记录会在后台继续。', en: 'Keep your phone charging nearby.\nYou can lock your phone; recording continues in the background.', zht: '讓手機在附近充電。\n可以鎖定螢幕，記錄會在背景繼續。', ja: '充電しながら近くに置いてください。\n画面をロックしても、記録はバックグラウンドで続きます。', ko: '휴대폰을 충전하며 가까이에 두세요.\n화면을 잠가도 기록은 백그라운드에서 계속됩니다.', de: 'Lass dein Telefon in der Nähe laden.\nDu kannst es sperren; die Aufzeichnung läuft im Hintergrund weiter.', fr: 'Laissez le téléphone en charge à proximité.\nVous pouvez le verrouiller\u00A0; l’enregistrement continue en arrière-plan.', es: 'Deja el teléfono cargando cerca.\nPuedes bloquearlo; el registro continúa en segundo plano.', pt: 'Deixe o celular carregando por perto.\nVocê pode bloqueá-lo; o registro continua em segundo plano.', it: 'Tieni il telefono in carica vicino a te.\nPuoi bloccarlo; la registrazione continua in background.')
            : tr(zh: '让手机在附近充着电。\n屏幕会保持常亮;按电源键锁屏会结束记录。', en: 'Keep your phone charging nearby.\nThe screen stays on; pressing the power button ends the night.', zht: '讓手機在附近充電。\n螢幕會保持常亮；按電源鍵鎖定螢幕會結束記錄。', ja: '充電しながら近くに置いてください。\n画面は点灯したままです。電源ボタンを押すと記録が終了します。', ko: '휴대폰을 충전하며 가까이에 두세요.\n화면은 켜진 상태로 유지되며, 전원 버튼을 누르면 기록이 끝납니다.', de: 'Lass dein Telefon in der Nähe laden.\nDer Bildschirm bleibt an; die Ein/Aus-Taste beendet die Nacht.', fr: 'Laissez le téléphone en charge à proximité.\nL’écran reste allumé\u00A0; le bouton d’alimentation met fin à la nuit.', es: 'Deja el teléfono cargando cerca.\nLa pantalla sigue encendida; el botón de encendido termina la noche.', pt: 'Deixe o celular carregando por perto.\nA tela fica ligada; o botão liga/desliga encerra a noite.', it: 'Tieni il telefono in carica vicino a te.\nLo schermo resta acceso; il tasto di accensione termina la notte.'),
        textAlign: TextAlign.center,
        style: sys(14, FontWeight.w400, height: 21, color: c.muted),
      ),
      const SizedBox(height: 22),
      Text(
        tr(zh: '声音在本机分析后即丢弃。\n麦克风被打断时,中断时段会被记下。', en: 'Audio is analysed locally and discarded.\nIf the microphone is interrupted, the gap is recorded.', zht: '聲音在本機分析後即捨棄。\n麥克風被中斷時，中斷的時段會被記下。', ja: '音は端末内で解析したあと破棄されます。\nマイクが中断された場合は、その時間も記録されます。', ko: '소리는 기기에서 분석한 뒤 바로 버려집니다.\n마이크가 중단되면 그 시간이 기록됩니다.', de: 'Der Ton wird lokal analysiert und verworfen.\nWird das Mikrofon unterbrochen, wird die Lücke vermerkt.', fr: 'Le son est analysé localement puis supprimé.\nSi le micro est interrompu, la coupure est notée.', es: 'El sonido se analiza en el dispositivo y se descarta.\nSi el micrófono se interrumpe, se anota la pausa.', pt: 'O som é analisado no aparelho e descartado.\nSe o microfone for interrompido, a pausa é anotada.', it: 'Il suono viene analizzato in locale e scartato.\nSe il microfono si interrompe, la pausa viene annotata.'),
        textAlign: TextAlign.center,
        style: sys(12, FontWeight.w400, height: 18, color: c.muted),
      ),
      const SizedBox(height: 28),
      DsButton(label: tr(zh: '停止并看报告', en: 'Stop & see report', zht: '停止並查看報告', ja: '停止してレポートを見る', ko: '중지하고 리포트 보기', de: 'Beenden & Bericht ansehen', fr: 'Arrêter et voir le rapport', es: 'Detener y ver informe', pt: 'Parar e ver relatório', it: 'Ferma e vedi il report'), icon: Icons.stop_outlined, onPressed: widget.onStop),
    ]);
  }
}
