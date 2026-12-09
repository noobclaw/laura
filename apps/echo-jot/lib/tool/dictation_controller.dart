import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/l10n.dart';
import 'dictation.dart';
import 'dictation_engine.dart';
import 'dictation_language.dart';
import 'transcript_text.dart';
import 'whisper_engine.dart';
import 'whisper_recorder.dart';

/// [transcribing] exists only for the Whisper engine: the recording has
/// stopped and whisper.cpp is turning it into text (progress in
/// [DictationController.progress]). The system engine never enters it.
enum DictationState { idle, starting, listening, finishing, transcribing }

/// Drives one dictation session: permission → engine → text.
///
/// Two engines share this state machine (see dictation_engine.dart):
///  - system: on-device recognizer, live partial/final events, no audio;
///  - whisper: `record` writes a 16 kHz WAV, whisper.cpp transcribes it after
///    stop, the WAV is deleted. The engine is fixed per session at [start].
///
/// Every failure path ends in a user-visible [message]; nothing fails silently
/// and there is no online fallback (see dictation.dart for why).
class DictationController extends ChangeNotifier {
  DictationController({
    DictationService? service,
    WhisperEngine? whisper,
    WhisperRecorder? recorder,
  })  : _service = service ?? DictationService(),
        _whisperOverride = whisper,
        _recorderOverride = recorder;

  final DictationService _service;
  final WhisperEngine? _whisperOverride;
  final WhisperRecorder? _recorderOverride;

  // Both are created on first use: the recorder touches the platform
  // channel in its constructor, which must not happen in tests or for a
  // user who never picks the Whisper engine.
  WhisperEngine? _whisper;
  WhisperRecorder? _recorder;
  WhisperEngine get _whisperEngine =>
      _whisper ??= _whisperOverride ?? WhisperEngine();
  WhisperRecorder get _whisperRecorder =>
      _recorder ??= _recorderOverride ?? WhisperRecorder();

  static const int _levelBars = 27;

  DictationState _state = DictationState.idle;
  DictationEngine _activeEngine = DictationEnginePref.current.value;
  String _committed = '';
  String _partial = '';
  String? _message;
  bool _permissionPermanentlyDenied = false;
  DateTime? _startedAt;
  StreamSubscription<DictationEvent>? _sub;
  Completer<void>? _finalWait;
  String _language = DictationLanguage.effectiveTag;

  // Whisper session state.
  String? _wavPath;
  double _progress = 0;
  int _chunk = 0;
  int _chunkCount = 0;
  bool _cancelRequested = false;
  Completer<String>? _transcribeDone;

  // Growable: _pushNorm shifts the oldest value out. A fixed-length list threw
  // on every level event, so the voice line never moved (2026-12-08 G8e).
  final List<double> _levels = List<double>.filled(_levelBars, 0, growable: true);

  DictationState get state => _state;
  bool get listening =>
      _state == DictationState.listening || _state == DictationState.starting;
  bool get transcribing => _state == DictationState.transcribing;

  /// Anything but idle — the mic hero is occupied.
  bool get busy => _state != DictationState.idle;

  /// Engine of the running session, or the one the next session will use.
  DictationEngine get engine =>
      busy ? _activeEngine : DictationEnginePref.current.value;

  /// Whisper transcription progress, 0..1, with the chunk being worked on.
  double get progress => _progress;
  int get chunk => _chunk;
  int get chunkCount => _chunkCount;
  bool get cancelRequested => _cancelRequested;

  /// Text finalised so far in this session.
  String get committedText => _committed;

  /// Committed text plus the recognizer's live guess for the current utterance.
  String get previewText => previewTranscript(_committed, _partial);

  /// Rolling loudness history (0..1) for the level meter.
  List<double> get levels => List.unmodifiable(_levels);

  /// Last user-facing message (permission denied, no language pack, …).
  String? get message => _message;

  bool get permissionPermanentlyDenied => _permissionPermanentlyDenied;

  DictationCapabilities? get capabilities => _service.capabilities;

  String get language => _language;

  /// Picked in the language sheet; takes effect from the next session.
  void setLanguage(String tag) {
    _language = tag;
    notifyListeners();
  }

  Duration get elapsed => _startedAt == null
      ? Duration.zero
      : DateTime.now().difference(_startedAt!);

  Future<DictationCapabilities> probe() async {
    // Subscribing here (not in start()) means the native EventSink is attached
    // long before the first `start` call — the method and event channels are
    // independent, so a late subscription could miss the opening events.
    _ensureSubscribed();
    final caps = await _service.refreshCapabilities(
        languageTag: DictationLanguage.effectiveTag);
    notifyListeners();
    return caps;
  }

  void _ensureSubscribed() {
    _sub ??= _service.events().listen(_onEvent);
  }

  void clearMessage() {
    if (_message == null) return;
    _message = null;
    notifyListeners();
  }

  /// Opens the system app-settings page so a permanently-denied microphone
  /// permission has a way out.
  Future<void> openSystemSettings() async {
    // A permanently denied microphone is fixed on the app's own permission
    // page; the voice-input page would send that user to the wrong place.
    if (_permissionPermanentlyDenied) {
      await openAppSettings();
      return;
    }
    if (await _service.openSpeechSettings()) return;
    await openAppSettings();
  }

  /// True when the last failure is something the user fixes in system
  /// settings (permission, dictation switched off, missing language pack),
  /// so the UI can offer a "Settings" shortcut next to the message.
  bool get lastErrorNeedsSettings => _needsSettings;
  bool _needsSettings = false;

