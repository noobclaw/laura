// G8e acceptance: every user-facing feature of EchoJot, driven through the
// UI on the iOS simulator and checked against what actually happened
// (notes.json re-read by a fresh store, transcripts, temp recordings on
// disk, the exported text, the share PNG, on-screen wording).
//
// Run with store-shots.yml -f serve=yes: ci_serve.sh renders real speech
// with macOS `say` (16 kHz mono WAV) and serves it on 127.0.0.1:8765.
//
// SYNTHETIC parts (the simulator has no microphone and no offline speech
// recognizer):
//  - Whisper engine: the recorder is replaced (EchoJotTool.debugRecorder) by
//    one that writes the prepared speech WAV to the path the app asks for;
//    everything after it — the bundled Whisper model, chunking, temp-file
//    deletion, the note store — is the real code path.
//  - System engine: the native bridge channel 'echojot/dictation' is mocked
//    (capabilities / start / stop) and recognizer events (partial, final,
//    level) are injected on 'echojot/dictation/events' exactly as the native
//    side sends them.
//  - Permissions: permission_handler's channel is mocked (granted, or
//    permanently denied for the denial check).
//  - Share sheet: share_plus's channel is mocked so the shared text / file
//    can be opened and checked instead of showing the system sheet.
//  - Purchase delivery: StoreKit has no product on the simulator; the test
//    calls the same onUnlocked callback main.dart hands PurchaseService.
//  - Rating sheet: ReviewPrompt.requestOverride counts the request.
//  - Background: the home screen's lifecycle handler is called with `paused`.
//
// Feature list (PLAN.md, store/listing.md, store-aso/spec.json, the UI):
//  F1  Recovery of an unfinished Whisper recording at launch: Transcribe now
//  F2  Recovery: Delete recording
//  F3  System engine: live text while speaking, sentences punctuated and
//      capitalised, Stop & save note -> note saved
//  F4  Silence: nothing heard -> no empty note, says so
//  F5  App goes to the background mid-dictation -> ended and saved, says so
//  F6  Microphone permission permanently denied -> says so, Settings opens
//      the app's settings page
//  F7  System recognizer not ready -> home notice, Language not ready page,
//      Check again, Use Whisper offline instead (one tap, persisted)
//  F8  Whisper engine: record -> Recording state -> Stop -> Transcribing ->
//      note with the spoken words; the recording is deleted afterwards
//  F9  Whisper: recording under 1 s -> no note, says so, file deleted
//  F10 Whisper: End early & save on a two-part recording keeps part 1
//  F11 Dictation preferences: engine and dictation language, persisted
//  F12 Full-text search; no-match message
//  F13 Note page: edit with autosave (Saving -> Autosaved, on disk)
//  F14 Copy text (clipboard)
//  F15 Share note as a 1080 × 1350 card (text off by default) / plain text
//  F16 Delete from the note page (confirm, Undo on home)
//  F17 Swipe to delete on home + Undo
//  F18 Export: free = 3 newest after saying so; Pro = all notes
//  F19 Free plan keeps 30 notes; the 31st Start opens the paywall
//  F20 Paywall: benefits, price, Unlock Pro answers, Restore, Terms
//  F21 Pro unlocked -> paywall closes, dictation allowed past 30, persisted
//  F22 Settings: Pro card, Language (immediate, persisted), Privacy, How
//      offline dictation works, Export, Engine, Dictation language, Rate
//      (presence only), Restore purchases, About (version)
//  F23 Rating prompt asked after the 3rd saved dictation
//  F24 Dark mode screens
//  F25 Everything survives a reload (fresh NoteStore on notes.json)
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:echo_jot/core/json_file_store.dart';
import 'package:echo_jot/core/l10n.dart';
import 'package:echo_jot/core/purchase.dart';
import 'package:echo_jot/core/review_prompt.dart';
import 'package:echo_jot/main.dart' as app;
import 'package:echo_jot/tool/dictation_engine.dart';
import 'package:echo_jot/tool/dictation_language.dart';
import 'package:echo_jot/tool/echo_jot_tool.dart';
import 'package:echo_jot/tool/note.dart';
import 'package:echo_jot/tool/ui/home_screen.dart';
import 'package:echo_jot/tool/ui/language_help_screen.dart';
import 'package:echo_jot/tool/ui/note_screen.dart';
import 'package:echo_jot/tool/ui/paywall_screen.dart';
import 'package:echo_jot/tool/whisper_recorder.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');
const server = 'http://127.0.0.1:8765/echojot/';

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<Uint8List> fetch(String url) async {
  final c = HttpClient();
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close();
    if (r.statusCode != 200) throw HttpException('HTTP ${r.statusCode} for $url');
    final b = BytesBuilder();
    await for (final chunk in r) {
      b.add(chunk);
    }
    return b.takeBytes();
  } finally {
    c.close();
  }
}