  /// Returns true when the session actually started listening.
  Future<bool> start({String? languageTag}) async {
    if (_state != DictationState.idle) return false;
    _activeEngine = DictationEnginePref.current.value;
    _message = null;
    // Forget the previous session's text before anything can fail: the home
    // screen saves whatever stop() returns when a session ends, and a start
    // that failed (permission, microphone busy) used to hand back the last
    // note again — saving it a second time (2026-12-08 G8e).
    _committed = '';
    _partial = '';
    _state = DictationState.starting;
    notifyListeners();

    if (_activeEngine == DictationEngine.whisper) {
      return _startWhisper(languageTag);
    }

    final wanted = languageTag ?? DictationLanguage.effectiveTag;
    final cached = _service.capabilities;
    final caps = (cached != null && _service.capabilitiesLanguage == wanted)
        ? cached
        : await _service.refreshCapabilities(languageTag: wanted);
    if (!caps.ready) {
      _fail(caps.platformSupported
          ? _msgNoOnDevice
          : tr(
              zh: '这台设备不支持设备端语音识别；可在设置里改用「Whisper 离线」引擎。',
              en: 'This device has no on-device speech recognition — switch to '
                  'the Whisper offline engine in Settings.',
              zht: '這台裝置不支援裝置端語音辨識；可在設定裡改用「Whisper 離線」引擎。',
              ja: 'この端末はオンデバイス音声認識に対応していません。設定で「Whisper オフライン」に切り替えてください。',
              ko: '이 기기는 온디바이스 음성 인식을 지원하지 않습니다. 설정에서 ‘Whisper 오프라인’으로 바꾸세요.',
              de: 'Dieses Gerät hat keine On-Device-Spracherkennung – wechsle in den Einstellungen zu Whisper offline.',
              fr: 'Cet appareil n’a pas de reconnaissance vocale intégrée — passez à Whisper hors ligne dans les réglages.',
              es: 'Este dispositivo no tiene reconocimiento de voz integrado; cambia a Whisper sin conexión en Ajustes.',
              pt: 'Este aparelho não tem reconhecimento de voz no dispositivo — mude para o Whisper offline nos Ajustes.',
              it: 'Questo dispositivo non ha il riconoscimento vocale integrato: passa a Whisper offline nelle impostazioni.',
            ));
      return false;
    }

    if (!await _ensureMicPermission(speech: true)) return false;

    _language = languageTag ?? DictationLanguage.effectiveTag;
    _committed = '';
    _partial = '';
    _levels.fillRange(0, _levels.length, 0);
    _ensureSubscribed();

    final err = await _service.start(languageTag: _language);
    if (err != null) {
      _fail(_withDetail(_messageFor(err), _service.lastStartDetail));
      return false;
    }
    if (_state != DictationState.starting) {
      // stop() (or a lifecycle change) landed while we were still starting up —
      // don't leave the native recognizer listening behind an idle UI.
      await _service.stop();
      _state = DictationState.idle;
      _startedAt = null;
      notifyListeners();
      return false;
    }
    _startedAt = DateTime.now();
    _state = DictationState.listening;
    notifyListeners();
    return true;
  }

  Future<bool> _startWhisper(String? languageTag) async {
    // Whisper needs the microphone only — no speech-recognition grant, that
    // one belongs to the system engine.
    if (!await _ensureMicPermission(speech: false)) return false;

    _language = languageTag ?? DictationLanguage.effectiveTag;
    _committed = '';
    _partial = '';
    _levels.fillRange(0, _levels.length, 0);
    _cancelRequested = false;
    _progress = 0;
    _chunk = 0;
    _chunkCount = 0;

    final String path;
    try {
      final tmp = await getTemporaryDirectory();
      path = '${tmp.path}/echojot_rec_${DateTime.now().microsecondsSinceEpoch}.wav';
      await _whisperRecorder.start(path, onLevel: _pushLevelDbfs);
    } catch (e) {
      debugPrint('whisper recorder start failed: $e');
      _fail(_withDetail(
        tr(
          zh: '麦克风没能启动，请确认没被其它应用占用后重试。',
          en: 'The microphone could not be started — check that no other app '
              'is using it, then try again.',
          zht: '麥克風無法啟動，請確認沒有被其他 App 佔用後再試。',
          ja: 'マイクを起動できませんでした。ほかのアプリが使っていないか確認して、もう一度お試しください。',
          ko: '마이크를 시작하지 못했습니다. 다른 앱이 사용 중인지 확인한 뒤 다시 시도하세요.',
          de: 'Das Mikrofon konnte nicht gestartet werden – prüfe, ob eine andere App es nutzt, und versuche es erneut.',
          fr: 'Le micro n’a pas pu démarrer — vérifiez qu’aucune autre app ne l’utilise, puis réessayez.',
          es: 'No se pudo activar el micrófono; comprueba que ninguna otra app lo esté usando e inténtalo de nuevo.',
          pt: 'Não foi possível iniciar o microfone — verifique se outro app não o está usando e tente de novo.',
          it: 'Impossibile avviare il microfono: verifica che nessun’altra app lo stia usando e riprova.',
        ),
        '$e',
      ));
      return false;
    }
    if (_state != DictationState.starting) {
      await _whisperRecorder.cancel();
      _state = DictationState.idle;
      _startedAt = null;
      notifyListeners();
      return false;
    }
    _wavPath = path;
    _startedAt = DateTime.now();
    _state = DictationState.listening;
    notifyListeners();
    // Copy the model out of the bundle while the user is still talking so
    // the first transcription does not pay for it. Failures surface at stop.
    unawaited(_whisperEngine.ensureModel().then((_) {}, onError: (Object e) {
      debugPrint('whisper model prewarm failed: $e');
    }));
    return true;
  }

  /// Stops listening and returns the finished note text (may be empty if the
  /// user said nothing). For the Whisper engine this includes the
  /// transcription, so it can take a while — watch [state] / [progress].
  Future<String> stop() async {
    if (_activeEngine == DictationEngine.whisper &&
        _state != DictationState.idle) {
      return _stopWhisper();
    }
    // Idle here usually means the native side failed mid-session: keep the
    // last partial too, it is real speech the user never saw committed.
    if (_state == DictationState.idle) {
      return finalizeTranscript(previewTranscript(_committed, _partial));
    }
    _state = DictationState.finishing;
    notifyListeners();

    // The recognizer delivers one last result after stopListening; give it a
    // moment, but never hang the UI on it.
    _finalWait = Completer<void>();
    await _service.stop();
    await _finalWait!.future
        .timeout(const Duration(milliseconds: 1200), onTimeout: () {});
    _finalWait = null;

    final text = finalizeTranscript(previewTranscript(_committed, _partial));
    _partial = '';
    _committed = text;
    _state = DictationState.idle;
    _startedAt = null;
    _levels.fillRange(0, _levels.length, 0);
    notifyListeners();
    return text;
  }

  Future<String> _stopWhisper() async {
    // A second stop while transcribing simply waits for the first.
    if (_state == DictationState.transcribing && _transcribeDone != null) {
      return _transcribeDone!.future;
    }
    _state = DictationState.finishing;
    notifyListeners();

    if (_wavPath == null) {
      // Stopped while start() was still setting the recorder up (the app
      // went to the background mid-start): nothing was recorded, so there
      // is nothing to transcribe and no error to show.
      await _whisperRecorder.cancel();
      _state = DictationState.idle;
      _startedAt = null;
      _levels.fillRange(0, _levels.length, 0);
      notifyListeners();
      return '';
    }
    final path = await _whisperRecorder.stop() ?? _wavPath;
    _levels.fillRange(0, _levels.length, 0);
    return _transcribeAt(path);
  }

  /// Recordings left in the temp folder by a transcription that never
  /// finished — the app was killed in the background mid-way. Oldest first.
  Future<List<File>> unfinishedRecordings() async {
    if (_state != DictationState.idle) return const [];
    try {
      final tmp = await getTemporaryDirectory();
      final found = <File>[
        for (final e in tmp.listSync())
          if (e is File && RegExp(r'echojot_rec_\d+\.wav$').hasMatch(e.path) && e.lengthSync() > 44) e,
      ]..sort((a, b) => a.path.compareTo(b.path));
      return found;
    } catch (e) {
      debugPrint('unfinished recordings scan skipped: $e');
      return const [];
    }
  }

  /// Transcribes a recording found by [unfinishedRecordings]; the file is
  /// deleted afterwards, as after any transcription.
  Future<String> transcribeRecovered(String path) {
    if (_state != DictationState.idle) return Future.value('');
    _cancelRequested = false;
    // The controller is built before the saved dictation language is loaded
    // (main.dart), so take the user's choice now rather than the device's.
    _language = DictationLanguage.effectiveTag;
    return _transcribeAt(path, keepUnlessText: true);
  }

  /// True when the last transcription was stopped by the user.
  bool get wasCancelled => _cancelRequested;

  /// [keepUnlessText]: a recovered recording is the user's only copy, so it
  /// is deleted only once text came back from it.
  Future<String> _transcribeAt(String? path, {bool keepUnlessText = false}) async {
    final done = _transcribeDone = Completer<String>();
    // Leaving the app mid-transcription: ask iOS for time to finish. If it
    // still kills us, the WAV stays behind and is offered again next launch.
    unawaited(_service.beginBackgroundWork());
    _state = DictationState.transcribing;
    _progress = 0;
    _chunk = 0;
    _chunkCount = 0;
    notifyListeners();

    var text = '';
    try {
      if (path == null) {
        throw WhisperEngineException(WhisperFailure.audioUnreadable,
            detail: 'recorder returned no file');
      }
      final result = await _whisperEngine.transcribeWav(
        path,
        languageTag: _language,
        // The plugin cannot auto-detect (see whisperRequestLanguage); the
        // app's UI language is the best guess for an unmapped tag.
        fallbackLanguageTag: DictationLanguage.forAppLanguage(AppLanguage.effectiveCode) ?? 'en',
        onProgress: (p, c, n) {
          _progress = p;
          _chunk = c;
          _chunkCount = n;
          notifyListeners();
        },
        isCancelled: () => _cancelRequested,
      );
      text = result.text;
      if (!result.completed) {
        _message = tr(
          zh: '已提前结束转写，保留了已转好的部分。',
          en: 'Transcription was ended early; the part already transcribed '
              'was kept.',
          zht: '已提前結束轉寫，保留了已轉好的部分。',
          ja: '文字起こしを途中で終了しました。変換済みの部分は残してあります。',
          ko: '변환을 일찍 끝냈습니다. 이미 변환된 부분은 저장했어요.',
          de: 'Die Transkription wurde früher beendet; der fertige Teil wurde behalten.',
          fr: 'La transcription a été arrêtée plus tôt ; la partie déjà transcrite est conservée.',
          es: 'La transcripción terminó antes; se conservó la parte ya transcrita.',
          pt: 'A transcrição foi encerrada antes; a parte já transcrita foi mantida.',
          it: 'Trascrizione terminata in anticipo; la parte già trascritta è stata conservata.',
        );
      }
    } on WhisperEngineException catch (e) {
      text = e.partialText;
      _needsSettings = false;
      _message = _withDetail(_messageForWhisper(e.kind), e.detail);
    } catch (e) {
      debugPrint('whisper transcription failed: $e');
      _needsSettings = false;
      _message = _withDetail(
          tr(zh: 'Whisper 转写失败，请重试。', en: 'Whisper transcription failed — please try again.', zht: 'Whisper 轉寫失敗，請再試一次。', ja: 'Whisper の文字起こしに失敗しました。もう一度お試しください。', ko: 'Whisper 변환에 실패했습니다. 다시 시도해 주세요.', de: 'Whisper-Transkription fehlgeschlagen – bitte erneut versuchen.', fr: 'La transcription Whisper a échoué — veuillez réessayer.', es: 'Falló la transcripción con Whisper; inténtalo de nuevo.', pt: 'A transcrição do Whisper falhou — tente novamente.', it: 'Trascrizione Whisper non riuscita: riprova.'),
          '$e');
    } finally {
      // The recording is a temp file for the engine only — never kept.
      if (path != null && (!keepUnlessText || text.trim().isNotEmpty)) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      _wavPath = null;
      _state = DictationState.idle;
      _startedAt = null;
      _progress = 0;
      _transcribeDone = null;
      unawaited(_service.endBackgroundWork());
      notifyListeners();
    }
    final out = finalizeTranscript(text);
    _committed = out;
    done.complete(out);
    return out;
  }

  /// Asks the Whisper transcription to stop after the chunk in progress;
  /// what is already transcribed is kept. No-op for the system engine.
  void cancelTranscription() {
    if (_state != DictationState.transcribing || _cancelRequested) return;
    _cancelRequested = true;
    notifyListeners();
  }

  /// Called when the app leaves the foreground: the recognizer cannot be
  /// trusted in the background, so finish honestly instead of pretending.
  /// A Whisper transcription already running is left to finish — it needs no
  /// microphone and the note is saved when it completes.
  Future<String?> stopForBackground() async {
    if (_state == DictationState.idle ||
        _state == DictationState.transcribing) {
      return null;
    }
    final text = await stop();
    _message = tr(
      zh: '应用切到后台，听写已结束并保存。',
      en: 'App left the foreground — dictation ended and was saved.',
      zht: 'App 切到背景，聽寫已結束並儲存。',
      ja: 'アプリがバックグラウンドに移ったため、音声入力を終了して保存しました。',
      ko: '앱이 백그라운드로 전환되어 받아쓰기를 끝내고 저장했습니다.',
      de: 'App im Hintergrund – Diktat beendet und gespeichert.',
      fr: 'L’app est passée en arrière-plan — dictée terminée et enregistrée.',
      es: 'La app pasó a segundo plano: dictado terminado y guardado.',
      pt: 'O app foi para segundo plano — o ditado terminou e foi salvo.',
      it: 'L’app è andata in background: dettatura terminata e salvata.',
    );
    notifyListeners();
    return text;
  }