/// Canonical 16 kHz mono PCM16 WAV of [ms] milliseconds of silence.
Uint8List silenceWav(int ms) {
  final n = 16 * ms * 2;
  final b = ByteData(44 + n);
  void s(int o, String x) {
    for (var i = 0; i < 4; i++) {
      b.setUint8(o + i, x.codeUnitAt(i));
    }
  }

  s(0, 'RIFF');
  b.setUint32(4, 36 + n, Endian.little);
  s(8, 'WAVE');
  s(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, 16000, Endian.little);
  b.setUint32(28, 32000, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  s(36, 'data');
  b.setUint32(40, n, Endian.little);
  return b.buffer.asUint8List();
}

/// Stands in for the microphone: writes [next] where the app asked the
/// recorder to write, and feeds the level meter a few values.
class FakeRecorder extends WhisperRecorder {
  Uint8List next = Uint8List(0);
  String? _path;
  Timer? _levels;
  int starts = 0;

  @override
  bool get active => _path != null;

  @override
  Future<void> start(String path, {required void Function(double dbfs) onLevel}) async {
    starts++;
    _path = path;
    await File(path).writeAsBytes(next, flush: true);
    var i = 0;
    _levels = Timer.periodic(WhisperRecorder.levelInterval, (_) => onLevel(-40 + 30 * ((i++ % 7) / 6)));
  }

  @override
  Future<bool> isRecording() async => _path != null;

  @override
  Future<String?> stop() async {
    _levels?.cancel();
    final p = _path;
    _path = null;
    return p;
  }

  @override
  Future<void> cancel() async {
    _levels?.cancel();
    final p = _path;
    _path = null;
    if (p != null && File(p).existsSync()) await File(p).delete();
  }

  @override
  Future<void> dispose() async {
    _levels?.cancel();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('EchoJot features end to end', timeout: const Timeout(Duration(minutes: 50)), (t) async {
    final failures = <String>[];
    void check(bool ok, String what) {
      debugPrint('${ok ? 'PASS' : 'FAIL'} $what');
      if (!ok) failures.add(what);
    }

    var shot = 0;
    Future<void> snap(String name) async {
      shot++;
      await binding.takeScreenshot('e2e-${shot.toString().padLeft(2, '0')}-$name');
    }

    final zh = lang == 'zh';
    // Chinese speech for both Chinese UIs; English speech for the others,
    // with the dictation language pinned to English to match it.
    final zhSpeech = zh || lang == 'zht';
    // ---- Speech fixtures (ci_serve.sh) ----
    Uint8List speech = Uint8List(0), longSpeech = Uint8List(0);
    try {
      speech = await fetch('${server}speech-${zhSpeech ? 'zh' : 'en'}.wav');
      longSpeech = await fetch('${server}speech-long.wav');
    } catch (e) {
      debugPrint('INFO speech fixtures unavailable: $e');
    }
    check(speech.length > 16000 && longSpeech.length > 32000 * 66, 'speech fixtures served (${speech.length} / ${longSpeech.length} bytes)');
    final speechMs = ((speech.length - 44) / 32).round();
    // Whisper may answer Mandarin in traditional characters; either is right.
    final keywords = zhSpeech ? ['房东|房東', '厨房|廚房', '窗'] : ['landlord', 'kitchen', 'window'];
    bool heard(String text) =>
        keywords.where((k) => k.split('|').any((v) => text.toLowerCase().contains(v))).length >= 2;

    final tmp = await getTemporaryDirectory();
    List<File> recordings() => tmp
        .listSync()
        .whereType<File>()
        .where((f) => RegExp(r'echojot_rec_\d+\.wav$').hasMatch(f.path))
        .toList();
    for (final f in recordings()) {
      f.deleteSync();
    }
    // F1 setup: a recording a killed transcription left behind.
    final leftover = File('${tmp.path}/echojot_rec_1000.wav');
    await leftover.writeAsBytes(speech, flush: true);

    await AppLanguage.set(lang);
    if (!zhSpeech && lang != 'en') await DictationLanguage.set('en-US');
    var reviewAsks = 0;
    ReviewPrompt.requestOverride = () async => reviewAsks++;
    final rec = FakeRecorder();
    EchoJotTool.debugRecorder = rec;

    // ---- Channel mocks ----
    final messenger = t.binding.defaultBinaryMessenger;
    var permStatus = 1; // PermissionStatus.granted
    var openedAppSettings = 0;
    messenger.setMockMethodCallHandler(const MethodChannel('flutter.baseflow.com/permissions/methods'), (call) async {
      switch (call.method) {
        case 'checkPermissionStatus':
          return permStatus;
        case 'requestPermissions':
          return {for (final p in (call.arguments as List)) p: permStatus};
        case 'openAppSettings':
          openedAppSettings++;
          return true;
        case 'checkServiceStatus':
          return 1;
        default:
          return false;
      }
    });
    final shared = <Map<dynamic, dynamic>>[];
    messenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'), (call) async {
      debugPrint('INFO share call ${call.method}');
      if (call.arguments is Map) shared.add(call.arguments as Map);
      return 'dev.fluttercommunity.plus/share/unavailable';
    });

    final origOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final msg = details.exceptionAsString();
      debugPrint('FLUTTER ERROR: $msg\n${details.stack}');
      failures.add('Flutter error: ${msg.split('\n').first}');
      debugPrint('E2E SUMMARY: ABORTED after ${failures.length} FAIL ($lang)');
      origOnError?.call(details);
    };

    app.main();
    await settle(t, 3000);
    NoteStore? s0;
    for (var i = 0; i < 60 && s0 == null; i++) {
      s0 = app.tool.storeOrNull;
      await settle(t, 200);
    }
    final store = s0!;
    final ctl = app.tool.dictation;
    debugPrint('INFO real simulator recognizer: ready=${ctl.capabilities?.ready} detail=${ctl.capabilities?.detail}');

    NavigatorState nav() => t.state<NavigatorState>(find.byType(Navigator).first);
    bool shows(String s) => find.text(s).evaluate().isNotEmpty;
    bool showsPart(String s) => find.textContaining(s, findRichText: true).evaluate().isNotEmpty;
    void clearSnack() => t.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first).removeCurrentSnackBar();
    bool snackShows(String part) =>
        find.descendant(of: find.byType(SnackBar), matching: find.textContaining(part)).evaluate().isNotEmpty;
    Future<bool> waitFor(bool Function() cond, {int ms = 8000}) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        if (cond()) return true;
        await t.pump(const Duration(milliseconds: 100));
      }
      return cond();
    }

    final vScroll = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    bool exists(Finder f) {
      try {
        return f.evaluate().isNotEmpty;
      } catch (_) {
        return false; // a `.first` over nothing
      }
    }

    Future<void> reveal(Finder f) async {
      if (!exists(f)) {
        await t.scrollUntilVisible(f, 150, scrollable: vScroll.first, maxScrolls: 40);
      }
      await t.ensureVisible(f.first);
      await settle(t, 400);
    }

    Future<void> openSettings() async {
      final f = find.byTooltip(tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'));
      if (!exists(f)) await t.scrollUntilVisible(f, -300, scrollable: vScroll.first, maxScrolls: 30);
      await t.tap(f);
    }

    Future<void> tapText(String s, {bool scroll = false}) async {
      final f = find.text(s);
      if (scroll) await reveal(f);
      await t.tap(f.last);
      await settle(t, 900);
    }

    Future<void> popToHome() async {
      while (nav().canPop()) {
        nav().pop();
        await settle(t, 600);
      }
    }

    Future<List<Note>> reload() async {
      await settle(t, 600);
      final s = await NoteStore.open();
      return s.notes;
    }

    // ---- Native dictation bridge (mocked after the real probe above) ----
    var onDevice = true;
    var bridgeStarts = 0;
    void mockBridge() {
      messenger.setMockMethodCallHandler(const MethodChannel('echojot/dictation'), (call) async {
        switch (call.method) {
          case 'capabilities':
            return {'onDevice': onDevice, 'installedLanguages': <String>[], 'supportedLanguages': <String>[]};
          case 'start':
            bridgeStarts++;
            return null;
          case 'openSpeechSettings':
            return true;
          default:
            return null;
        }
      });
      messenger.setMockMethodCallHandler(const MethodChannel('echojot/dictation/events'), (call) async => null);
    }

    Future<void> emit(Map<String, Object?> event) async {
      await messenger.handlePlatformMessage(
          'echojot/dictation/events', const StandardMethodCodec().encodeSuccessEnvelope(event), (_) {});
      await t.pump(const Duration(milliseconds: 120));
    }

    final startLabel = tr(zh: '开始听写', en: 'Start dictation', zht: '開始聽寫', ja: '音声入力を開始', ko: '받아쓰기 시작', de: 'Diktat starten', fr: 'Commencer la dictée', es: 'Empezar a dictar', pt: 'Começar a ditar', it: 'Inizia a dettare');
    final stopLabel = tr(zh: '停止并保存', en: 'Stop & save note', zht: '停止並儲存', ja: '停止して保存', ko: '멈추고 저장', de: 'Stoppen & sichern', fr: 'Arrêter et enregistrer', es: 'Detener y guardar', pt: 'Parar e salvar', it: 'Ferma e salva');
    Future<void> tapStop() async {
      clearSnack();
      final stop = find.text(stopLabel).hitTestable();
      expect(await waitFor(() => exists(stop), ms: 3000), isTrue,
          reason: 'Stop & save note should be tappable after the notice clears');
      await t.tap(stop);
    }

    final savedToast = tr(zh: '已保存', en: 'Note saved', zht: '已儲存', ja: 'メモを保存しました', ko: '메모를 저장했어요', de: 'Notiz gespeichert', fr: 'Note enregistrée', es: 'Nota guardada', pt: 'Nota salva', it: 'Nota salvata');

    Future<void> tapStart() async {
      clearSnack();
      await settle(t, 500);
      await tapText(startLabel);
    }

    Future<bool> waitIdle({int seconds = 240}) => waitFor(() => !ctl.busy, ms: seconds * 1000);

    // ================= F1 recovery: Transcribe now =================
    debugPrint('STEP F1');
    check(await waitFor(() => shows(tr(zh: '有录音还没转成文字', en: 'A recording was not transcribed', zht: '有錄音還沒轉成文字', ja: '文字起こしされていない録音があります', ko: '아직 변환되지 않은 녹음이 있어요', de: 'Eine Aufnahme wurde nicht transkribiert', fr: 'Un enregistrement n’a pas été transcrit', es: 'Hay una grabación sin transcribir', pt: 'Uma gravação não foi transcrita', it: 'Una registrazione non è stata trascritta'))),
        'F1 launch offers the unfinished recording back');
    check(showsPart(tr(zh: '1 段录音还在这台手机上', en: '1 recording is still on this phone', zht: '1 段錄音還在這支手機上', ja: '録音が 1 件この端末に残っています', ko: '녹음 1개가 아직 이 휴대폰에 있어요', de: 'Eine Aufnahme ist noch auf diesem Telefon', fr: 'Un enregistrement est encore sur ce téléphone', es: 'Queda 1 grabación en este teléfono', pt: 'Ainda há 1 gravação neste celular', it: 'C’è ancora 1 registrazione su questo telefono')), 'F1 sheet says one recording is left');
    await snap('recovery-offer');
    await tapText(tr(zh: '现在转写', en: 'Transcribe now', zht: '現在轉寫', ja: '今すぐ文字起こし', ko: '지금 변환', de: 'Jetzt transkribieren', fr: 'Transcrire maintenant', es: 'Transcribir ahora', pt: 'Transcrever agora', it: 'Trascrivi ora'));
    check(await waitFor(() => store.notes.isNotEmpty, ms: 240000), 'F1 the recovered recording became a note');
    await waitIdle();
    await settle(t, 800);
    final n1 = store.notes.isEmpty ? null : store.notes.first;
    debugPrint('INFO F1 transcript: ${n1?.text}');
    check(n1 != null && heard(n1.text), 'F1 transcript holds the spoken words (${n1?.text})');
    check(n1 != null && (n1.durationMs - speechMs).abs() < 300, 'F1 note duration ${n1?.durationMs} ms ≈ recording $speechMs ms');
    check(!leftover.existsSync() && recordings().isEmpty, 'F1 recording deleted after transcription');
    check(n1 != null && n1.language == (zh ? 'zh-CN' : lang == 'zht' ? 'zh-TW' : 'en-US'), 'F1 note language ${n1?.language}');
    await snap('recovered-note-home');

    mockBridge();
    await ctl.probe();
    await settle(t, 600);
    check(ctl.capabilities?.ready == true, 'mocked on-device recognizer reports ready');
    await DictationEnginePref.set(DictationEngine.system);
    await settle(t, 600);

    // ================= F3 system engine: live text =================
    debugPrint('STEP F3');
    final before3 = store.notes.length;
    await tapStart();
    check(ctl.listening && bridgeStarts == 1, 'F3 Start dictation starts the on-device recognizer');
    check(shows(tr(zh: '正在听', en: 'Listening', zht: '正在聽', ja: '聞き取り中', ko: '듣는 중', de: 'Hört zu', fr: 'À l’écoute', es: 'Escuchando', pt: 'Ouvindo', it: 'In ascolto')), 'F3 status says Listening');
    for (final db in [1.0, 6.0, 9.0, 3.0, 7.0]) {
      await emit({'type': 'level', 'db': db});
    }
    final seg1 = zh ? '明天上午给房东打电话' : 'remind me to call the landlord';
    final seg2 = zh ? '厨房窗户坏了' : 'the kitchen window is broken';
    await emit({'type': 'partial', 'text': zh ? '明天上午' : 'remind me to'});
    await settle(t, 300);
    check(ctl.previewText == (zh ? '明天上午' : 'Remind me to') && showsPart(zh ? '明天上午' : 'Remind me to'),
        'F3 partial text appears while speaking');
    check(ctl.levels.any((v) => v > 0), 'F3 the voice line moves with the level events');
    await emit({'type': 'final', 'text': seg1});
    await emit({'type': 'partial', 'text': zh ? '厨房' : 'the kitchen'});
    await settle(t, 300);
    await snap('system-live-text');
    await emit({'type': 'final', 'text': seg2});
    await settle(t, 300);
    await tapStop();
    check(await waitFor(() => store.notes.length == before3 + 1, ms: 6000), 'F3 Stop & save note saves one note');
    final want3 = zh ? '明天上午给房东打电话。厨房窗户坏了。' : 'Remind me to call the landlord. The kitchen window is broken.';
    final n3 = store.notes.first;
    check(n3.text == want3, 'F3 note text punctuated: "${n3.text}"');
    check(await waitFor(() => snackShows(savedToast)), 'F3 toast says Note saved');
    check((await reload()).any((n) => n.text == want3), 'F3 note on disk');
    await snap('system-note-saved');

    // ================= F4 silence =================
    debugPrint('STEP F4');
    final before4 = store.notes.length;
    await tapStart();
    await settle(t, 500);
    await tapStop();
    await settle(t, 2000);
    check(store.notes.length == before4, 'F4 silence makes no note');
    check(await waitFor(() => snackShows(tr(zh: '没听到内容', en: 'Nothing was heard', zht: '沒有聽到內容', ja: '何も聞き取れなかった', ko: '아무것도 들리지 않아', de: 'Es wurde nichts gehört', fr: 'Rien n’a été entendu', es: 'No se oyó nada', pt: 'Nada foi ouvido', it: 'Non si è sentito nulla'))), 'F4 says nothing was heard');
    await snap('silence');

    // ================= F5 background mid-dictation =================
    debugPrint('STEP F5');
    final before5 = store.notes.length;
    await tapStart();
    final seg5 = zh ? '记得买牛奶' : 'remember to buy milk';
    await emit({'type': 'final', 'text': seg5});
    // The home screen's lifecycle handler is called directly: a real
    // 'paused' message would stop frame scheduling and hang the test binding.
    final homeObserver = t.state(find.byType(EchoJotHome)) as WidgetsBindingObserver;
    debugPrint('INFO F5 sending paused');
    homeObserver.didChangeAppLifecycleState(AppLifecycleState.paused);
    await settle(t, 2500);
    homeObserver.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await settle(t, 1000);
    check(store.notes.length == before5 + 1 && store.notes.first.text == (zh ? '记得买牛奶。' : 'Remember to buy milk.'),
        'F5 leaving the app ended and saved the dictation');
    check(await waitFor(() => snackShows(tr(zh: '应用切到后台', en: 'App left the foreground', zht: 'App 切到背景', ja: 'アプリがバックグラウンドに移ったため', ko: '앱이 백그라운드로 전환되어', de: 'App im Hintergrund', fr: 'L’app est passée en arrière-plan', es: 'La app pasó a segundo plano', pt: 'O app foi para segundo plano', it: 'L’app è andata in background'))), 'F5 says it was ended and saved');
    await snap('background-saved');
    await settle(t, 1500);
    check(reviewAsks == 0, 'F23 no rating prompt after 2 dictations (asked $reviewAsks)');

    // ================= F6 permission permanently denied =================
    debugPrint('STEP F6');
    permStatus = 4; // PermissionStatus.permanentlyDenied
    await tapStart();
    check(!ctl.busy, 'F6 denied: dictation does not start');
    check(store.notes.length == before5 + 1, 'F6 a failed start saves nothing (no copy of the last note)');
    check(await waitFor(() => snackShows(tr(zh: '请到系统设置里为 EchoJot 开启', en: 'in Settings', zht: '請到系統設定為 EchoJot 開啟', ja: '設定で EchoJot に許可してください', ko: '설정에서 EchoJot에 허용해 주세요', de: 'für EchoJot in den Einstellungen', fr: 'pour EchoJot dans les Réglages', es: 'para EchoJot en Ajustes', pt: 'para o EchoJot nos Ajustes', it: 'per EchoJot nelle Impostazioni'))), 'F6 says which permission and where');
    await snap('permission-denied');
    final settingsAction = find.descendant(of: find.byType(SnackBar), matching: find.text(tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni')));
    check(settingsAction.evaluate().isNotEmpty, 'F6 toast offers Settings');
    if (settingsAction.evaluate().isNotEmpty) {
      await t.tap(settingsAction);
      await settle(t, 800);
    }
    check(openedAppSettings == 1, 'F6 Settings opens the app settings page');
    permStatus = 1;

    // ================= F7 recognizer not ready =================
    debugPrint('STEP F7');
    onDevice = false;
    await ctl.probe();
    await settle(t, 800);
    check(showsPart(tr(zh: '的离线识别还没就绪', en: 'isn’t ready offline yet', zht: '的離線辨識還沒準備好', ja: 'のオフライン認識はまだ準備できていません', ko: '오프라인 인식이 아직 준비되지 않았습니다', de: 'ist offline noch nicht bereit', fr: 'n’est pas encore prêt hors ligne', es: 'aún no está listo sin conexión', pt: 'ainda não está pronto offline', it: 'non è ancora pronto offline')), 'F7 home says the language is not ready offline');
    await snap('not-ready-notice');
    await tapStart();
    check(find.byType(LanguageHelpScreen).evaluate().isNotEmpty, 'F7 Start opens the Language not ready page');
    await snap('language-help');
    await tapText(tr(zh: '再检查一次', en: 'Check again', zht: '再檢查一次', ja: 'もう一度確認', ko: '다시 확인', de: 'Erneut prüfen', fr: 'Vérifier à nouveau', es: 'Comprobar de nuevo', pt: 'Verificar de novo', it: 'Ricontrolla'));
    check(await waitFor(() => snackShows(tr(zh: '还没就绪', en: 'is still not ready', zht: '還沒準備好', ja: 'はまだ準備できていません', ko: '아직 준비되지 않았어요', de: 'ist noch nicht bereit', fr: 'n’est toujours pas prêt', es: 'todavía no está listo', pt: 'ainda não está pronto', it: 'non è ancora pronto'))), 'F7 Check again says still not ready');
    clearSnack();
    await settle(t, 500);
    final before8 = store.notes.length;
    rec.next = speech;
    await tapText(tr(zh: '改用 Whisper 离线', en: 'Use Whisper offline instead', zht: '改用 Whisper 離線', ja: 'Whisper オフラインを使う', ko: 'Whisper 오프라인 사용', de: 'Whisper offline nutzen', fr: 'Utiliser Whisper hors ligne', es: 'Usar Whisper sin conexión', pt: 'Usar o Whisper offline', it: 'Usa Whisper offline'));
    check(DictationEnginePref.current.value == DictationEngine.whisper, 'F7 one tap switches to Whisper');
    check(await waitFor(() => snackShows(tr(zh: '已切换到 Whisper 离线', en: 'Switched to Whisper offline', zht: '已切換到 Whisper 離線', ja: 'Whisper オフラインに切り替えました', ko: 'Whisper 오프라인으로 바꿨습니다', de: 'Zu Whisper offline gewechselt', fr: 'Passé à Whisper hors ligne', es: 'Cambiado a Whisper sin conexión', pt: 'Mudou para o Whisper offline', it: 'Passato a Whisper offline'))), 'F7 says it switched');
    // The Start that led here goes on, now with Whisper (F8 continues it).
    check(ctl.listening && ctl.engine == DictationEngine.whisper, 'F7 the Start continues as a Whisper recording');
    await settle(t, 600);
    check((await JsonFileStore('dictation_engine.json').read())?['engine'] == 'whisper', 'F7 engine choice saved');
    onDevice = true;
    await ctl.probe();

    // ================= F8 Whisper dictation =================
    debugPrint('STEP F8');
    check(rec.starts == 1 && ctl.listening, 'F8 Whisper recording started');
    check(shows(tr(zh: '录音中', en: 'Recording', zht: '錄音中', ja: '録音中', ko: '녹음 중', de: 'Aufnahme', fr: 'Enregistrement', es: 'Grabando', pt: 'Gravando', it: 'Registrazione')) && showsPart(tr(zh: '停止后开始转写', en: 'Transcribes after you stop', zht: '停止後開始轉寫', ja: '停止すると文字起こしが始まります', ko: '멈추면 변환을 시작합니다', de: 'Wird nach dem Stoppen transkribiert', fr: 'La transcription commence à l’arrêt', es: 'Se transcribe al detenerte', pt: 'Transcreve quando você parar', it: 'Trascrive quando ti fermi')),
        'F8 status says Recording; text comes after stop');
    await settle(t, 1500);
    await snap('whisper-recording');
    await tapStop();
    check(await waitFor(() => ctl.transcribing, ms: 3000), 'F8 Stop starts the transcription');
    await settle(t, 400);
    if (ctl.transcribing) await snap('whisper-transcribing');
    check(await waitIdle(), 'F8 transcription finished');
    await settle(t, 800);
    check(store.notes.length == before8 + 1, 'F8 one note saved');
    final n8 = store.notes.first;
    debugPrint('INFO F8 transcript: ${n8.text}');
    check(heard(n8.text), 'F8 Whisper note holds the spoken words (${n8.text})');
    check(recordings().isEmpty, 'F8 recording deleted after transcription');
    check(!tmp.listSync().any((e) => e.path.contains('echojot_whisper_')), 'F8 Whisper work files removed');
    check(await waitFor(() => snackShows(savedToast)), 'F8 toast says Note saved');
    await snap('whisper-note-saved');
    await settle(t, 1500);
    // ================= F23 rating prompt =================
    debugPrint('STEP F23');
    check(reviewAsks == 1, 'F23 rating prompt requested once after the 3rd saved dictation (asked $reviewAsks)');

    // ================= F9 too short =================
    debugPrint('STEP F9');
    final before9 = store.notes.length;
    rec.next = silenceWav(400);
    await tapStart();
    await settle(t, 400);
    await tapStop();
    await waitIdle(seconds: 30);
    await settle(t, 800);
    check(store.notes.length == before9, 'F9 a 0.4 s recording makes no note');
    check(await waitFor(() => snackShows(tr(zh: '录音太短', en: 'too short', zht: '錄音太短', ja: '録音が短すぎます', ko: '녹음이 너무 짧습니다', de: 'zu kurz', fr: 'trop court', es: 'demasiado corta', pt: 'curta demais', it: 'troppo breve'))), 'F9 says the recording was too short');
    check(recordings().isEmpty, 'F9 short recording deleted');
    await snap('too-short');

    // ================= F10 End early & save =================
    debugPrint('STEP F10');
    final before10 = store.notes.length;
    rec.next = longSpeech;
    // The long fixture is English speech in both runs.
    await DictationLanguage.set('en-US');
    await tapStart();
    await settle(t, 600);
    await tapStop();
    check(await waitFor(() => ctl.transcribing, ms: 3000), 'F10 long recording is being transcribed');
    await settle(t, 300);
    // End early while part 1 is still running.
    await tapText(tr(zh: '提前结束并保存', en: 'End early & save', zht: '提前結束並儲存', ja: '途中で終えて保存', ko: '일찍 끝내고 저장', de: 'Früher beenden & sichern', fr: 'Arrêter et enregistrer', es: 'Terminar y guardar', pt: 'Encerrar e salvar', it: 'Termina e salva'));
    check(ctl.cancelRequested, 'F10 End early requested');
    check(shows(tr(zh: '正在结束…', en: 'Ending…', zht: '正在結束…', ja: '終了しています…', ko: '끝내는 중…', de: 'Wird beendet …', fr: 'Arrêt en cours…', es: 'Terminando…', pt: 'Encerrando…', it: 'Sto terminando…')), 'F10 button says Ending…');
    check(await waitFor(() => ctl.chunkCount == 2 || !ctl.busy, ms: 120000) && ctl.chunkCount == 2,
        'F10 recording split into 2 parts (${ctl.chunkCount})');
    if (ctl.busy) {
      check(showsPart(tr(zh: '第 1 / 2 段', en: 'Part 1 of 2', zht: '第 1 / 2 段', ja: 'パート 1 / 2', ko: '2개 중 1번째', de: 'Teil 1 von 2', fr: 'Partie 1 sur 2', es: 'Parte 1 de 2', pt: 'Parte 1 de 2', it: 'Parte 1 di 2')), 'F10 progress says Part 1 of 2');
      await snap('whisper-two-parts');
    }
    check(await waitIdle(), 'F10 transcription ended');
    await settle(t, 800);
    final n10 = store.notes.length == before10 + 1 ? store.notes.first : null;
    debugPrint('INFO F10 transcript: ${n10?.text}');
    check(n10 != null && n10.text.toLowerCase().contains('harbor') && !n10.text.toLowerCase().contains('lighthouse'),
        'F10 part 1 kept, part 2 skipped');
    check(await waitFor(() => snackShows(tr(zh: '已提前结束转写', en: 'ended early', zht: '已提前結束轉寫', ja: '文字起こしを途中で終了しました', ko: '변환을 일찍 끝냈습니다', de: 'früher beendet', fr: 'arrêtée plus tôt', es: 'terminó antes', pt: 'foi encerrada antes', it: 'terminata in anticipo'))), 'F10 says it ended early and kept part 1');
    check(recordings().isEmpty, 'F10 long recording deleted');
    await snap('ended-early');

    await DictationLanguage.set(null);
    ctl.setLanguage(DictationLanguage.effectiveTag);
    // ================= F11 dictation preferences =================
    debugPrint('STEP F11');
    clearSnack();
    await settle(t, 500);
    await t.tap(find.text(tr(zh: 'Whisper 离线', en: 'Whisper offline', zht: 'Whisper 離線', ja: 'Whisper オフライン', ko: 'Whisper 오프라인', de: 'Whisper offline', fr: 'Whisper hors ligne', es: 'Whisper sin conexión', pt: 'Whisper offline', it: 'Whisper offline')).last);
    await settle(t);
    check(shows(tr(zh: '听写偏好', en: 'Dictation preferences', zht: '聽寫偏好', ja: '音声入力の設定', ko: '받아쓰기 환경설정', de: 'Diktat-Einstellungen', fr: 'Préférences de dictée', es: 'Preferencias de dictado', pt: 'Preferências de ditado', it: 'Preferenze di dettatura')), 'F11 dock opens Dictation preferences');
    await snap('prefs');
    await t.tap(find.text(tr(zh: '系统设备端', en: 'System on-device', zht: '系統裝置端', ja: 'システム（端末内）', ko: '시스템 온디바이스', de: 'System auf dem Gerät', fr: 'Système sur l’appareil', es: 'Sistema en el dispositivo', pt: 'Sistema no aparelho', it: 'Sistema sul dispositivo')));
    await settle(t, 500);
    await tapText('English (UK)', scroll: true);
    await tapText(tr(zh: '使用这些设置', en: 'Use these preferences', zht: '使用這些設定', ja: 'この設定を使う', ko: '이 설정 사용', de: 'Diese Einstellungen nutzen', fr: 'Utiliser ces préférences', es: 'Usar estas preferencias', pt: 'Usar estas preferências', it: 'Usa queste preferenze'));
    await settle(t, 800);
    check(DictationEnginePref.current.value == DictationEngine.system && DictationLanguage.effectiveTag == 'en-GB',
        'F11 engine System and language English (UK) applied');
    check((await JsonFileStore('dictation_language.json').read())?['tag'] == 'en-GB', 'F11 dictation language saved');
    check(shows('English (UK)'), 'F11 dock shows English (UK)');
    await DictationLanguage.set(null);
    ctl.setLanguage(DictationLanguage.effectiveTag);
    await settle(t, 500);

    // ================= F12 search =================
    debugPrint('STEP F12');
    await t.tap(find.byTooltip(tr(zh: '搜索', en: 'Search', zht: '搜尋', ja: '検索', ko: '검색', de: 'Suchen', fr: 'Rechercher', es: 'Buscar', pt: 'Buscar', it: 'Cerca')));
    await settle(t, 600);
    final term = zh ? '牛奶' : 'milk';
    await t.enterText(find.byType(TextField).first, term);
    await settle(t, 800);
    final rows = find.byType(NoteRow).evaluate().map((e) => (e.widget as NoteRow).note).toList();
    check(rows.isNotEmpty && rows.every((n) => n.text.toLowerCase().contains(term)), 'F12 search "$term" shows only matching notes (${rows.length})');
    await snap('search');
    await t.enterText(find.byType(TextField).first, 'zzqqxx');
    await settle(t, 600);
    check(shows(tr(zh: '没有匹配的笔记', en: 'No matching notes', zht: '沒有符合的筆記', ja: '一致するメモはありません', ko: '일치하는 메모가 없어요', de: 'Keine passenden Notizen', fr: 'Aucune note correspondante', es: 'No hay notas que coincidan', pt: 'Nenhuma nota encontrada', it: 'Nessuna nota corrispondente')), 'F12 no-match message');
    await t.tap(find.byTooltip(tr(zh: '搜索', en: 'Search', zht: '搜尋', ja: '検索', ko: '검색', de: 'Suchen', fr: 'Rechercher', es: 'Buscar', pt: 'Buscar', it: 'Cerca')));
    await settle(t, 600);
    check(find.byType(NoteRow).evaluate().length >= 3, 'F12 closing search shows every note again');

    // ================= F13 note page edit + autosave =================
    debugPrint('STEP F13');
    final target = store.notes.firstWhere((n) => n.text == want3, orElse: () => store.notes.first);
    await reveal(find.text(target.title));
    await t.tap(find.text(target.title).first);
    await settle(t);
    check(find.byType(NoteScreen).evaluate().isNotEmpty, 'F13 tapping a note opens it');
    final edited = '${target.text} ${zh ? '下午三点前。' : 'Before 3 pm.'}';
    await t.enterText(find.descendant(of: find.byType(NoteScreen), matching: find.byType(TextField)), edited);
    await t.pump(const Duration(milliseconds: 200));
    check(shows(tr(zh: '保存中', en: 'Saving', zht: '儲存中', ja: '保存中', ko: '저장 중', de: 'Wird gesichert', fr: 'Enregistrement', es: 'Guardando', pt: 'Salvando', it: 'Salvataggio')), 'F13 shows Saving while typing');
    await settle(t, 1600);
    check(shows(tr(zh: '已自动保存', en: 'Autosaved', zht: '已自動儲存', ja: '自動保存済み', ko: '자동 저장됨', de: 'Automatisch gesichert', fr: 'Enregistré automatiquement', es: 'Guardado automáticamente', pt: 'Salvo automaticamente', it: 'Salvato automaticamente')), 'F13 shows Autosaved');
    check(target.text == edited.trim(), 'F13 edit applied to the note');
    check((await reload()).any((n) => n.text == edited.trim()), 'F13 edit on disk');
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t, 600);
    await snap('note-edited');

    // ================= F14 copy =================
    debugPrint('STEP F14');
    await tapText(tr(zh: '复制文字', en: 'Copy text', zht: '複製文字', ja: 'テキストをコピー', ko: '텍스트 복사', de: 'Text kopieren', fr: 'Copier le texte', es: 'Copiar texto', pt: 'Copiar texto', it: 'Copia testo'));
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    check(clip?.text == edited.trim() || clip?.text == edited, 'F14 clipboard holds the note text');
    check(await waitFor(() => snackShows(tr(zh: '已复制', en: 'Copied', zht: '已複製', ja: 'コピーしました', ko: '복사했어요', de: 'Kopiert', fr: 'Copié', es: 'Copiado', pt: 'Copiado', it: 'Copiato'))), 'F14 says Copied');

    // ================= F15 share card / plain text =================
    debugPrint('STEP F15');
    clearSnack();
    await settle(t, 500);
    await tapText(tr(zh: '分享笔记', en: 'Share note', zht: '分享筆記', ja: 'メモを共有', ko: '메모 공유', de: 'Notiz teilen', fr: 'Partager la note', es: 'Compartir nota', pt: 'Compartilhar nota', it: 'Condividi nota'));
    check(shows(tr(zh: '包含笔记文字', en: 'Include the text', zht: '包含筆記文字', ja: '本文を入れる', ko: '본문 포함', de: 'Text einfügen', fr: 'Inclure le texte', es: 'Incluir el texto', pt: 'Incluir o texto', it: 'Includi il testo')), 'F15 share sheet opens');
    final sw = find.byType(Switch);
    check(sw.evaluate().isNotEmpty && !(t.widget<Switch>(sw.first).value), 'F15 text is off by default');
    await snap('share-sheet');
    shared.clear();
    await tapText(tr(zh: '分享图片', en: 'Share image', zht: '分享圖片', ja: '画像を共有', ko: '이미지 공유', de: 'Bild teilen', fr: 'Partager l’image', es: 'Compartir imagen', pt: 'Compartilhar imagem', it: 'Condividi immagine'));
    await settle(t, 2500);
    final files = [
      for (final s in shared)
        for (final p in (s['paths'] as List? ?? const [])) '$p',
    ];
    debugPrint('INFO share args: $shared');
    check(files.length == 1 && files.first.endsWith('.png'), 'F15 one PNG handed to the share sheet');
    if (files.isNotEmpty && File(files.first).existsSync()) {
      final bytes = File(files.first).readAsBytesSync();
      final frame = await (await ui.instantiateImageCodec(bytes)).getNextFrame();
      check(frame.image.width == 1080 && frame.image.height == 1350,
          'F15 share card is 1080 × 1350 (${frame.image.width} × ${frame.image.height})');
      nav().push(MaterialPageRoute(builder: (_) => Scaffold(backgroundColor: Colors.black, body: Center(child: Image.memory(bytes)))));
      await settle(t, 1200);
      await snap('share-card-png');
      nav().pop();
      await settle(t, 600);
    }
    if (!shows(tr(zh: '包含笔记文字', en: 'Include the text', zht: '包含筆記文字', ja: '本文を入れる', ko: '본문 포함', de: 'Text einfügen', fr: 'Inclure le texte', es: 'Incluir el texto', pt: 'Incluir o texto', it: 'Includi il testo'))) {
      await tapText(tr(zh: '分享笔记', en: 'Share note', zht: '分享筆記', ja: 'メモを共有', ko: '메모 공유', de: 'Notiz teilen', fr: 'Partager la note', es: 'Compartir nota', pt: 'Compartilhar nota', it: 'Condividi nota'));
    }
    shared.clear();
    await tapText(tr(zh: '改为分享纯文字', en: 'Share the plain text instead', zht: '改為分享純文字', ja: 'テキストだけを共有', ko: '텍스트만 공유', de: 'Stattdessen nur Text teilen', fr: 'Partager plutôt le texte brut', es: 'Compartir solo el texto', pt: 'Compartilhar só o texto', it: 'Condividi solo il testo'));
    await settle(t, 1200);
    check(shared.isNotEmpty && shared.last['text'] == edited.trim(), 'F15 plain text shared is the note text');

    // ================= F16 delete from note page + Undo =================
    debugPrint('STEP F16');
    final countBefore16 = store.notes.length;
    await tapText(tr(zh: '删除笔记', en: 'Delete note', zht: '刪除筆記', ja: 'メモを削除', ko: '메모 삭제', de: 'Notiz löschen', fr: 'Supprimer la note', es: 'Eliminar nota', pt: 'Excluir nota', it: 'Elimina nota'), scroll: true);
    check(showsPart(tr(zh: '删除「', en: 'Delete “', zht: '刪除「', ja: '」を削除しますか', ko: '삭제할까요', de: 'löschen?', fr: 'Supprimer « ', es: '¿Eliminar «', pt: 'Excluir “', it: 'Eliminare «')), 'F16 confirm dialog');
    await tapText(tr(zh: '保留', en: 'Keep it', zht: '保留', ja: '残す', ko: '유지', de: 'Behalten', fr: 'Garder', es: 'Conservar', pt: 'Manter', it: 'Tieni'));
    check(store.notes.length == countBefore16 && find.byType(NoteScreen).evaluate().isNotEmpty, 'F16 Keep it keeps the note');
    await tapText(tr(zh: '删除笔记', en: 'Delete note', zht: '刪除筆記', ja: 'メモを削除', ko: '메모 삭제', de: 'Notiz löschen', fr: 'Supprimer la note', es: 'Eliminar nota', pt: 'Excluir nota', it: 'Elimina nota'), scroll: true);
    await t.tap(find.text(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina')).last);
    check(await waitFor(() => snackShows(tr(zh: '已删除', en: 'Deleted', zht: '已刪除', ja: 'を削除しました', ko: '삭제됨', de: 'gelöscht', fr: 'supprimée', es: 'eliminada', pt: 'excluída', it: 'eliminata'))), 'F16 home says Deleted');
    check(store.notes.length == countBefore16 - 1, 'F16 note removed');
    final undoAfterDelete = find.descendant(of: find.byType(SnackBar), matching: find.text(tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'))).hitTestable();
    final undoReady = await waitFor(() => exists(undoAfterDelete), ms: 3000);
    check(undoReady, 'F16 Undo becomes tappable after returning home');
    await snap('deleted-undo');
    if (undoReady) await t.tap(undoAfterDelete.last);
    await settle(t, 1000);
    check(store.notes.length == countBefore16 && store.notes.any((n) => n.text == edited.trim()), 'F16 Undo restores the note');

    // ================= F17 swipe to delete + Undo =================
    debugPrint('STEP F17');
    final firstRow = find.byType(NoteRow).first;
    final swiped = (t.widget<NoteRow>(firstRow)).note;
    final idx = store.indexOf(swiped);
    await t.drag(firstRow, const Offset(-500, 0));
    await settle(t, 1200);
    check(!store.notes.contains(swiped), 'F17 swipe left deletes');
    check(await waitFor(() => snackShows(tr(zh: '已删除', en: 'Deleted', zht: '已刪除', ja: 'を削除しました', ko: '삭제됨', de: 'gelöscht', fr: 'supprimée', es: 'eliminada', pt: 'excluída', it: 'eliminata'))), 'F17 says Deleted with Undo');
    await t.tap(find.descendant(of: find.byType(SnackBar), matching: find.text(tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'))).last);
    await settle(t, 1000);
    check(store.indexOf(swiped) == idx, 'F17 Undo puts it back in place');
    check((await reload()).any((n) => n.id == swiped.id), 'F17 restored note on disk');

    // ================= F18 export (free) =================
    debugPrint('STEP F18');
    await openSettings();
    await settle(t);
    check(store.notes.length > 3, 'F18 more than 3 notes (${store.notes.length})');
    await tapText(tr(zh: '导出全部笔记', en: 'Export all notes', zht: '匯出全部筆記', ja: 'すべてのメモを書き出す', ko: '모든 메모 내보내기', de: 'Alle Notizen exportieren', fr: 'Exporter toutes les notes', es: 'Exportar todas las notas', pt: 'Exportar todas as notas', it: 'Esporta tutte le note'), scroll: true);
    check(shows(tr(zh: '免费版导出最近 3 条', en: 'Free export: 3 newest notes', zht: '免費版匯出最近 3 則', ja: '無料版：最新 3 件を書き出し', ko: '무료 버전: 최근 메모 3개 내보내기', de: 'Gratis-Export: die 3 neuesten', fr: 'Export gratuit : les 3 plus récentes', es: 'Exportación gratis: las 3 más recientes', pt: 'Exportação grátis: as 3 mais recentes', it: 'Esportazione gratuita: le 3 più recenti')), 'F18 free export says it is the 3 newest');
    await snap('export-free-dialog');
    shared.clear();
    await tapText(tr(zh: '导出 3 条', en: 'Export 3', zht: '匯出 3 則', ja: '3 件を書き出す', ko: '3개 내보내기', de: '3 exportieren', fr: 'Exporter 3', es: 'Exportar 3', pt: 'Exportar 3', it: 'Esporta 3'));
    await settle(t, 1200);
    final exported = shared.isEmpty ? '' : '${shared.last['text']}';
    final sections = '## '.allMatches(exported).length;
    check(sections == 3, 'F18 free export has 3 notes ($sections)');
    check(store.notes.take(3).every((n) => exported.contains(n.text)), 'F18 the 3 exported are the newest');

    // ================= F19 free limit 30 =================
    debugPrint('STEP F19');
    await popToHome();
    var k = 0;
    while (store.notes.length < freeNoteLimit - 1) {
      // Synthetic notes to reach the limit quickly.
      await store.add(Note(id: 'pad-${k++}', createdAt: DateTime.now().subtract(Duration(days: 30 + k)), text: 'Pad note $k.'));
    }
    await settle(t, 600);
    await DictationEnginePref.set(DictationEngine.system);
    await tapStart();
    await emit({'type': 'final', 'text': zh ? '第三十条' : 'note thirty'});
    await tapStop();
    check(await waitFor(() => store.notes.length == freeNoteLimit), 'F19 the 30th note saves on the free plan');
    await settle(t, 1200);
    await tapStart();
    check(!ctl.busy, 'F19 the 31st does not start dictating');
    check(showsPart(tr(zh: '免费版可保存 30 条笔记', en: 'The free plan keeps 30 notes', zht: '免費版可保存 30 則筆記', ja: '無料版で保存できるメモは 30 件', ko: '무료 버전은 메모 30개까지', de: 'Die Gratisversion speichert 30 Notizen', fr: 'La version gratuite garde 30 notes', es: 'El plan gratuito guarda 30 notas', pt: 'O plano gratuito guarda 30 notas', it: 'Il piano gratuito conserva 30 note')), 'F19 paywall explains the 30-note limit');
    check(showsPart(r'$') || showsPart('¥') || showsPart('€') || showsPart('£'), 'F20 paywall shows a price');
    await snap('paywall-limit');
    await t.tap(find.byIcon(Icons.close).last);
    await settle(t);
    check(store.notes.length == freeNoteLimit && !ctl.busy, 'F19 still 30 notes after closing');

    // ================= F20 paywall =================
    debugPrint('STEP F20');
    await openSettings();
    await settle(t);
    await tapText(tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro を見る', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'));
    check(shows(tr(zh: '每个念头都留下', en: 'Keep every spoken thought', zht: '每個念頭都留下', ja: '話した思いつきをすべて残す', ko: '말한 생각을 모두 간직', de: 'Jeden Gedanken behalten', fr: 'Gardez chaque idée dictée', es: 'Guarda cada idea dictada', pt: 'Guarde cada ideia falada', it: 'Tieni ogni pensiero dettato')) && shows(tr(zh: '整本导出', en: 'Export your complete notebook', zht: '整本匯出', ja: 'すべてのメモを書き出す', ko: '노트 전체 내보내기', de: 'Das ganze Notizbuch exportieren', fr: 'Exportez tout votre carnet', es: 'Exporta todo tu cuaderno', pt: 'Exporte o caderno inteiro', it: 'Esporta tutto il quaderno')),
        'F20 paywall lists the Pro benefits');
    check(shows(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti')), 'F20 paywall has Restore purchases');
    await snap('paywall');
    await tapText(tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'));
    check(await waitFor(() => find.byType(SnackBar).evaluate().isNotEmpty, ms: 20000), 'F20 Unlock Pro gives a visible answer');
    await snap('unlock-answer');
    clearSnack();
    await settle(t, 600);
    await tapText(tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'), scroll: true);
    check(showsPart('apple.com/legal/internet-services/itunes/dev/stdeula'), 'F20 Terms of use shows the EULA link');
    nav().pop();
    await settle(t);

    // ================= F21 Pro (synthetic delivery) =================
    debugPrint('STEP F21');
    await store.unlockPro(); // what main.dart passes as onUnlocked
    PurchaseService.instance.unlocked.value++;
    await settle(t, 1500);
    check(find.byType(PaywallScreen).evaluate().isEmpty, 'F21 paywall closed itself');
    check(shows(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato')) && shows(tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato')), 'F21 Settings says Unlocked');
    await snap('settings-pro');
    shared.clear();
    await tapText(tr(zh: '导出全部笔记', en: 'Export all notes', zht: '匯出全部筆記', ja: 'すべてのメモを書き出す', ko: '모든 메모 내보내기', de: 'Alle Notizen exportieren', fr: 'Exporter toutes les notes', es: 'Exportar todas las notas', pt: 'Exportar todas as notas', it: 'Esporta tutte le note'), scroll: true);
    await settle(t, 1200);
    final all = shared.isEmpty ? '' : '${shared.last['text']}';
    check('## '.allMatches(all).length == store.notes.length, 'F18 Pro export has all ${store.notes.length} notes');
    await popToHome();
    await tapStart();
    await emit({'type': 'final', 'text': zh ? '第三十一条' : 'note thirty one'});
    await tapStop();
    check(await waitFor(() => store.notes.length == freeNoteLimit + 1), 'F21 a 31st note with Pro');
    await settle(t, 1000);

    // ================= F22 settings =================
    debugPrint('STEP F22');
    await openSettings();
    await settle(t);
    check(shows(tr(zh: '回声笔记 · 版本 1.2.1', en: 'EchoJot · Version 1.2.1', zht: 'EchoJot · 版本 1.2.1', ja: 'EchoJot · バージョン 1.2.1', ko: 'EchoJot · 버전 1.2.1', de: 'EchoJot · Version 1.2.1', fr: 'EchoJot · Version 1.2.1', es: 'EchoJot · Versión 1.2.1', pt: 'EchoJot · Versão 1.2.1', it: 'EchoJot · Versione 1.2.1')), 'F22 About row shows version 1.2.1');
    check(shows(tr(zh: '给我们评分', en: 'Rate this app', zht: '為我們評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app')), 'F22 Rate this app row present');
    check(showsPart(tr(zh: '系统设备端 · 可用', en: 'System on-device · ready', zht: '系統裝置端 · 可用', ja: 'システム（端末内） · 利用可能', ko: '시스템 온디바이스 · 사용 가능', de: 'System auf dem Gerät · bereit', fr: 'Système sur l’appareil · prêt', es: 'Sistema en el dispositivo · listo', pt: 'Sistema no aparelho · pronto', it: 'Sistema sul dispositivo · pronto')), 'F22 engine row says the engine is ready');
    await snap('settings');
    await tapText(tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'));
    check(showsPart(tr(zh: '不收集、不存储、不传输任何个人数据', en: 'does not collect, store, or transmit any personal data', zht: '不收集、不儲存、不傳輸任何個人資料', ja: '個人データを収集、保存、送信しません', ko: '어떤 개인 데이터도 수집·저장·전송하지 않습니다', de: 'erhebt, speichert und überträgt keine personenbezogenen Daten', fr: 'ne collecte, ne stocke et ne transmet aucune donnée personnelle', es: 'no recopila, almacena ni transmite ningún dato personal', pt: 'não coleta, armazena nem transmite nenhum dado pessoal', it: 'non raccoglie, conserva né trasmette alcun dato personale')), 'F22 privacy policy opens');
    nav().pop();
    await settle(t);
    await tapText(tr(zh: '离线听写是怎么做到的', en: 'How offline dictation works', zht: '離線聽寫是怎麼做到的', ja: 'オフライン音声入力のしくみ', ko: '오프라인 받아쓰기는 어떻게 될까요', de: 'So funktioniert das Offline-Diktat', fr: 'Comment marche la dictée hors ligne', es: 'Cómo funciona el dictado sin conexión', pt: 'Como funciona o ditado offline', it: 'Come funziona la dettatura offline'));
    check(showsPart(tr(zh: '不会下载', en: 'never downloaded', zht: '不會下載', ja: 'ダウンロードなし', ko: '다운로드 없음', de: 'nie heruntergeladen', fr: 'jamais téléchargé', es: 'nunca se descarga', pt: 'nunca baixado', it: 'mai scaricato')), 'F22 How it works opens');
    await snap('how-it-works');
    nav().pop();
    await settle(t);
    await tapText(tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'), scroll: true);
    check(showsPart('whisper.cpp'), 'F22 About page opens');
    nav().pop();
    await settle(t);
    await tapText(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'), scroll: true);
    check(await waitFor(() => find.byType(SnackBar).evaluate().isNotEmpty, ms: 8000), 'F22 Restore purchases gives a visible answer');
    await settle(t, 6500); // the "nothing found" follow-up arrives 5 s later
    clearSnack();

    // Language switch (rebuilds the app; F2 rides on the rebuilt home's launch check).
    final leftover2 = File('${tmp.path}/echojot_rec_2000.wav');
    await leftover2.writeAsBytes(speech, flush: true);
    final countBefore2 = store.notes.length;
    final other = zh ? 'en' : 'zh';
    await popToHome();
    await openSettings();
    await settle(t);
    await tapText(tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'));
    await tapText(AppLanguage.label(other));
    await settle(t, 2000);
    check(AppLanguage.effectiveCode == other, 'F22 language switched to $other at once');
    check((await JsonFileStore('language.json').read())?['code'] == other, 'F22 language choice saved');
    // ================= F2 recovery: Delete recording =================
    debugPrint('STEP F2');
    final title2 = other == 'zh' ? '有录音还没转成文字' : 'A recording was not transcribed';
    check(await waitFor(() => shows(title2)), 'F2 rebuilt home offers the new leftover recording');
    await snap('language-switched-recovery');
    clearSnack();
    await settle(t, 400);
    await t.tap(find.text(other == 'zh' ? '删除录音' : 'Delete recording'));
    await settle(t, 1200);
    check(!leftover2.existsSync(), 'F2 Delete recording deletes the file');
    check(store.notes.length == countBefore2, 'F2 no note made');
    await AppLanguage.set(lang);
    await settle(t, 2000);
    check(AppLanguage.effectiveCode == lang, 'F22 language back to $lang');

    // ================= F24 dark mode =================
    debugPrint('STEP F24');
    t.binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await settle(t, 1200);
    await snap('home-dark');
    await t.tap(find.byType(NoteRow).first);
    await settle(t);
    await snap('note-dark');
    nav().pop();
    await settle(t);
    await tapStart();
    await emit({'type': 'partial', 'text': zh ? '深色模式下的听写' : 'dictating in dark mode'});
    await settle(t, 400);
    await snap('dictating-dark');
    await tapStop();
    await waitIdle(seconds: 10);
    await settle(t, 1200);
    t.binding.platformDispatcher.clearPlatformBrightnessTestValue();
    await settle(t, 800);

    // ================= F25 reload =================
    debugPrint('STEP F25');
    final r = await reload();
    final s2 = await NoteStore.open();
    check(r.length == store.notes.length, 'F25 same number of notes after reload (${r.length})');
    check(store.notes.every((n) => r.any((o) => o.id == n.id && o.text == n.text && o.durationMs == n.durationMs)),
        'F25 every note survives a reload');
    check(s2.pro, 'F25 Pro survives a reload');

    FlutterError.onError = origOnError;
    debugPrint('E2E SUMMARY: ${failures.isEmpty ? 'ALL PASS' : '${failures.length} FAIL'} ($lang)');
    for (final f in failures) {
      debugPrint('  FAILED: $f');
    }
    expect(failures, isEmpty);
  });
}