  /// Frees the Whisper model parked in native memory when the app is idle in
  /// the background (it stays loaded between sessions for speed otherwise).
  Future<void> releaseWhisperIfIdle() async {
    if (_state != DictationState.idle) return;
    await _whisper?.release();
  }

  void _onEvent(DictationEvent e) {
    // The native recognizer only emits during a system session; anything
    // arriving while Whisper owns the microphone is stale and must not
    // touch this session's state.
    if (_activeEngine == DictationEngine.whisper && busy) return;
    switch (e.type) {
      case DictationEventType.partial:
        _partial = e.text;
        notifyListeners();
      case DictationEventType.finalText:
        if (e.text.trim().isNotEmpty) {
          _committed = appendSegment(_committed, e.text);
        }
        _partial = '';
        if (_finalWait != null && !_finalWait!.isCompleted) {
          _finalWait!.complete();
        }
        notifyListeners();
      case DictationEventType.level:
        _pushLevel(e.level);
      case DictationEventType.status:
        // Deliberately NOT completing `_finalWait` on 'stopped': the native side
        // emits it as soon as stopListening() is called, while the last (and
        // best) utterance result arrives afterwards via `final`. Waiting for the
        // real result — or the timeout — is what keeps the last sentence.
        break;
      case DictationEventType.error:
        if (_finalWait != null && !_finalWait!.isCompleted) {
          _finalWait!.complete();
        }
        _needsSettings = e.code == DictationError.permission ||
            e.code == DictationError.onDeviceUnavailable ||
            e.code == DictationError.siriDisabled;
        _message = _withDetail(
            _messageFor(e.code ?? DictationError.unknown), e.text);
        // The native side has already torn the session down, so end ours too —
        // leaving the UI in "listening" would be a silent failure. `_startedAt`
        // is kept so the caller can still record how long the session ran and
        // save whatever was already transcribed.
        _state = DictationState.idle;
        notifyListeners();
    }
  }

  void _pushLevel(double db) {
    // The recognizer reports roughly -2 dB (silence) .. 10 dB (loud speech).
    _pushNorm(((db + 2) / 12).clamp(0.0, 1.0));
  }

  void _pushLevelDbfs(double dbfs) {
    // `record` reports peak dBFS: about -50 in a quiet room, -10 for speech
    // close to the phone, 0 = clipping.
    final v = dbfs.isFinite ? dbfs : -60.0;
    _pushNorm(((v + 50) / 45).clamp(0.0, 1.0));
  }

  void _pushNorm(double norm) {
    _levels.removeAt(0);
    _levels.add(norm);
    notifyListeners();
  }

  Future<bool> _ensureMicPermission({required bool speech}) async {
    PermissionStatus status;
    try {
      status = await Permission.microphone.status;
      if (!status.isGranted) status = await Permission.microphone.request();
      // iOS asks separately for speech recognition, on-device included —
      // only the system engine uses that API.
      if (status.isGranted && speech && DictationService.needsSpeechPermission) {
        var speechStatus = await Permission.speech.status;
        if (!speechStatus.isGranted) {
          speechStatus = await Permission.speech.request();
        }
        if (!speechStatus.isGranted && !speechStatus.isLimited) {
          status = speechStatus;
        }
      }
    } catch (e) {
      debugPrint('microphone permission check failed: $e');
      _fail(tr(
        zh: '无法检查麦克风权限，请在系统设置中确认。',
        en: 'Could not check the microphone permission — please check system '
            'settings.',
        zht: '無法檢查麥克風權限，請在系統設定中確認。',
        ja: 'マイクの許可を確認できませんでした。システムの設定を確認してください。',
        ko: '마이크 권한을 확인하지 못했습니다. 시스템 설정을 확인해 주세요.',
        de: 'Die Mikrofonberechtigung ließ sich nicht prüfen – bitte in den Systemeinstellungen nachsehen.',
        fr: 'Impossible de vérifier l’autorisation du micro — consultez les réglages du système.',
        es: 'No se pudo comprobar el permiso del micrófono; revisa los ajustes del sistema.',
        pt: 'Não foi possível verificar a permissão do microfone — confira os ajustes do sistema.',
        it: 'Impossibile verificare il permesso del microfono: controlla le impostazioni di sistema.',
      ));
      return false;
    }
    if (status.isGranted || status.isLimited) {
      _permissionPermanentlyDenied = false;
      return true;
    }
    _permissionPermanentlyDenied = status.isPermanentlyDenied ||
        status.isRestricted ||
        // iOS never re-prompts after one refusal: Settings is the only way.
        DictationService.needsSpeechPermission;
    final both = speech && DictationService.needsSpeechPermission;
    _fail(_permissionPermanentlyDenied
        ? (both
            ? tr(
                zh: '需要「麦克风」和「语音识别」两项权限才能听写，请到系统设置里为 EchoJot 开启。',
                en: 'Dictation needs both Microphone and Speech Recognition — '
                    'enable them for EchoJot in Settings.',
                zht: '聽寫需要「麥克風」和「語音辨識」兩項權限，請到系統設定為 EchoJot 開啟。',
                ja: '音声入力には「マイク」と「音声認識」の両方が必要です。設定で EchoJot に許可してください。',
                ko: '받아쓰기에는 ‘마이크’와 ‘음성 인식’ 권한이 모두 필요합니다. 설정에서 EchoJot에 허용해 주세요.',
                de: 'Für das Diktat werden Mikrofon und Spracherkennung benötigt – erlaube beides für EchoJot in den Einstellungen.',
                fr: 'La dictée a besoin du micro et de la reconnaissance vocale — autorisez-les pour EchoJot dans les Réglages.',
                es: 'El dictado necesita el micrófono y el reconocimiento de voz; actívalos para EchoJot en Ajustes.',
                pt: 'O ditado precisa do microfone e do reconhecimento de fala — ative os dois para o EchoJot nos Ajustes.',
                it: 'La dettatura richiede microfono e riconoscimento vocale: attivali per EchoJot nelle Impostazioni.',
              )
            : tr(
                zh: '需要麦克风权限才能听写，请到系统设置里为 EchoJot 开启。',
                en: 'Dictation needs the microphone — enable it for EchoJot '
                    'in Settings.',
                zht: '聽寫需要麥克風權限，請到系統設定為 EchoJot 開啟。',
                ja: '音声入力にはマイクが必要です。設定で EchoJot に許可してください。',
                ko: '받아쓰기에는 마이크가 필요합니다. 설정에서 EchoJot에 허용해 주세요.',
                de: 'Für das Diktat wird das Mikrofon benötigt – erlaube es für EchoJot in den Einstellungen.',
                fr: 'La dictée a besoin du micro — autorisez-le pour EchoJot dans les Réglages.',
                es: 'El dictado necesita el micrófono; actívalo para EchoJot en Ajustes.',
                pt: 'O ditado precisa do microfone — ative-o para o EchoJot nos Ajustes.',
                it: 'La dettatura richiede il microfono: attivalo per EchoJot nelle Impostazioni.',
              ))
        : tr(
            zh: '需要麦克风权限才能听写。',
            en: 'Dictation needs the microphone permission.',
            zht: '聽寫需要麥克風權限。',
            ja: '音声入力にはマイクの許可が必要です。',
            ko: '받아쓰기에는 마이크 권한이 필요합니다.',
            de: 'Für das Diktat wird die Mikrofonberechtigung benötigt.',
            fr: 'La dictée a besoin de l’autorisation du micro.',
            es: 'El dictado necesita permiso para usar el micrófono.',
            pt: 'O ditado precisa da permissão do microfone.',
            it: 'La dettatura richiede il permesso del microfono.',
          ));
    return false;
  }

  void _fail(String message) {
    _needsSettings = message == _msgNoOnDevice ||
        message.contains('设置') ||
        message.contains('Settings');
    _message = message;
    _state = DictationState.idle;
    _startedAt = null;
    notifyListeners();
  }

  /// The native error text under the friendly message. Small, but it is the
  /// difference between "it says interrupted" and a fixable bug report.
  static String _withDetail(String message, String? detail) {
    final d = detail?.trim();
    if (d == null || d.isEmpty) return message;
    return '$message\n($d)';
  }

  static String get _msgNoOnDevice => noOnDeviceHelp;

  /// Where on-device recognition comes from differs by platform, and so does
  /// what the user can do about it. Android downloads language packs; iOS
  /// ships a fixed set of offline languages and the fix is to dictate in one
  /// of them. Sending an iPhone user to an Android settings path is worse
  /// than saying nothing. Either way the Whisper engine is the way out that
  /// needs no system change at all.
  static String get noOnDeviceHelp => DictationService.needsSpeechPermission
      ? tr(
          zh: 'iPhone 上的系统离线识别还没就绪。请打开「设置 → 通用 → 键盘 → 启用听写」，'
              '并确认当前语言支持离线听写（简体中文、English、日本語、한국어 等；'
              '首次启用会下载一次语言资源）。或者改用「Whisper 离线」引擎——它随应用自带模型，'
              '不依赖这些系统设置。为了保证声音不出手机，本应用不会改用联网识别。',
          en: 'The system\'s offline recognition is not ready on this iPhone. '
              'Turn on Settings → General → Keyboard → Enable Dictation and make '
              'sure the current language supports offline dictation (Chinese, '
              'English, Japanese, Korean, German, French, Spanish…; the first '
              'enable downloads the language once). Or switch to the Whisper '
              'offline engine — it ships its own model and needs none of those '
              'settings. This app will not switch to online recognition, so your '
              'voice stays on the phone.',
          zht: 'iPhone 上的系統離線辨識還沒準備好。請打開「設定 → 一般 → 鍵盤 → 啟用聽寫」，並確認目前語言支援離線聽寫（中文、English、日本語、한국어 等；第一次啟用會下載一次語言資源）。或改用「Whisper 離線」引擎——它內附自己的模型，不需要這些系統設定。為了讓聲音不離開手機，本 App 不會改用連網辨識。',
          ja: 'この iPhone ではシステムのオフライン認識がまだ使えません。「設定 → 一般 → キーボード → 音声入力」をオンにし、現在の言語がオフライン音声入力に対応しているか確認してください（日本語、English、中文、한국어 など。初回は言語データを一度ダウンロードします）。または「Whisper オフライン」に切り替えてください。独自のモデルを内蔵しているので、これらの設定は不要です。声を端末の外に出さないため、オンライン認識には切り替えません。',
          ko: '이 iPhone에서는 시스템 오프라인 인식이 아직 준비되지 않았습니다. ‘설정 → 일반 → 키보드 → 받아쓰기 활성화’를 켜고 현재 언어가 오프라인 받아쓰기를 지원하는지 확인하세요(한국어, English, 日本語, 中文 등. 처음 켤 때 언어 데이터를 한 번 내려받습니다). 또는 ‘Whisper 오프라인’ 엔진으로 바꾸세요. 자체 모델이 들어 있어 이런 설정이 필요 없습니다. 목소리가 휴대폰 밖으로 나가지 않도록 온라인 인식으로는 바꾸지 않습니다.',
          de: 'Die Offline-Erkennung des Systems ist auf diesem iPhone noch nicht bereit. Aktiviere Einstellungen → Allgemein → Tastatur → Diktierfunktion und prüfe, ob die aktuelle Sprache Offline-Diktat unterstützt (Deutsch, English, Français, Español …; beim ersten Aktivieren wird die Sprache einmal geladen). Oder wechsle zu Whisper offline – es bringt sein eigenes Modell mit und braucht keine dieser Einstellungen. Die App wechselt nie zur Online-Erkennung, damit deine Stimme auf dem Telefon bleibt.',
          fr: 'La reconnaissance hors ligne du système n’est pas prête sur cet iPhone. Activez Réglages → Général → Clavier → Activer la dictée et vérifiez que la langue actuelle prend en charge la dictée hors ligne (français, English, Deutsch, Español… ; la première activation télécharge la langue une fois). Ou passez à Whisper hors ligne : il embarque son propre modèle et n’a besoin d’aucun de ces réglages. L’app ne passe jamais à la reconnaissance en ligne, pour que votre voix reste sur le téléphone.',
          es: 'El reconocimiento sin conexión del sistema aún no está listo en este iPhone. Activa Ajustes → General → Teclado → Activar Dictado y comprueba que el idioma actual admite dictado sin conexión (español, English, Français, Deutsch…; al activarlo por primera vez se descarga el idioma una vez). O cambia a Whisper sin conexión: trae su propio modelo y no necesita nada de esto. La app nunca pasa al reconocimiento en línea, así tu voz se queda en el teléfono.',
          pt: 'O reconhecimento offline do sistema ainda não está pronto neste iPhone. Ative Ajustes → Geral → Teclado → Ativar Ditado e confira se o idioma atual tem ditado offline (português, English, Español, Français…; ao ativar pela primeira vez o idioma é baixado uma vez). Ou mude para o Whisper offline — ele traz o próprio modelo e não precisa de nada disso. O app nunca muda para reconhecimento online, para que sua voz fique no celular.',
          it: 'Il riconoscimento offline del sistema non è ancora pronto su questo iPhone. Attiva Impostazioni → Generali → Tastiera → Abilita dettatura e verifica che la lingua attuale supporti la dettatura offline (italiano, English, Français, Deutsch…; la prima attivazione scarica la lingua una volta). Oppure passa a Whisper offline: ha il suo modello e non richiede queste impostazioni. L’app non passa mai al riconoscimento online, così la tua voce resta sul telefono.',
        )
      : tr(
          zh: '系统还没有可用的设备端语音识别语言包。请到「系统设置 → 系统 → 语言与输入法 → '
              '设备端语音识别」下载一个语言包后再回来；或者改用「Whisper 离线」引擎——'
              '它随应用自带模型，不需要系统语言包。为了保证声音不出手机，本应用不会改用联网识别。',
          en: 'The system has no on-device speech language pack yet. Add one in '
              'Settings → System → Languages & input → On-device speech '
              'recognition, then come back — or switch to the Whisper offline '
              'engine, which ships its own model and needs no language pack. '
              'This app will not switch to online recognition, so your voice '
              'stays on the phone.',
          zht: '系統還沒有可用的裝置端語音辨識語言包。請到「系統設定 → 系統 → 語言與輸入法 → 裝置端語音辨識」下載語言包後再回來；或改用「Whisper 離線」引擎——它內附自己的模型，不需要系統語言包。為了讓聲音不離開手機，本 App 不會改用連網辨識。',
          ja: 'システムにオンデバイス音声認識の言語パックがまだありません。「設定 → システム → 言語と入力 → オンデバイス音声認識」で追加してから戻ってください。または、独自のモデルを内蔵し言語パック不要の「Whisper オフライン」に切り替えてください。声を端末の外に出さないため、オンライン認識には切り替えません。',
          ko: '시스템에 온디바이스 음성 인식 언어 팩이 아직 없습니다. ‘설정 → 시스템 → 언어 및 입력 → 온디바이스 음성 인식’에서 추가한 뒤 돌아오거나, 자체 모델이 있어 언어 팩이 필요 없는 ‘Whisper 오프라인’ 엔진으로 바꾸세요. 목소리가 휴대폰 밖으로 나가지 않도록 온라인 인식으로는 바꾸지 않습니다.',
          de: 'Das System hat noch kein Sprachpaket für die On-Device-Erkennung. Füge eines unter Einstellungen → System → Sprachen & Eingabe → On-Device-Spracherkennung hinzu und komm zurück – oder wechsle zu Whisper offline, das sein eigenes Modell mitbringt und kein Sprachpaket braucht. Die App wechselt nie zur Online-Erkennung, damit deine Stimme auf dem Telefon bleibt.',
          fr: 'Le système n’a pas encore de pack de langue pour la reconnaissance sur l’appareil. Ajoutez-en un dans Paramètres → Système → Langues et saisie → Reconnaissance vocale sur l’appareil, puis revenez — ou passez à Whisper hors ligne, qui embarque son propre modèle et n’a besoin d’aucun pack. L’app ne passe jamais à la reconnaissance en ligne, pour que votre voix reste sur le téléphone.',
          es: 'El sistema aún no tiene un paquete de idioma para el reconocimiento en el dispositivo. Añade uno en Ajustes → Sistema → Idiomas e introducción de texto → Reconocimiento de voz en el dispositivo y vuelve, o cambia a Whisper sin conexión, que trae su propio modelo y no necesita paquetes. La app nunca pasa al reconocimiento en línea, así tu voz se queda en el teléfono.',
          pt: 'O sistema ainda não tem um pacote de idioma para reconhecimento no aparelho. Adicione um em Configurações → Sistema → Idiomas e entrada → Reconhecimento de fala no dispositivo e volte — ou mude para o Whisper offline, que traz o próprio modelo e não precisa de pacote. O app nunca muda para reconhecimento online, para que sua voz fique no celular.',
          it: 'Il sistema non ha ancora un pacchetto lingua per il riconoscimento sul dispositivo. Aggiungine uno in Impostazioni → Sistema → Lingue e immissione → Riconoscimento vocale sul dispositivo e torna qui, oppure passa a Whisper offline, che ha il suo modello e non richiede pacchetti. L’app non passa mai al riconoscimento online, così la tua voce resta sul telefono.',
        );

  static String _messageFor(DictationError e) => switch (e) {
        DictationError.permission => tr(
            zh: '需要麦克风权限才能听写。',
            en: 'Dictation needs the microphone permission.',
            zht: '聽寫需要麥克風權限。',
            ja: '音声入力にはマイクの許可が必要です。',
            ko: '받아쓰기에는 마이크 권한이 필요합니다.',
            de: 'Für das Diktat wird die Mikrofonberechtigung benötigt.',
            fr: 'La dictée a besoin de l’autorisation du micro.',
            es: 'El dictado necesita permiso para usar el micrófono.',
            pt: 'O ditado precisa da permissão do microfone.',
            it: 'La dettatura richiede il permesso del microfono.',
          ),
        DictationError.onDeviceUnavailable => _msgNoOnDevice,
        DictationError.siriDisabled => tr(
            zh: 'iPhone 的 Siri 是关着的，iOS 的离线听写引擎依赖它。请打开'
                '「设置 → Apple 智能与 Siri → Siri」后再试，或在设置里改用「Whisper 离线」引擎；'
                '听写内容仍只在本机处理。',
            en: 'Siri is switched off on this iPhone, and iOS runs its offline '
                'dictation engine through it. Turn on Settings → Apple '
                'Intelligence & Siri → Siri and try again, or switch to the '
                'Whisper offline engine in Settings; your speech is still '
                'processed on the phone only.',
            zht: '這支 iPhone 的 Siri 是關閉的，而 iOS 的離線聽寫引擎依賴它。請打開「設定 → Apple Intelligence 與 Siri → Siri」後再試，或在設定裡改用「Whisper 離線」引擎；聽寫內容仍只在本機處理。',
            ja: 'この iPhone では Siri がオフになっていますが、iOS のオフライン音声入力は Siri を通じて動きます。「設定 → Apple Intelligence と Siri → Siri」をオンにして再度お試しいただくか、設定で「Whisper オフライン」に切り替えてください。音声は引き続き端末内だけで処理されます。',
            ko: '이 iPhone에서 Siri가 꺼져 있는데, iOS 오프라인 받아쓰기는 Siri를 통해 작동합니다. ‘설정 → Apple Intelligence 및 Siri → Siri’를 켠 뒤 다시 시도하거나 설정에서 ‘Whisper 오프라인’으로 바꾸세요. 음성은 여전히 휴대폰 안에서만 처리됩니다.',
            de: 'Siri ist auf diesem iPhone ausgeschaltet, und iOS betreibt sein Offline-Diktat darüber. Aktiviere Einstellungen → Apple Intelligence & Siri → Siri und versuche es erneut, oder wechsle in den Einstellungen zu Whisper offline; deine Sprache wird weiterhin nur auf dem Telefon verarbeitet.',
            fr: 'Siri est désactivé sur cet iPhone, et iOS fait passer sa dictée hors ligne par Siri. Activez Réglages → Apple Intelligence et Siri → Siri et réessayez, ou passez à Whisper hors ligne dans les réglages ; votre voix reste traitée uniquement sur le téléphone.',
            es: 'Siri está desactivado en este iPhone, e iOS hace funcionar su dictado sin conexión a través de Siri. Activa Ajustes → Apple Intelligence y Siri → Siri y vuelve a intentarlo, o cambia a Whisper sin conexión en Ajustes; tu voz se sigue procesando solo en el teléfono.',
            pt: 'A Siri está desativada neste iPhone, e o iOS executa o ditado offline por meio dela. Ative Ajustes → Apple Intelligence e Siri → Siri e tente de novo, ou mude para o Whisper offline nos ajustes; sua fala continua sendo processada só no celular.',
            it: 'Siri è disattivato su questo iPhone e iOS esegue la dettatura offline tramite Siri. Attiva Impostazioni → Apple Intelligence e Siri → Siri e riprova, oppure passa a Whisper offline nelle impostazioni; la tua voce resta elaborata solo sul telefono.',
          ),
        DictationError.recognizerFailed => tr(
            zh: '系统语音识别中断了，请重试；反复出现可在设置里改用「Whisper 离线」引擎。',
            en: 'The system recognizer stopped — please try again. If it keeps '
                'happening, switch to the Whisper offline engine in Settings.',
            zht: '系統語音辨識中斷了，請再試一次；如果反覆發生，可在設定裡改用「Whisper 離線」引擎。',
            ja: 'システムの音声認識が止まりました。もう一度お試しください。繰り返す場合は設定で「Whisper オフライン」に切り替えてください。',
            ko: '시스템 음성 인식이 멈췄습니다. 다시 시도해 주세요. 계속되면 설정에서 ‘Whisper 오프라인’으로 바꾸세요.',
            de: 'Die Systemerkennung wurde unterbrochen – bitte erneut versuchen. Passiert es öfter, wechsle in den Einstellungen zu Whisper offline.',
            fr: 'La reconnaissance du système s’est arrêtée — réessayez. Si cela se répète, passez à Whisper hors ligne dans les réglages.',
            es: 'El reconocimiento del sistema se detuvo; inténtalo de nuevo. Si se repite, cambia a Whisper sin conexión en Ajustes.',
            pt: 'O reconhecimento do sistema parou — tente novamente. Se continuar, mude para o Whisper offline nos ajustes.',
            it: 'Il riconoscimento di sistema si è interrotto: riprova. Se succede spesso, passa a Whisper offline nelle impostazioni.',
          ),
        DictationError.noSpeech => tr(
            zh: '一直没听到语音，已结束听写。请确认麦克风没被其它应用占用、'
                '或换个安静一点的环境再试。',
            en: 'No speech was recognised, so dictation ended. Check that no other '
                'app is holding the microphone, then try again.',
            zht: '一直沒有聽到語音，已結束聽寫。請確認麥克風沒有被其他 App 佔用、或換個安靜一點的環境再試。',
            ja: '音声が認識されなかったため、音声入力を終了しました。ほかのアプリがマイクを使っていないか確認して、もう一度お試しください。',
            ko: '음성이 인식되지 않아 받아쓰기를 끝냈습니다. 다른 앱이 마이크를 쓰고 있지 않은지 확인한 뒤 다시 시도하세요.',
            de: 'Es wurde keine Sprache erkannt, daher wurde das Diktat beendet. Prüfe, ob eine andere App das Mikrofon belegt, und versuche es erneut.',
            fr: 'Aucune parole n’a été reconnue, la dictée s’est arrêtée. Vérifiez qu’aucune autre app n’utilise le micro, puis réessayez.',
            es: 'No se reconoció ninguna voz, así que el dictado terminó. Comprueba que ninguna otra app esté usando el micrófono y vuelve a intentarlo.',
            pt: 'Nenhuma fala foi reconhecida, então o ditado terminou. Verifique se outro app não está usando o microfone e tente de novo.',
            it: 'Nessuna voce riconosciuta, quindi la dettatura è terminata. Verifica che nessun’altra app usi il microfono e riprova.',
          ),
        DictationError.unimplemented => tr(
            zh: '这个版本没装上系统听写模块（设备端识别桥接缺失），请重新安装应用，'
                '或在设置里改用「Whisper 离线」引擎。',
            en: 'This build is missing the system dictation module (the on-device '
                'recognizer bridge is not registered) — reinstall, or switch to '
                'the Whisper offline engine in Settings.',
            zht: '這個版本缺少系統聽寫模組（裝置端辨識橋接未註冊），請重新安裝 App，或在設定裡改用「Whisper 離線」引擎。',
            ja: 'このビルドにはシステム音声入力モジュールがありません（オンデバイス認識のブリッジが未登録）。再インストールするか、設定で「Whisper オフライン」に切り替えてください。',
            ko: '이 빌드에는 시스템 받아쓰기 모듈이 없습니다(온디바이스 인식 브리지가 등록되지 않음). 다시 설치하거나 설정에서 ‘Whisper 오프라인’으로 바꾸세요.',
            de: 'Diesem Build fehlt das Systemdiktat-Modul (die On-Device-Brücke ist nicht registriert) – installiere neu oder wechsle in den Einstellungen zu Whisper offline.',
            fr: 'Il manque le module de dictée système dans cette version (le pont de reconnaissance n’est pas enregistré) — réinstallez, ou passez à Whisper hors ligne dans les réglages.',
            es: 'A esta versión le falta el módulo de dictado del sistema (el puente de reconocimiento no está registrado); reinstala o cambia a Whisper sin conexión en Ajustes.',
            pt: 'Falta o módulo de ditado do sistema nesta versão (a ponte de reconhecimento não está registrada) — reinstale ou mude para o Whisper offline nos ajustes.',
            it: 'In questa build manca il modulo di dettatura di sistema (il bridge di riconoscimento non è registrato): reinstalla o passa a Whisper offline nelle impostazioni.',
          ),
        DictationError.unknown => tr(
            zh: '听写失败，请重试。',
            en: 'Dictation failed — please try again.',
            zht: '聽寫失敗，請再試一次。',
            ja: '音声入力に失敗しました。もう一度お試しください。',
            ko: '받아쓰기에 실패했습니다. 다시 시도해 주세요.',
            de: 'Diktat fehlgeschlagen – bitte erneut versuchen.',
            fr: 'La dictée a échoué — veuillez réessayer.',
            es: 'El dictado falló; inténtalo de nuevo.',
            pt: 'O ditado falhou — tente novamente.',
            it: 'Dettatura non riuscita: riprova.',
          ),
      };

  static String _messageForWhisper(WhisperFailure f) => switch (f) {
        WhisperFailure.modelUnavailable => tr(
            zh: 'Whisper 模型没能加载（应用包可能不完整）。请重新安装应用；'
                '在此之前可在设置里改用「系统识别」引擎。',
            en: 'The Whisper model could not be loaded (the app package may be '
                'incomplete). Please reinstall; until then, switch to the '
                'System recognizer engine in Settings.',
            zht: 'Whisper 模型無法載入（App 安裝檔可能不完整）。請重新安裝 App；在此之前可在設定裡改用「系統辨識」引擎。',
            ja: 'Whisper モデルを読み込めませんでした（アプリのパッケージが不完全な可能性があります）。再インストールしてください。それまでは設定で「システム認識」に切り替えられます。',
            ko: 'Whisper 모델을 불러오지 못했습니다(앱 패키지가 불완전할 수 있음). 다시 설치해 주세요. 그 전까지는 설정에서 ‘시스템 인식’으로 바꿀 수 있습니다.',
            de: 'Das Whisper-Modell konnte nicht geladen werden (das App-Paket ist evtl. unvollständig). Bitte neu installieren; bis dahin in den Einstellungen zur Systemerkennung wechseln.',
            fr: 'Le modèle Whisper n’a pas pu être chargé (le paquet de l’app est peut-être incomplet). Réinstallez ; en attendant, passez à la reconnaissance système dans les réglages.',
            es: 'No se pudo cargar el modelo Whisper (puede que el paquete de la app esté incompleto). Reinstala; mientras tanto, cambia al reconocimiento del sistema en Ajustes.',
            pt: 'Não foi possível carregar o modelo Whisper (o pacote do app pode estar incompleto). Reinstale; até lá, mude para o reconhecimento do sistema nos ajustes.',
            it: 'Impossibile caricare il modello Whisper (il pacchetto dell’app potrebbe essere incompleto). Reinstalla; nel frattempo passa al riconoscimento di sistema nelle impostazioni.',
          ),
        WhisperFailure.audioTooShort => tr(
            zh: '录音太短（不到 1 秒），这条没有保存。',
            en: 'The recording was too short (under 1 second) — no note saved.',
            zht: '錄音太短（不到 1 秒），這則沒有儲存。',
            ja: '録音が短すぎます（1 秒未満）。メモは保存されていません。',
            ko: '녹음이 너무 짧습니다(1초 미만). 메모를 저장하지 않았어요.',
            de: 'Die Aufnahme war zu kurz (unter 1 Sekunde) – keine Notiz gespeichert.',
            fr: 'L’enregistrement était trop court (moins d’une seconde) — aucune note enregistrée.',
            es: 'La grabación fue demasiado corta (menos de 1 segundo); no se guardó ninguna nota.',
            pt: 'A gravação foi curta demais (menos de 1 segundo) — nenhuma nota salva.',
            it: 'La registrazione era troppo breve (meno di 1 secondo): nessuna nota salvata.',
          ),
        WhisperFailure.audioUnreadable => tr(
            zh: '录音文件读不出来，这条没有保存。请确认手机有剩余空间后重试。',
            en: 'The recording could not be read — no note saved. Check free '
                'space on the phone and try again.',
            zht: '錄音檔讀不出來，這則沒有儲存。請確認手機還有剩餘空間後再試。',
            ja: '録音を読み込めませんでした。メモは保存されていません。空き容量を確認して、もう一度お試しください。',
            ko: '녹음을 읽지 못해 메모를 저장하지 않았습니다. 저장 공간을 확인한 뒤 다시 시도하세요.',
            de: 'Die Aufnahme ließ sich nicht lesen – keine Notiz gespeichert. Prüfe den freien Speicher und versuche es erneut.',
            fr: 'L’enregistrement n’a pas pu être lu — aucune note enregistrée. Vérifiez l’espace libre et réessayez.',
            es: 'No se pudo leer la grabación; no se guardó ninguna nota. Revisa el espacio libre e inténtalo de nuevo.',
            pt: 'Não foi possível ler a gravação — nenhuma nota salva. Verifique o espaço livre e tente de novo.',
            it: 'Impossibile leggere la registrazione: nessuna nota salvata. Controlla lo spazio libero e riprova.',
          ),
        WhisperFailure.transcriptionFailed => tr(
            zh: 'Whisper 转写失败，请重试。',
            en: 'Whisper transcription failed — please try again.',
            zht: 'Whisper 轉寫失敗，請再試一次。',
            ja: 'Whisper の文字起こしに失敗しました。もう一度お試しください。',
            ko: 'Whisper 변환에 실패했습니다. 다시 시도해 주세요.',
            de: 'Whisper-Transkription fehlgeschlagen – bitte erneut versuchen.',
            fr: 'La transcription Whisper a échoué — veuillez réessayer.',
            es: 'Falló la transcripción con Whisper; inténtalo de nuevo.',
            pt: 'A transcrição do Whisper falhou — tente novamente.',
            it: 'Trascrizione Whisper non riuscita: riprova.',
          ),
      };

  @override
  void dispose() {
    _sub?.cancel();
    _sub = null;
    unawaited(_recorder?.dispose());
    super.dispose();
  }
}
