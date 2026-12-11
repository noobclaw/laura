// AutoSnore — G8e end-to-end acceptance on the iOS simulator.
//
// Run: gh workflow run store-shots.yml -f app=apps/autosnore -f langs=en
//        -f target=features_e2e_test.dart -f suffix=-acc
//
// EVERY USER-FACING FEATURE (PLAN.md, store/listing.md, store-aso/spec.json,
// and what the screens offer) and the check that covers it:
//  F1  First-run briefing "Three things before you sleep" (iOS: lock screen OK) .... briefing
//  F2  Microphone permission: denied panel -> Grant access -> recording ........... mic-denied
//      permanently denied -> Open settings; recorder failure -> Retry ........... mic-perm / mic-error
//  F3  Live night screen: elapsed clock, events so far, live level, "Listening" ... live
//  F4  Stop needs confirmation; a back gesture asks too; Keep recording keeps going  stop-confirm
//  F5  Microphone interruption: live warning, gap booked as interrupted time ....... interrupted
//  F6  Snore detection on the real path (PCM -> 200 ms RMS dBFS -> detector)
//      against a known timeline: count, start times, lengths, peaks; a 0.2 s click
//      and a faint sound below the Medium threshold are NOT counted .............. night A
//  F7  Morning report: score + band, time listened, events / index, time snoring
//      + share, loudest moment, interruption note, rhythm note, top-3 loudest,
//      ridge chart, detected-events list (time order) ............................ report-A*
//  F8  Quiet night: "No clear snoring was detected" ................................ report-C
//  F9  Sensitivity slider (Settings): saved, stored with the night, and applied —
//      the faint sound IS counted at High ......................................... night B
//  F10 Nights saved to disk (atomic JSON); the minute checkpoint; a night whose
//      app died is recovered on the next launch, flagged "ended early" + toast ..... night D
//  F11 Home: last-night card, recent nights, free note ............................. home
//  F12 History: free shows 3 latest + how many older are kept; Pro shows all ....... history*
//  F13 Delete a night, then Undo (memory and disk) ................................. delete
//  F14 Share report image: 1080x1350 PNG, date/times hidden by default, toggles .... share
//  F15 Per-night CSV export (Pro; free -> paywall), contents = detected events ...... csv-night
//  F16 Trends (Pro; free -> paywall): this week / previous week / month, the
//      hour-weighted average vs an independent calculation, change vs the period
//      before, nights recorded, sensitivity + comparison rows ...................... trends*
//  F17 Trend CSV (Trends screen) and all-nights CSV (Settings) ..................... csv-trend / csv-all
//  F18 Paywall: reason, benefits, price, Unlock Pro and Restore answer visibly,
//      privacy + terms pages, close; Pro unlock reveals the older nights ........... paywall*
//  F19 Settings: Pro card, language switch (immediate, persisted), privacy policy,
//      how detection works (no medical claim), restore, licences, about, rate ...... settings*
//  F20 Rating prompt counts only saved nights with >= 1 h listened; asks on the 3rd  rating
//  F21 A failed save (disk full) is shown to the user, never silent ................ save-error
//
// WHAT IS SYNTHETIC (the simulator has no microphone and no night to wait for):
//  * PCM: SynthController replaces only the microphone stream and the clocks of
//    the real RecordingController. The audio is generated here: room hiss at
//    -60 dBFS RMS (fixed pseudo-random noise) plus 120 Hz tone bursts of known
//    RMS level, start and length. Everything after the stream — windowing, RMS,
//    the detector, the stall watchdog and gap booking, start/end stamps,
//    checkpoints, saving — is the app's own code. The night's clock is a fake
//    one advanced in step with the audio fed, so a 71-minute night runs in
//    seconds; an "interruption" is the clock jumping 15 minutes with no audio.
//  * Four older nights (9, 8, 5 and 3 days ago) are seeded straight into the
//    store with known event counts and hours, because trends and history need
//    nights from earlier days.
//  * The system share sheet is replaced by a capture (export.dart
//    debugShareOverride) so the exact files can be opened and checked.
//  * The store purchase itself cannot run here: Pro is granted through the same
//    callback a completed purchase fires (store.unlockPro + the unlocked signal).
//  * The rating dialog is replaced by a counter (ReviewPrompt.requestOverride).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:autosnore/core/json_file_store.dart';
import 'package:autosnore/core/l10n.dart';
import 'package:autosnore/core/purchase.dart';
import 'package:autosnore/core/review_prompt.dart';
import 'package:autosnore/main.dart' as app;
import 'package:autosnore/tool/export.dart';
import 'package:autosnore/tool/models.dart';
import 'package:autosnore/tool/recording_controller.dart';
import 'package:autosnore/tool/recording_screen.dart';
import 'package:autosnore/tool/store.dart';
import 'package:autosnore/tool/ui/format.dart';
import 'package:autosnore/tool/ui/home_screen.dart';
import 'package:autosnore/tool/ui/report_screen.dart';
import 'package:autosnore/tool/ui/settings_screen.dart';
import 'package:autosnore/tool/ui_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

const int sampleRate = 16000;
const int chunkMs = 100; // the plugin hands PCM over in small chunks
const int chunkSamples = sampleRate * chunkMs ~/ 1000;
const double roomDb = -60; // synthetic room hiss, dBFS RMS

/// The real recording engine with only the microphone and the clocks swapped.
class SynthController extends RecordingController {
  SynthController({required super.sensitivity, required int startWallMs, this.permission = MicPermission.granted, this.failStart = false})
      : wall = startWallMs,
        t0 = startWallMs;

  /// Fake wall clock (ms since epoch); advanced by [feed] and by gaps.
  int wall;
  final int t0;
  MicPermission permission;
  final bool failStart;
  final StreamController<Uint8List> pcm = StreamController<Uint8List>(sync: true);

  @override
  Future<MicPermission> ensurePermission() async => permission;
  @override
  int wallNowMs() => wall;
  @override
  int monoNowMs() => wall - t0;
  @override
  Future<Stream<Uint8List>> openStream() async {
    if (failStart) throw StateError('synthetic: microphone unavailable');
    return pcm.stream;
  }

  // The synthetic stream comes back by itself when the test feeds it again.
  @override
  Future<void> recoverStream() async {}
}

/// A tone burst in audio time.
class Burst {
  const Burst(this.startMs, this.durMs, this.db);
  final int startMs, durMs;
  final double db;
}

final Map<double?, Uint8List> _chunks = {};

/// 100 ms of PCM16: room hiss at [roomDb] plus, for a burst, a 120 Hz tone
/// whose RMS is [toneDb] (120 Hz fits 12 whole cycles in 100 ms, so every
/// 200 ms window of a burst has the same RMS).
Uint8List chunkFor(double? toneDb) => _chunks.putIfAbsent(toneDb, () {
      final bytes = Uint8List(chunkSamples * 2);
      final bd = ByteData.sublistView(bytes);
      var seed = 12345;
      final noiseAmp = 32768 * math.pow(10, roomDb / 20) * math.sqrt(3); // uniform: RMS = a/sqrt(3)
      final toneAmp = toneDb == null ? 0.0 : 32768 * math.pow(10, toneDb / 20) * math.sqrt2;
      for (var i = 0; i < chunkSamples; i++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        final noise = (seed / 0x7fffffff * 2 - 1) * noiseAmp;
        final tone = toneAmp * math.sin(2 * math.pi * 120 * i / sampleRate);
        bd.setInt16(i * 2, (noise + tone).round().clamp(-32768, 32767), Endian.little);
      }
      return bytes;
    });

/// Expected RMS of a burst window: tone power plus room power.
double withRoom(double toneDb) => 10 * math.log(math.pow(10, toneDb / 10) + math.pow(10, roomDb / 10)) / math.ln10;

/// Feed audio [fromMs, toMs) to [c], advancing its clock with the audio.
Future<void> feed(SynthController c, int fromMs, int toMs, List<Burst> bursts) async {
  var n = 0;
  for (var a = fromMs; a < toMs; a += chunkMs) {
    double? db;
    for (final b in bursts) {
      if (a >= b.startMs && a < b.startMs + b.durMs) {
        db = b.db;
        break;
      }
    }
    c.wall += chunkMs;
    c.pcm.add(chunkFor(db));
    if (++n % 600 == 0) await Future<void>.delayed(Duration.zero);
  }
}

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// A seeded older night (synthetic data): [events] one-second events spread
/// evenly over [hours], [gapMin] minutes of it not listened.
SleepSession seed(int daysAgo, int events, {int hours = 7, int gapMin = 0}) {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day - daysAgo, 23).millisecondsSinceEpoch;
  final dur = hours * 3600000;
  final step = dur ~/ (events + 1);
  return SleepSession(
    id: 'seed-$daysAgo',
    startMs: start,
    endMs: start + dur,
    interruptedMs: gapMin * 60000,
    events: [for (var i = 0; i < events; i++) SnoreEvent(startMs: start + step * (i + 1), durationMs: 1000, peakDb: -30, avgDb: -31)],
  );
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AutoSnore every feature', timeout: const Timeout(Duration(minutes: 40)), (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    final failures = <String>[];
    var checks = 0;
    void check(bool ok, String what) {
      checks++;
      debugPrint('${ok ? 'PASS' : 'FAIL'} $what');
      if (!ok) failures.add(what);
    }

    bool shows(String s) => find.text(s).evaluate().isNotEmpty;
    bool showsPart(String s) => find.textContaining(s).evaluate().isNotEmpty;
    final docs = await getApplicationDocumentsDirectory();
    Future<Map<String, dynamic>> disk(String name) async {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      final f = File('${docs.path}/$name');
      if (!await f.exists()) return {};
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    }

    Future<Map<String, dynamic>?> diskNight(String id) async {
      final raw = await disk('autosnore.json');
      for (final s in (raw['sessions'] as List<dynamic>? ?? [])) {
        if ((s as Map<String, dynamic>)['id'] == id) return s;
      }
      return null;
    }

    Future<bool> tapFinder(Finder f, String what, {int wait = 1000}) async {
      if (f.evaluate().isEmpty) {
        check(false, 'can tap: $what');
        return false;
      }
      await t.ensureVisible(f);
      await settle(t, 300);
      await t.tap(f, warnIfMissed: false);
      await settle(t, wait);
      return true;
    }

    Future<bool> tapText(String s, {bool last = false, int wait = 1000}) async {
      // `.first` / `.last` of an empty finder throws: report it as a failed check.
      if (find.text(s).evaluate().isEmpty) {
        check(false, 'can tap: "$s"');
        return false;
      }
      return tapFinder(last ? find.text(s).last : find.text(s).first, '"$s"', wait: wait);
    }
    Future<void> back() async {
      await tapFinder(find.byIcon(Icons.chevron_left).last, 'back', wait: 900);
    }

    Future<void> scrollTo(Finder f) async {
      if (f.evaluate().isNotEmpty) return;
      try {
        await t.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
      } catch (_) {}
      await settle(t, 500);
    }

    final size = t.view.physicalSize / t.view.devicePixelRatio;
    // The night screen goes dark after a minute without a touch; the first
    // touch only wakes it. Tap the title area (no control there).
    Future<void> wake() async {
      await t.tapAt(Offset(size.width / 2, 130));
      await settle(t, 900);
    }

    Future<bool> waitFor(bool Function() ok, [int ms = 15000]) async {
      for (var i = 0; i < ms ~/ 250; i++) {
        if (ok()) return true;
        await t.pump(const Duration(milliseconds: 250));
      }
      return ok();
    }

    void clearSnacks() {
      for (final e in find.byType(ScaffoldMessenger).evaluate()) {
        final st = (e as StatefulElement).state;
        if (st is ScaffoldMessengerState) st.clearSnackBars();
      }
    }

    // A restore ends with one of these; the answer can arrive well after the
    // first "Looking for past purchases…" and would then cover the bottom of
    // the next screen.
    final restoreDone = <String>[
      tr(zh: '应用商店不可用(请确认已登录 App Store)', en: 'Store unavailable (make sure you are signed in to the App Store)', zht: 'App Store 無法使用（請確認已登入 App Store）', ja: 'ストアを利用できません（App Store にサインインしているか確認してください）', ko: '스토어를 사용할 수 없습니다(App Store에 로그인되어 있는지 확인하세요)', de: 'Store nicht verfügbar (prüfe, ob du im App Store angemeldet bist)', fr: 'Store indisponible (vérifiez que vous êtes connecté à l’App Store)', es: 'Tienda no disponible (comprueba que has iniciado sesión en el App Store)', pt: 'Loja indisponível (verifique se você está conectado à App Store)', it: 'Store non disponibile (verifica di aver effettuato l’accesso all’App Store)'),
      tr(zh: '这个商店账号下没有找到可恢复的购买', en: 'No previous purchase was found for this store account', zht: '這個商店帳號下找不到可恢復的購買', ja: 'このストアアカウントには復元できる購入がありません', ko: '이 스토어 계정에서 복원할 구매를 찾지 못했습니다', de: 'Für dieses Store-Konto wurde kein früherer Kauf gefunden', fr: 'Aucun achat précédent trouvé pour ce compte', es: 'No se encontró ninguna compra anterior en esta cuenta', pt: 'Nenhuma compra anterior encontrada nesta conta', it: 'Nessun acquisto precedente trovato per questo account'),
      tr(zh: '恢复购买失败', en: 'Could not restore purchases', zht: '無法恢復購買', ja: '購入を復元できませんでした', ko: '구매를 복원하지 못했습니다', de: 'Käufe konnten nicht wiederhergestellt werden', fr: 'Impossible de restaurer les achats', es: 'No se pudieron restaurar las compras', pt: 'Não foi possível restaurar as compras', it: 'Impossibile ripristinare gli acquisti'),
    ];
    Future<void> waitRestoreDone() async {
      await waitFor(() => restoreDone.any(shows), 20000);
      await settle(t, 800);
      clearSnacks();
      await settle(t, 600);
    }

    NavigatorState nav() => t.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> shot(String name) async {
      await settle(t, 400);
      await binding.takeScreenshot(name);
    }

    // Seams: share sheet, rating dialog, engine.
    final shared = <ShareParams>[];
    debugShareOverride = (p) async => shared.add(p);
    var reviewAsks = 0;
    ReviewPrompt.requestOverride = () async => reviewAsks++;
    // Two core actions already happened before this run: the next night of
    // an hour or more is the third and must ask.
    final review = JsonFileStore('review.json');
    review.write({'count': 2, 'v': 1});
    await review.flush();
    SynthController? live;
    var nextStart = 0;
    var nextPermission = MicPermission.granted;
    var nextFail = false;
    RecordingScreen.debugControllerFactory = (sens) => live =
        SynthController(sensitivity: sens, startWallMs: nextStart, permission: nextPermission, failStart: nextFail);

    // Older nights (synthetic, seeded): previous week 30 + 50 events over 7 h
    // each; this week 40 events over 7 h with 1 h not listened, 25 over 7 h.
    for (final s in [seed(9, 30), seed(8, 50), seed(5, 40, gapMin: 60), seed(3, 25)]) {
      store.addSession(s);
    }
    await settle(t, 1200);

    final startLabel = tr(zh: '开始记录今晚', en: 'Start night recording', zht: '開始記錄今晚', ja: '今夜の記録を開始', ko: '오늘 밤 기록 시작', de: 'Nachtaufzeichnung starten', fr: 'Démarrer l’enregistrement', es: 'Iniciar registro nocturno', pt: 'Iniciar registro noturno', it: 'Avvia registrazione notturna');
    final stopLabel = tr(zh: '停止并看报告', en: 'Stop & see report', zht: '停止並查看報告', ja: '停止してレポートを見る', ko: '중지하고 리포트 보기', de: 'Beenden & Bericht ansehen', fr: 'Arrêter et voir le rapport', es: 'Detener y ver informe', pt: 'Parar e ver relatório', it: 'Ferma e vedi il report');
    final now0 = DateTime.now().millisecondsSinceEpoch;

    // ===================================================== Night A (71 min)
    // Known timeline, audio seconds from the start:
    //  600..636  ten 1.0 s bursts at -26 dBFS, every 4 s (rhythmic)    -> 10 events
    //  900       0.2 s click at -20 dBFS (shorter than 350 ms)         -> ignored
    //  1500      1.0 s faint sound at -49 dBFS (below Medium threshold) -> ignored
    //  1800      the microphone stops for 15 min (clock jumps, no audio)
    //  2400..2435 eight 1.4 s bursts at -22 dBFS, every 5 s            -> 8 events
    //  3300      one 2.0 s burst at -14 dBFS (the loudest)             -> 1 event
    //  4275      Stop.
    const gapAtMs = 1800000, gapMs = 900000, endAMs = 4275000;
    final nightA = <Burst>[
      for (var k = 0; k < 10; k++) Burst(600000 + k * 4000, 1000, -26),
      const Burst(900000, 200, -20),
      const Burst(1500000, 1000, -49),
      for (var k = 0; k < 8; k++) Burst(2400000 + k * 5000, 1400, -22),
      const Burst(3300000, 2000, -14),
    ];
    final expectedA = <Burst>[
      for (var k = 0; k < 10; k++) Burst(600000 + k * 4000, 1000, -26),
      for (var k = 0; k < 8; k++) Burst(2400000 + k * 5000, 1400, -22),
      const Burst(3300000, 2000, -14),
    ];
    nextStart = now0 - 3 * 3600000;
    nextPermission = MicPermission.denied;
    final aStart = nextStart;

    // F1 briefing
    await tapText(startLabel, wait: 1500);
    check(shows(tr(zh: '睡前三件事', en: 'Three things before you sleep', zht: '睡前三件事', ja: '寝る前の3つのこと', ko: '잠들기 전 세 가지', de: 'Drei Dinge vor dem Schlafen', fr: 'Trois choses avant de dormir', es: 'Tres cosas antes de dormir', pt: 'Três coisas antes de dormir', it: 'Tre cose prima di dormire')), 'F1 first start shows the bedtime briefing');
    check(shows(tr(zh: '可以锁屏', en: 'You can lock the screen', zht: '可以鎖定螢幕', ja: '画面をロックしてOK', ko: '화면을 잠가도 됩니다', de: 'Du kannst sperren', fr: 'Vous pouvez verrouiller', es: 'Puedes bloquear la pantalla', pt: 'Pode bloquear a tela', it: 'Puoi bloccare lo schermo')), 'F1 briefing on iOS says the screen may lock (background audio mode)');
    await shot('e2e-01-briefing');
    await tapText(tr(zh: '知道了,开始记录', en: 'Got it, start recording', zht: '知道了，開始記錄', ja: 'OK、記録を開始', ko: '확인, 기록 시작', de: 'Verstanden, los geht’s', fr: 'Compris, c’est parti', es: 'Entendido, empezar', pt: 'Entendi, começar', it: 'Ok, inizia'), wait: 1500);
    check(store.briefingSeen, 'F1 briefing is remembered');

    // F2 denied -> grant
    check(showsPart(tr(zh: '需要麦克风权限才能记录鼾声', en: 'Microphone access is needed to record snoring', zht: '需要麥克風權限才能記錄鼾聲', ja: 'いびきを記録するにはマイクへのアクセスが必要です', ko: '코골이를 기록하려면 마이크 접근 권한이 필요합니다', de: 'Zum Aufzeichnen des Schnarchens wird Mikrofonzugriff benötigt', fr: 'L’accès au micro est nécessaire pour enregistrer les ronflements', es: 'Se necesita acceso al micrófono para registrar los ronquidos', pt: 'É preciso acesso ao microfone para registrar os roncos', it: 'Serve l’accesso al microfono per registrare il russare')), 'F2 denied microphone shows a visible explanation');
    await shot('e2e-02-mic-denied');
    live!.permission = MicPermission.granted;
    await tapText(tr(zh: '重新授权', en: 'Grant access', zht: '重新授權', ja: 'アクセスを許可', ko: '권한 허용', de: 'Zugriff erlauben', fr: 'Autoriser', es: 'Permitir acceso', pt: 'Permitir acesso', it: 'Consenti accesso'), wait: 1500);
    final a = live!;
    check(a.running, 'F2 Grant access after a denial starts the night');

    // F3 live screen
    await feed(a, 0, gapAtMs, nightA);
    await settle(t, 1200);
    await wake();
    check(shows(tr(zh: '正在这台手机上收音', en: 'Listening on this phone', zht: '正在這支手機上收音', ja: 'この端末で収音中', ko: '이 휴대폰으로 듣는 중', de: 'Hört auf diesem Telefon zu', fr: 'Écoute sur ce téléphone', es: 'Escuchando en este teléfono', pt: 'Ouvindo neste celular', it: 'In ascolto su questo telefono')), 'F3 live status says listening');
    check(shows('00:30:00'), 'F3 elapsed clock reads 00:30:00 after 30 min of audio');
    check(a.eventCount == 10, 'F6 10 events after the first cluster; click and faint sound ignored (got ${a.eventCount})');
    check(showsPart(tr(zh: '目前 10 次鼾声', en: '10 snore events so far', zht: '目前 10 次鼾聲', ja: 'いびき 10 回', ko: '지금까지 코골이 10회', de: 'bisher 10 Schnarchereignisse', fr: '10 ronflements jusqu’ici', es: '10 ronquidos hasta ahora', pt: '10 roncos até agora', it: 'finora 10 episodi di russamento')), 'F3 live counter shows 10 events');
    check(showsPart(tr(zh: '可以锁屏,记录会在后台继续', en: 'You can lock your phone; recording continues in the background', zht: '可以鎖定螢幕，記錄會在背景繼續', ja: '画面をロックしても、記録はバックグラウンドで続きます', ko: '화면을 잠가도 기록은 백그라운드에서 계속됩니다', de: 'Du kannst es sperren; die Aufzeichnung läuft im Hintergrund weiter', fr: 'Vous pouvez le verrouiller\u00A0; l’enregistrement continue en arrière-plan', es: 'Puedes bloquearlo; el registro continúa en segundo plano', pt: 'Você pode bloqueá-lo; o registro continua em segundo plano', it: 'Puoi bloccarlo; la registrazione continua in background')), 'F3 iOS hint: locking is fine');
    await shot('e2e-03-live');

    // F4 back gesture asks; Keep recording keeps going
    await t.binding.handlePopRoute();
    await settle(t, 1200);
    check(shows(tr(zh: '结束今晚的记录?', en: 'End tonight’s recording?', zht: '結束今晚的記錄？', ja: '今夜の記録を終了しますか？', ko: '오늘 밤 기록을 끝낼까요?', de: 'Heutige Aufzeichnung beenden?', fr: 'Terminer l’enregistrement de cette nuit\u00A0?', es: '¿Terminar el registro de esta noche?', pt: 'Encerrar o registro desta noite?', it: 'Terminare la registrazione di stanotte?')), 'F4 back gesture asks before ending the night');
    await shot('e2e-04-stop-confirm');
    await tapText(tr(zh: '继续记录', en: 'Keep recording', zht: '繼續記錄', ja: '記録を続ける', ko: '계속 기록', de: 'Weiter aufzeichnen', fr: 'Continuer', es: 'Seguir registrando', pt: 'Continuar registrando', it: 'Continua a registrare'));
    check(a.running && !store.sessions.any((s) => s.id == 'night-$aStart'), 'F4 Keep recording: still recording, nothing saved');

    // F5 interruption
    a.wall += gapMs;
    await settle(t, 1800);
    await wake();
    check(a.stalled, 'F5 watchdog notices the silent microphone');
    check(shows(tr(zh: '麦克风被打断,正在恢复…', en: 'Microphone interrupted, resuming…', zht: '麥克風被中斷，正在恢復…', ja: 'マイクが中断されました。再開しています…', ko: '마이크가 중단되었습니다. 다시 시작하는 중…', de: 'Mikrofon unterbrochen, wird fortgesetzt …', fr: 'Micro interrompu, reprise en cours…', es: 'Micrófono interrumpido, reanudando…', pt: 'Microfone interrompido, retomando…', it: 'Microfono interrotto, ripresa in corso…')), 'F5 live screen warns about the interruption');
    check(shows('00:45:00'), 'F5 elapsed clock keeps running through the gap (00:45:00)');
    await shot('e2e-05-interrupted');
    await feed(a, gapAtMs, endAMs, nightA);
    await settle(t, 1200);
    check(!a.stalled, 'F5 audio back: warning cleared');

    // Stop
    await wake();
    clearSnacks();
    await settle(t, 500);
    await tapText(stopLabel, wait: 1200);
    check(showsPart(tr(zh: '1 小时 26 分', en: '1 h 26 min', zht: '1 小時 26 分', ja: '1時間26分', ko: '1시간 26분', de: '1 Std. 26 Min.', fr: '1 h 26 min', es: '1 h 26 min', pt: '1 h 26 min', it: '1 h 26 min')), 'F4 stop sheet states the time so far (1 h 26 min)');
    await tapText(stopLabel, last: true, wait: 2500);
    final sa = store.sessions.where((s) => s.id == 'night-$aStart').firstOrNull;
    check(sa != null, 'F10 night A saved');
    if (sa != null) {
      // Independent expectations from the timeline above.
      const listenedTruth = endAMs; // 71.25 min of audio actually heard
      const wallTruth = endAMs + gapMs;
      final snoreMsTruth = expectedA.fold<int>(0, (n, b) => n + b.durMs);
      final indexTruth = expectedA.length / (listenedTruth / 3600000);
      final pctTruth = snoreMsTruth / listenedTruth * 100;
      final scoreTruth = (pctTruth * 2 + math.min(indexTruth, 60) * 0.5).clamp(0, 100).round();
      int stamp(Burst b) => aStart + b.startMs + (b.startMs >= gapAtMs ? gapMs : 0);
      check(sa.events.length == expectedA.length, 'F6 detected ${sa.events.length} events, timeline has ${expectedA.length}');
      var timesOk = true, lensOk = true, peaksOk = true;
      for (var i = 0; i < math.min(sa.events.length, expectedA.length); i++) {
        final e = sa.events[i], x = expectedA[i];
        if ((e.startMs - stamp(x)).abs() > chunkMs) timesOk = false;
        if (e.durationMs != x.durMs) lensOk = false;
        if ((e.peakDb - withRoom(x.db)).abs() > 0.1) peaksOk = false;
        if (!timesOk || !lensOk || !peaksOk) {
          debugPrint('  event $i: start +${e.startMs - aStart} ms (want +${stamp(x) - aStart}), ${e.durationMs} ms (want ${x.durMs}), ${e.peakDb.toStringAsFixed(2)} dBFS (want ${withRoom(x.db).toStringAsFixed(2)})');
          break;
        }
      }
      check(timesOk, 'F6 every event starts where the timeline put it (±100 ms)');
      check(lensOk, 'F6 every event length equals the burst length (1.0 / 1.4 / 2.0 s)');
      check(peaksOk, 'F6 every peak equals the burst level (±0.1 dB)');
      check(sa.durationMs == wallTruth, 'F7 night window ${sa.durationMs} ms = $wallTruth ms');
      check((sa.interruptedMs - gapMs).abs() <= chunkMs, 'F5 interrupted time ${sa.interruptedMs} ms ≈ 15 min');
      check((sa.listenedMs - listenedTruth).abs() <= chunkMs, 'F7 time listened ${sa.listenedMs} ms ≈ $listenedTruth ms');
      check(sa.totalSnoreMs == snoreMsTruth, 'F7 time snoring ${sa.totalSnoreMs} ms = $snoreMsTruth ms');
      check(sa.score == scoreTruth, 'F7 score ${sa.score} = $scoreTruth');
      check(sa.sensitivity == 0.5 && !sa.endedEarly, 'F9 night A stored at Medium, not ended early');
      await scrollTo(find.text(tr(zh: '实际收音时长', en: 'Time listened', zht: '實際收音時長', ja: '収音時間', ko: '측정 시간', de: 'Erfasste Zeit', fr: 'Durée d’écoute', es: 'Tiempo de escucha', pt: 'Tempo de escuta', it: 'Tempo di ascolto')));
      check(shows(hm(listenedTruth)), 'F7 report shows time listened ${hm(listenedTruth)}');
      check(shows(tr(zh: '19 / 每小时 ${dec(indexTruth)}', en: '19 / ${dec(indexTruth)} per h', zht: '19 / 每小時 ${dec(indexTruth)}', ja: '19 / 1時間あたり ${dec(indexTruth)}', ko: '19 / 시간당 ${dec(indexTruth)}', de: '19 / ${dec(indexTruth)} pro Std.', fr: '19 / ${dec(indexTruth)} par h', es: '19 / ${dec(indexTruth)} por h', pt: '19 / ${dec(indexTruth)} por h', it: '19 / ${dec(indexTruth)} all’ora')),
          'F7 report shows 19 events / ${indexTruth.toStringAsFixed(1)} per hour');
      check(shows('${hm(snoreMsTruth)} · ${pct(pctTruth, 1)}'), 'F7 report shows time snoring ${hm(snoreMsTruth)} · ${pctTruth.toStringAsFixed(1)}%');
      final loudStamp = stamp(expectedA.last);
      check(shows('${clock(loudStamp)} · ${dbfs(withRoom(-14))}') || shows('${clock(loudStamp + chunkMs)} · ${dbfs(withRoom(-14))}'),
          'F7 report shows loudest moment ${clock(loudStamp)} · ${dbfs(withRoom(-14))}');
      check(shows('$scoreTruth') && shows(bandWord(sa.band)), 'F7 score ring $scoreTruth with band ${bandWord(sa.band)}');
      check(showsPart(tr(zh: '有 ${hm(sa.interruptedMs)} 麦克风没有收到声音', en: 'The microphone heard nothing for ${hm(sa.interruptedMs)}', zht: '有 ${hm(sa.interruptedMs)} 麥克風沒有收到聲音', ja: '${hm(sa.interruptedMs)} の間、マイクに音が入りませんでした', ko: '${hm(sa.interruptedMs)} 동안 마이크에 소리가 들어오지 않았습니다', de: '${hm(sa.interruptedMs)} lang hat das Mikrofon nichts gehört', fr: 'Le micro n’a rien entendu pendant ${hm(sa.interruptedMs)}', es: 'El micrófono no oyó nada durante ${hm(sa.interruptedMs)}', pt: 'O microfone não ouviu nada por ${hm(sa.interruptedMs)}', it: 'Il microfono non ha sentito nulla per ${hm(sa.interruptedMs)}')),
          'F7 report states the 15 min gap');
      await shot('e2e-06-report-A-top');
      await scrollTo(find.textContaining(tr(zh: '19 次中 18 次成节律', en: '18 of 19 in rhythm', zht: '19 次中 18 次成節律', ja: '19回中18回が規則的', ko: '19회 중 18회 규칙적', de: '18 von 19 im Rhythmus', fr: '18 sur 19 en rythme', es: '18 de 19 con ritmo', pt: '18 de 19 em ritmo', it: '18 su 19 ritmici')));
      check(showsPart(tr(zh: '19 次中 18 次成节律', en: '18 of 19 in rhythm', zht: '19 次中 18 次成節律', ja: '19回中18回が規則的', ko: '19회 중 18회 규칙적', de: '18 von 19 im Rhythmus', fr: '18 sur 19 en rythme', es: '18 de 19 con ritmo', pt: '18 de 19 em ritmo', it: '18 su 19 ritmici')), 'F7 rhythm note: 18 of 19 rhythmic (lone loudest burst is not)');
      await scrollTo(find.text(tr(zh: '删除这一晚', en: 'Delete this night', zht: '刪除這一晚', ja: 'この夜を削除', ko: '이 밤 삭제', de: 'Diese Nacht löschen', fr: 'Supprimer cette nuit', es: 'Eliminar esta noche', pt: 'Excluir esta noite', it: 'Elimina questa notte')));
      final lines = find.byType(EventLine);
      final firstLine = lines.evaluate().isEmpty ? null : (lines.first.evaluate().single.widget as EventLine).event;
      check(lines.evaluate().length == 3 && firstLine != null && (firstLine.peakDb - withRoom(-14)).abs() < 0.1,
          'F7 report lists the 3 loudest events, loudest first');
      await shot('e2e-07-report-A-bottom');
      await tapText(tr(zh: '19 次', en: '19 events', zht: '19 次', ja: '19回', ko: '19회', de: '19 Ereignisse', fr: '19 épisodes', es: '19 episodios', pt: '19 episódios', it: '19 episodi'), wait: 1500);
      final shown = find.byType(EventLine).evaluate().map((e) => (e.widget as EventLine).event.startMs).toList();
      var ordered = shown.isNotEmpty;
      for (var i = 1; i < shown.length; i++) {
        if (shown[i] < shown[i - 1]) ordered = false;
      }
      check(ordered && shown.first == sa.events.first.startMs, 'F7 events list is in time order from the first event');
      await scrollTo(find.text(eventLength(1400)));
      check(shows(eventLength(1400)) && eventLength(1400) != eventLength(1000), 'F7 a 1.4 s event reads ${eventLength(1400)}, not the same as 1.0 s (${eventLength(1000)})');
      check(shows(tr(zh: '按时间排序 · 峰值为设备相对 dBFS', en: 'In time order · peaks are device-relative dBFS', zht: '依時間排序 · 峰值為裝置相對 dBFS', ja: '時刻順 · ピークは端末相対の dBFS', ko: '시간순 · 최댓값은 기기 기준 dBFS', de: 'Zeitlich sortiert · Spitzen sind gerätebezogene dBFS', fr: 'Par ordre chronologique · pics en dBFS relatifs à l’appareil', es: 'En orden cronológico · picos en dBFS relativos al dispositivo', pt: 'Em ordem cronológica · picos em dBFS relativos ao aparelho', it: 'In ordine di tempo · picchi in dBFS relativi al dispositivo')), 'F7 events list explains dBFS is device-relative');
      await shot('e2e-08-events-list');
      await back();

      // Disk
      final da = await diskNight('night-$aStart');
      check(da != null && (da['events'] as List).length == 19 && da['interruptedMs'] == sa.interruptedMs,
          'F10 night A is on disk with 19 events and its gap');
      // F20 rating
      final rv = await disk('review.json');
      check(reviewAsks == 1 && rv['count'] == 0, 'F20 a 71-min night counts and the 3rd night asks for a rating (asks $reviewAsks, count ${rv['count']})');

      // F14 share image: defaults hide the date
      final shareLabel = tr(zh: '分享报告', en: 'Share report', zht: '分享報告', ja: 'レポートを共有', ko: '리포트 공유', de: 'Bericht teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi');
      await tapText(shareLabel, last: true, wait: 1500);
      final card = find.byType(ShareCard);
      check(card.evaluate().isNotEmpty, 'F14 share sheet shows the card preview');
      check(find.descendant(of: card, matching: find.text(windowLine(sa))).evaluate().isEmpty &&
              find.descendant(of: card, matching: find.text(tr(zh: '一夜的样子', en: 'One night’s pattern', zht: '一夜的樣子', ja: 'ひと晩のパターン', ko: '하룻밤의 패턴', de: 'Muster einer Nacht', fr: 'Le profil d’une nuit', es: 'El patrón de una noche', pt: 'O padrão de uma noite', it: 'L’andamento di una notte'))).evaluate().isNotEmpty,
          'F14 date and times hidden by default');
      check(find.descendant(of: card, matching: find.text(tr(zh: '19 次事件', en: '19 events', zht: '19 次事件', ja: '19回', ko: '19회', de: '19 Ereignisse', fr: '19 épisodes', es: '19 episodios', pt: '19 episódios', it: '19 episodi'))).evaluate().isNotEmpty &&
              find.descendant(of: card, matching: find.text('$scoreTruth')).evaluate().isNotEmpty,
          'F14 card shows score and event count by default');
      await shot('e2e-09-share-sheet');
      final before = shared.length;
      await tapText(tr(zh: '分享图片', en: 'Share image', zht: '分享圖片', ja: '画像を共有', ko: '이미지 공유', de: 'Bild teilen', fr: 'Partager l’image', es: 'Compartir imagen', pt: 'Compartilhar imagem', it: 'Condividi immagine'), wait: 2500);
      Future<(int, int, int)?> png(ShareParams p) async {
        final path = p.files?.firstOrNull?.path;
        if (path == null) return null;
        final bytes = await File(path).readAsBytes();
        final frame = await (await ui.instantiateImageCodec(bytes)).getNextFrame();
        return (frame.image.width, frame.image.height, bytes.length);
      }

      final img1 = shared.length > before ? await png(shared.last) : null;
      check(img1 != null && img1.$1 == 1080 && img1.$2 == 1350, 'F14 shared image is a 1080x1350 PNG (${img1?.$1}x${img1?.$2})');
      await tapText(shareLabel, last: true, wait: 1500);
      await tapText(tr(zh: '显示日期和时间', en: 'Show date and times', zht: '顯示日期和時間', ja: '日付と時刻を表示', ko: '날짜와 시간 표시', de: 'Datum und Uhrzeit zeigen', fr: 'Afficher date et heures', es: 'Mostrar fecha y horas', pt: 'Mostrar data e horários', it: 'Mostra data e orari'), wait: 800);
      await tapText(tr(zh: '显示评分', en: 'Show score', zht: '顯示評分', ja: 'スコアを表示', ko: '점수 표시', de: 'Wert zeigen', fr: 'Afficher le score', es: 'Mostrar puntuación', pt: 'Mostrar pontuação', it: 'Mostra punteggio'), wait: 800);
      final card2 = find.byType(ShareCard);
      check(find.descendant(of: card2, matching: find.text(windowLine(sa))).evaluate().isNotEmpty, 'F14 toggle on: card shows date and times');
      check(find.descendant(of: card2, matching: find.text('$scoreTruth')).evaluate().isEmpty, 'F14 toggle off: score left out of the card');
      await shot('e2e-10-share-sheet-date-on');
      final before2 = shared.length;
      await tapText(tr(zh: '分享图片', en: 'Share image', zht: '分享圖片', ja: '画像を共有', ko: '이미지 공유', de: 'Bild teilen', fr: 'Partager l’image', es: 'Compartir imagen', pt: 'Compartilhar imagem', it: 'Condividi immagine'), wait: 2500);
      final img2 = shared.length > before2 ? await png(shared.last) : null;
      check(img2 != null && img2.$1 == 1080 && img2.$2 == 1350, 'F14 second image also 1080x1350');

      // F15 CSV as free -> paywall
      final sharedBeforeCsv = shared.length;
      await tapText(tr(zh: '导出 CSV', en: 'Export CSV', zht: '匯出 CSV', ja: 'CSV 書き出し', ko: 'CSV 내보내기', de: 'CSV-Export', fr: 'Exporter CSV', es: 'Exportar CSV', pt: 'Exportar CSV', it: 'Esporta CSV'), wait: 1500);
      check(shows(tr(zh: 'CSV 导出是 Pro 功能。', en: 'CSV export is part of Pro.', zht: 'CSV 匯出是 Pro 功能。', ja: 'CSV 書き出しは Pro の機能です。', ko: 'CSV 내보내기는 Pro 기능입니다.', de: 'Der CSV-Export gehört zu Pro.', fr: 'L’export CSV fait partie de Pro.', es: 'La exportación CSV es parte de Pro.', pt: 'A exportação CSV faz parte do Pro.', it: 'L’esportazione CSV fa parte di Pro.')), 'F15 free CSV export opens the paywall with the reason');
      check(shared.length == sharedBeforeCsv, 'F15 free: no CSV leaves the app');
      // F18 paywall
      check(shows(tr(zh: '保留不止三晚', en: 'Keep more than three nights', zht: '保留不只三晚', ja: '3夜より前も残す', ko: '3일 넘게 보관', de: 'Mehr als drei Nächte behalten', fr: 'Gardez plus de trois nuits', es: 'Guarda más de tres noches', pt: 'Guarde mais de três noites', it: 'Conserva più di tre notti')) &&
              shows(tr(zh: '看清每晚的变化', en: 'See changes across nights', zht: '看清每晚的變化', ja: '夜ごとの変化を見る', ko: '밤별 변화 보기', de: 'Veränderungen sehen', fr: 'Voyez l’évolution', es: 'Ve los cambios entre noches', pt: 'Veja a mudança entre noites', it: 'Vedi i cambiamenti')) &&
              shows(tr(zh: '导出你的记录', en: 'Export your records', zht: '匯出你的記錄', ja: '記録を書き出す', ko: '기록 내보내기', de: 'Daten exportieren', fr: 'Exportez vos données', es: 'Exporta tus registros', pt: 'Exporte seus registros', it: 'Esporta i tuoi dati')),
          'F18 paywall lists the three Pro benefits');
      final priceText = find.descendant(of: find.byType(ProPriceText), matching: find.byType(Text));
      final price = priceText.evaluate().isEmpty ? '' : ((priceText.evaluate().first.widget as Text).data ?? '');
      check(RegExp(r'\d').hasMatch(price), 'F18 paywall shows a price ("$price")');
      check(shows(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Pago único', pt: 'Compra única', it: 'Acquisto unico')) && shows(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento')), 'F18 one-time, not a subscription');
      await shot('e2e-11-paywall-csv');
      final storeMsgs = [
        tr(zh: '应用商店不可用(请确认已登录 App Store)', en: 'Store unavailable (make sure you are signed in to the App Store)', zht: 'App Store 無法使用（請確認已登入 App Store）', ja: 'ストアを利用できません（App Store にサインインしているか確認してください）', ko: '스토어를 사용할 수 없습니다(App Store에 로그인되어 있는지 확인하세요)', de: 'Store nicht verfügbar (prüfe, ob du im App Store angemeldet bist)', fr: 'Store indisponible (vérifiez que vous êtes connecté à l’App Store)', es: 'Tienda no disponible (comprueba que has iniciado sesión en el App Store)', pt: 'Loja indisponível (verifique se você está conectado à App Store)', it: 'Store non disponibile (verifica di aver effettuato l’accesso all’App Store)'),
        tr(zh: '商品暂不可用,请稍后重试', en: 'Product not available yet, please try again later', zht: '商品暫時無法使用，請稍後再試', ja: 'この商品はまだ利用できません。しばらくしてからお試しください', ko: '아직 상품을 사용할 수 없습니다. 잠시 후 다시 시도하세요', de: 'Produkt noch nicht verfügbar, bitte später erneut versuchen', fr: 'Produit pas encore disponible, réessayez plus tard', es: 'El producto aún no está disponible; inténtalo más tarde', pt: 'Produto ainda indisponível. Tente novamente mais tarde', it: 'Prodotto non ancora disponibile, riprova più tardi'),
        tr(zh: '购买失败,请稍后重试', en: 'Purchase failed, please try again', zht: '購買失敗，請稍後再試', ja: '購入できませんでした。もう一度お試しください', ko: '구매하지 못했습니다. 다시 시도하세요', de: 'Kauf fehlgeschlagen, bitte erneut versuchen', fr: 'Échec de l’achat, veuillez réessayer', es: 'No se pudo completar la compra; inténtalo de nuevo', pt: 'Falha na compra. Tente novamente', it: 'Acquisto non riuscito, riprova'),
        tr(zh: '正在查找已购记录…', en: 'Looking for past purchases…', zht: '正在尋找購買記錄…', ja: '過去の購入を確認しています…', ko: '이전 구매 내역을 찾는 중…', de: 'Suche nach früheren Käufen …', fr: 'Recherche des achats précédents…', es: 'Buscando compras anteriores…', pt: 'Procurando compras anteriores…', it: 'Ricerca degli acquisti precedenti…'),
        tr(zh: '这个商店账号下没有找到可恢复的购买', en: 'No previous purchase was found for this store account', zht: '這個商店帳號下找不到可恢復的購買', ja: 'このストアアカウントには復元できる購入がありません', ko: '이 스토어 계정에서 복원할 구매를 찾지 못했습니다', de: 'Für dieses Store-Konto wurde kein früherer Kauf gefunden', fr: 'Aucun achat précédent trouvé pour ce compte', es: 'No se encontró ninguna compra anterior en esta cuenta', pt: 'Nenhuma compra anterior encontrada nesta conta', it: 'Nessun acquisto precedente trovato per questo account'),
        tr(zh: '恢复购买失败', en: 'Could not restore purchases', zht: '無法恢復購買', ja: '購入を復元できませんでした', ko: '구매를 복원하지 못했습니다', de: 'Käufe konnten nicht wiederhergestellt werden', fr: 'Impossible de restaurer les achats', es: 'No se pudieron restaurar las compras', pt: 'Não foi possível restaurar as compras', it: 'Impossibile ripristinare gli acquisti'),
      ];
      bool storeAnswered() => storeMsgs.any(shows);
      await tapText(tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'), wait: 300);
      check(await waitFor(storeAnswered) && !store.pro, 'F18 Unlock Pro gives a visible answer on a device without the product (no silent tap)');
      await shot('e2e-12-paywall-unlock-answer');
      clearSnacks();
      await settle(t, 600);
      await tapText(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'), wait: 300);
      check(await waitFor(storeAnswered), 'F18 Restore purchases gives a visible answer');
      await waitRestoreDone();
      clearSnacks();
      await settle(t, 600);
      await tapText(tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), wait: 1200);
      check(showsPart(tr(en: 'The developer does not collect personal data from this app', zh: '开发者不会从本应用收集个人数据', zht: '開發者不會從本 App 收集個人資料', ja: '開発元はこのアプリから個人データを収集しません', ko: '개발자는 이 앱에서 개인정보를 수집하지 않습니다', de: 'Der Entwickler erhebt über diese App keine personenbezogenen Daten', fr: 'Le développeur ne collecte aucune donnée personnelle via cette app', es: 'El desarrollador no recopila datos personales a través de esta app', pt: 'O desenvolvedor não coleta dados pessoais por meio deste app', it: 'Lo sviluppatore non raccoglie dati personali tramite questa app')), 'F18 privacy policy opens');
      await back();
      await tapText(tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Termini d’uso'), wait: 1200);
      check(showsPart('EULA') && showsPart(tr(zh: '不是医疗诊断', en: 'not a medical diagnosis', zht: '也不是醫療診斷', ja: '医療診断でもありません', ko: '의료 진단도 아닙니다', de: 'keine medizinische Diagnose', fr: 'ne constituent pas un diagnostic médical', es: 'ni un diagnóstico médico', pt: 'nem um diagnóstico médico', it: 'né una diagnosi medica')), 'F18 terms open (EULA, not a medical diagnosis)');
      await shot('e2e-13-terms');
      await back();
      await tapFinder(find.byIcon(Icons.close), 'paywall close');
      check(!shows(tr(zh: 'CSV 导出是 Pro 功能。', en: 'CSV export is part of Pro.', zht: 'CSV 匯出是 Pro 功能。', ja: 'CSV 書き出しは Pro の機能です。', ko: 'CSV 내보내기는 Pro 기능입니다.', de: 'Der CSV-Export gehört zu Pro.', fr: 'L’export CSV fait partie de Pro.', es: 'La exportación CSV es parte de Pro.', pt: 'A exportação CSV faz parte do Pro.', it: 'L’esportazione CSV fa parte di Pro.')), 'F18 paywall closes');
      await back();
    }

    // F11 home
    check(shows(tr(zh: '昨晚', en: 'Last night', zht: '昨晚', ja: '昨夜', ko: '지난밤', de: 'Letzte Nacht', fr: 'Dernière nuit', es: 'Última noche', pt: 'Última noite', it: 'Ultima notte')), 'F11 home shows the last-night card');
    if (sa != null) {
      check(shows(tr(zh: '19 次 · ${hm(sa.listenedMs)}', en: '19 events · ${hm(sa.listenedMs)}', zht: '${eventsWord(19)} · ${hm(sa.listenedMs)}', ja: '${eventsWord(19)} · ${hm(sa.listenedMs)}', ko: '${eventsWord(19)} · ${hm(sa.listenedMs)}', de: '${eventsWord(19)} · ${hm(sa.listenedMs)}', fr: '${eventsWord(19)} · ${hm(sa.listenedMs)}', es: '${eventsWord(19)} · ${hm(sa.listenedMs)}', pt: '${eventsWord(19)} · ${hm(sa.listenedMs)}', it: '${eventsWord(19)} · ${hm(sa.listenedMs)}')), 'F11 last-night card: 19 events · ${hm(sa.listenedMs)}');
    }
    check(shows(tr(zh: '免费版显示最近 3 晚。不保存任何音频。', en: 'Free shows 3 nights. No audio is kept.', zht: '免費版顯示最近 3 晚。不儲存任何音訊。', ja: '無料版では直近3夜を表示します。音声は保存しません。', ko: '무료 버전은 최근 3일을 보여 줍니다. 오디오는 저장하지 않습니다.', de: 'Gratisversion: letzte 3 Nächte. Es wird kein Audio gespeichert.', fr: 'Version gratuite\u00A0: 3 dernières nuits. Aucun audio n’est conservé.', es: 'Versión gratuita: últimas 3 noches. No se guarda audio.', pt: 'Versão grátis: últimas 3 noites. Nenhum áudio é salvo.', it: 'Versione gratuita: ultime 3 notti. Nessun audio viene salvato.')), 'F11 free note on home');
    await shot('e2e-14-home');

    // ===================================================== Settings
    Future<void> openSettings() async {
      await tapFinder(find.byIcon(Icons.settings_outlined), 'more');
      await tapText(tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'), last: true, wait: 1500);
    }

    await openSettings();
    check(shows('AutoSnore Pro'), 'F19 settings opens with the Pro card first');
    await shot('e2e-15-settings');
    // F19 free CSV from settings -> paywall
    await tapText(tr(zh: '导出 CSV', en: 'Export CSV', zht: '匯出 CSV', ja: 'CSV 書き出し', ko: 'CSV 내보내기', de: 'CSV-Export', fr: 'Exporter CSV', es: 'Exportar CSV', pt: 'Exportar CSV', it: 'Esporta CSV'), wait: 1500);
    check(shows(tr(zh: 'CSV 导出是 Pro 功能。', en: 'CSV export is part of Pro.', zht: 'CSV 匯出是 Pro 功能。', ja: 'CSV 書き出しは Pro の機能です。', ko: 'CSV 내보내기는 Pro 기능입니다.', de: 'Der CSV-Export gehört zu Pro.', fr: 'L’export CSV fait partie de Pro.', es: 'La exportación CSV es parte de Pro.', pt: 'A exportação CSV faz parte do Pro.', it: 'L’esportazione CSV fa parte di Pro.')), 'F17 free all-nights CSV opens the paywall');
    await tapFinder(find.byIcon(Icons.close), 'paywall close');
    // F9 sensitivity
    final slider = find.byType(Slider);
    await t.ensureVisible(slider);
    await t.drag(slider, const Offset(800, 0));
    await settle(t, 1200);
    check(store.sensitivity == 1.0, 'F9 slider to the right sets High (${store.sensitivity})');
    check(shows('${sensitivityWord(1.0)} · ${pct(100)}'), 'F9 slider label reads High · 100%');
    check((await disk('autosnore.json'))['sensitivity'] == 1.0, 'F9 sensitivity saved to disk');
    await shot('e2e-16-settings-sensitivity');
    // F21 a failed save is visible: block the temp file the atomic write uses.
    final blocker = Directory('${docs.path}/autosnore.json.tmp');
    await blocker.create();
    final fails0 = JsonFileStore.writeFailures.value;
    await t.drag(slider, const Offset(-800, 0));
    await settle(t, 1500);
    check(JsonFileStore.writeFailures.value > fails0, 'F21 the failed save is detected');
    check(showsPart(tr(zh: '无法保存到这台手机', en: 'Could not save to this phone', zht: '無法儲存到這支手機', ja: 'この端末に保存できませんでした', ko: '이 휴대폰에 저장하지 못했습니다', de: 'Konnte nicht auf diesem Telefon speichern', fr: 'Impossible d’enregistrer sur ce téléphone', es: 'No se pudo guardar en este teléfono', pt: 'Não foi possível salvar neste celular', it: 'Impossibile salvare su questo telefono')), 'F21 the user is told the save failed');
    await shot('e2e-17-save-failed');
    clearSnacks();
    await blocker.delete();
    final fails1 = JsonFileStore.writeFailures.value;
    await t.drag(slider, const Offset(800, 0));
    await settle(t, 1500);
    check(JsonFileStore.writeFailures.value == fails1 && (await disk('autosnore.json'))['sensitivity'] == 1.0, 'F21 saving works again once space is back');
    // F19 how it works / privacy / licences / about / restore
    await tapText(tr(zh: '检测原理', en: 'How detection works', zht: '偵測原理', ja: '検出のしくみ', ko: '감지 방식', de: 'So funktioniert die Erkennung', fr: 'Comment fonctionne la détection', es: 'Cómo funciona la detección', pt: 'Como funciona a detecção', it: 'Come funziona il rilevamento'), wait: 1200);
    check(showsPart(tr(zh: '不用于任何医疗诊断', en: 'not for any medical diagnosis', zht: '不用於任何醫療診斷', ja: '医療診断には使用できません', ko: '어떠한 의료 진단에도 사용할 수 없습니다', de: 'nicht für medizinische Diagnosen jeglicher Art', fr: 'pas pour un quelconque diagnostic médical', es: 'no sirve para ningún diagnóstico médico', pt: 'não serve para nenhum diagnóstico médico', it: 'non per alcuna diagnosi medica')) && showsPart(tr(zh: '不保存任何音频', en: 'no audio is ever saved', zht: '不會儲存任何音訊', ja: '音声は一切保存しません', ko: '오디오는 절대 저장하지 않습니다', de: 'es wird nie Audio gespeichert', fr: 'aucun audio n’est jamais conservé', es: 'nunca se guarda audio', pt: 'nenhum áudio é salvo', it: 'nessun audio viene mai salvato')),
        'F19 how detection works: no audio saved, not a diagnosis');
    await shot('e2e-18-how-it-works');
    await back();
    await tapText(tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), wait: 1200);
    check(showsPart(tr(en: 'The developer does not collect personal data from this app', zh: '开发者不会从本应用收集个人数据', zht: '開發者不會從本 App 收集個人資料', ja: '開発元はこのアプリから個人データを収集しません', ko: '개발자는 이 앱에서 개인정보를 수집하지 않습니다', de: 'Der Entwickler erhebt über diese App keine personenbezogenen Daten', fr: 'Le développeur ne collecte aucune donnée personnelle via cette app', es: 'El desarrollador no recopila datos personales a través de esta app', pt: 'O desenvolvedor não coleta dados pessoais por meio deste app', it: 'Lo sviluppatore non raccoglie dati personali tramite questa app')), 'F19 privacy policy page');
    check(find.byKey(const ValueKey('privacy-online')).evaluate().isNotEmpty, 'F19 official privacy link is available');
    await back();
    await tapText(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'), wait: 300);
    final restoreMsgs = [
      tr(zh: '应用商店不可用(请确认已登录 App Store)', en: 'Store unavailable (make sure you are signed in to the App Store)', zht: 'App Store 無法使用（請確認已登入 App Store）', ja: 'ストアを利用できません（App Store にサインインしているか確認してください）', ko: '스토어를 사용할 수 없습니다(App Store에 로그인되어 있는지 확인하세요)', de: 'Store nicht verfügbar (prüfe, ob du im App Store angemeldet bist)', fr: 'Store indisponible (vérifiez que vous êtes connecté à l’App Store)', es: 'Tienda no disponible (comprueba que has iniciado sesión en el App Store)', pt: 'Loja indisponível (verifique se você está conectado à App Store)', it: 'Store non disponibile (verifica di aver effettuato l’accesso all’App Store)'),
      tr(zh: '正在查找已购记录…', en: 'Looking for past purchases…', zht: '正在尋找購買記錄…', ja: '過去の購入を確認しています…', ko: '이전 구매 내역을 찾는 중…', de: 'Suche nach früheren Käufen …', fr: 'Recherche des achats précédents…', es: 'Buscando compras anteriores…', pt: 'Procurando compras anteriores…', it: 'Ricerca degli acquisti precedenti…'),
      tr(zh: '恢复购买失败', en: 'Could not restore purchases', zht: '無法恢復購買', ja: '購入を復元できませんでした', ko: '구매를 복원하지 못했습니다', de: 'Käufe konnten nicht wiederhergestellt werden', fr: 'Impossible de restaurer les achats', es: 'No se pudieron restaurar las compras', pt: 'Não foi possível restaurar as compras', it: 'Impossibile ripristinare gli acquisti'),
    ];
    check(await waitFor(() => restoreMsgs.any(shows)), 'F19 restore in settings answers visibly');
    await waitRestoreDone();
    clearSnacks();
    await settle(t, 600);
    await tapText(tr(zh: '开源许可', en: 'Open-source licences', zht: '開放原始碼授權', ja: 'オープンソースライセンス', ko: '오픈 소스 라이선스', de: 'Open-Source-Lizenzen', fr: 'Licences open source', es: 'Licencias de código abierto', pt: 'Licenças de código aberto', it: 'Licenze open source'), wait: 2000);
    await scrollTo(find.text('Lexend (font)'));
    check(shows('Lexend (font)'), 'F19 licences list the bundled Lexend font');
    await shot('e2e-19-licences');
    await t.binding.handlePopRoute();
    await settle(t, 1000);
    await tapText(tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'), wait: 1200);
    check(showsPart(tr(zh: '不用于医疗诊断', en: 'not for medical diagnosis', zht: '不用於醫療診斷', ja: '医療診断には使用できません', ko: '의료 진단용이 아닙니다', de: 'nicht für medizinische Diagnosen', fr: 'pas pour un diagnostic médical', es: 'no para diagnóstico médico', pt: 'não para diagnóstico médico', it: 'non per diagnosi mediche')), 'F19 about page');
    await back();
    // F19 language: switch, immediate, persisted, and back
    // Any language other than English switches to English; English
    // switches to Simplified Chinese. Each language is listed in itself.
    final otherCode = lang == 'en' ? 'zh' : 'en';
    await tapText(tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'), wait: 1200);
    await shot('e2e-20-language-sheet');
    check(AppLanguage.choices.length == 10 && AppLanguage.choices.every((c) => find.text(AppLanguage.label(c)).evaluate().isNotEmpty),
        'F19 the language list offers all 10 languages, each named in itself');
    await tapText(AppLanguage.label(otherCode), last: true, wait: 2500);
    check(AppLanguage.override.value == otherCode && shows(otherCode == 'zh' ? '开始记录今晚' : 'Start night recording'),
        'F19 language switches at once (home now in ${otherCode == 'zh' ? 'Chinese' : 'English'})');
    check((await disk('language.json'))['code'] == otherCode, 'F19 language choice saved');
    await shot('e2e-21-other-language');
    await openSettings();
    await tapText(tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'), wait: 1200);
    await tapText(AppLanguage.label(lang), last: true, wait: 2500);
    check(AppLanguage.override.value == lang && shows(startLabel), 'F19 language switched back');
    // A late store answer (restore above) may still be on screen; it would
    // cover the night screen's Stop button.
    await settle(t, 1500);
    clearSnacks();
    await settle(t, 600);

    // ===================================================== Night B (20 min, High)
    nextStart = now0 - 2 * 3600000;
    nextPermission = MicPermission.granted;
    final bStart = nextStart;
    await tapText(startLabel, wait: 1500);
    final b = live!;
    await feed(b, 0, 1200000, const [Burst(600000, 1000, -49)]);
    await settle(t, 1000);
    await wake();
    clearSnacks();
    await settle(t, 500);
    await tapText(stopLabel, wait: 1200);
    check(showsPart(tr(zh: '目前只记录了 20 分钟', en: 'Only 20 min recorded so far', zht: '目前只記錄了 20 分鐘', ja: 'まだ 20分 しか記録していません', ko: '지금까지 20분만 기록했습니다', de: 'Bisher erst 20 Min. aufgezeichnet', fr: 'Seulement 20 min enregistrées pour l’instant', es: 'Solo se han registrado 20 min hasta ahora', pt: 'Apenas 20 min registrados até agora', it: 'Finora solo 20 min registrati')), 'F4 short night: stop sheet warns 20 min');
    await tapText(stopLabel, last: true, wait: 2500);
    final sb = store.sessions.where((s) => s.id == 'night-$bStart').firstOrNull;
    check(sb != null && sb.sensitivity == 1.0, 'F9 night B stored with High sensitivity');
    check(sb != null && sb.events.length == 1 && sb.events.first.startMs == bStart + 600000 && sb.events.first.durationMs == 1000,
        'F9 at High the faint -49 dBFS sound counts (1 event at +10:00, 1.0 s)');
    check(shows(tr(zh: '1 次', en: '1 event', zht: '1 次', ja: '1回', ko: '1회', de: '1 Ereignis', fr: '1 épisode', es: '1 episodio', pt: '1 episódio', it: '1 episodio')) && !shows('1 events'), 'F7 one event reads "1 event" on the report');
    final rvB = await disk('review.json');
    check(reviewAsks == 1 && rvB['count'] == 0, 'F20 a 20-min night does not count toward the rating prompt');
    await shot('e2e-22-report-B');
    await back();

    // ===================================================== Night C (3 min, quiet)
    nextStart = now0 - 80 * 60000;
    final cStart = nextStart;
    await tapText(startLabel, wait: 1500);
    final c = live!;
    await feed(c, 0, 180000, const []);
    await settle(t, 1000);
    await wake();
    clearSnacks();
    await settle(t, 500);
    await tapText(stopLabel, wait: 1200);
    await tapText(stopLabel, last: true, wait: 2500);
    final sc = store.sessions.where((s) => s.id == 'night-$cStart').firstOrNull;
    check(sc != null && sc.events.isEmpty && sc.score == 0, 'F8 quiet room: no events, score 0');
    check(shows(tr(zh: '没有记录到明显的鼾声。安静的一夜。', en: 'No clear snoring was detected. A quiet night.', zht: '沒有記錄到明顯的鼾聲。安靜的一夜。', ja: 'はっきりしたいびきは検出されませんでした。静かな夜です。', ko: '뚜렷한 코골이가 감지되지 않았습니다. 조용한 밤이었습니다.', de: 'Kein deutliches Schnarchen erkannt. Eine ruhige Nacht.', fr: 'Aucun ronflement net détecté. Une nuit calme.', es: 'No se detectaron ronquidos claros. Una noche tranquila.', pt: 'Nenhum ronco claro foi detectado. Uma noite tranquila.', it: 'Nessun russamento evidente rilevato. Una notte tranquilla.')), 'F8 report says it was a quiet night');
    await shot('e2e-23-report-C-quiet');
    check((await disk('review.json'))['count'] == 0, 'F20 a 3-min night does not count either');

    // F13 delete + undo
    await scrollTo(find.text(tr(zh: '删除这一晚', en: 'Delete this night', zht: '刪除這一晚', ja: 'この夜を削除', ko: '이 밤 삭제', de: 'Diese Nacht löschen', fr: 'Supprimer cette nuit', es: 'Eliminar esta noche', pt: 'Excluir esta noite', it: 'Elimina questa notte')));
    await tapText(tr(zh: '删除这一晚', en: 'Delete this night', zht: '刪除這一晚', ja: 'この夜を削除', ko: '이 밤 삭제', de: 'Diese Nacht löschen', fr: 'Supprimer cette nuit', es: 'Eliminar esta noche', pt: 'Excluir esta noite', it: 'Elimina questa notte'), wait: 1200);
    await shot('e2e-24-delete-sheet');
    await tapText(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina'), last: true, wait: 1500);
    check(!store.sessions.any((s) => s.id == 'night-$cStart') && await diskNight('night-$cStart') == null, 'F13 deleted from the list and from disk');
    check(shows(tr(zh: '已删除这一晚', en: 'Night deleted', zht: '已刪除這一晚', ja: 'この夜を削除しました', ko: '이 밤을 삭제했습니다', de: 'Nacht gelöscht', fr: 'Nuit supprimée', es: 'Noche eliminada', pt: 'Noite excluída', it: 'Notte eliminata')), 'F13 "Night deleted" with Undo');
    await shot('e2e-25-deleted-undo');
    await tapText(tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '元に戻す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'), wait: 1500);
    check(store.sessions.any((s) => s.id == 'night-$cStart') && await diskNight('night-$cStart') != null, 'F13 Undo restores it (memory and disk)');

    // F2 permanently denied, recorder failure
    nextStart = now0 - 70 * 60000;
    nextPermission = MicPermission.permanentlyDenied;
    final count0 = store.sessions.length;
    await tapText(startLabel, wait: 1500);
    check(shows(tr(zh: '去系统设置', en: 'Open settings', zht: '前往系統設定', ja: '設定を開く', ko: '설정 열기', de: 'Einstellungen öffnen', fr: 'Ouvrir les réglages', es: 'Abrir ajustes', pt: 'Abrir ajustes', it: 'Apri impostazioni')) && showsPart(tr(zh: '永久拒绝', en: 'permanently denied', zht: '永久拒絕', ja: '永久に拒否', ko: '영구적으로 거부', de: 'dauerhaft verweigert', fr: 'refusé définitivement', es: 'de forma permanente', pt: 'negado permanentemente', it: 'negato in modo permanente')), 'F2 permanently denied: settings way out');
    await shot('e2e-26-mic-permanently-denied');
    await tapText(tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', ko: '취소', de: 'Abbrechen', fr: 'Annuler', es: 'Cancelar', pt: 'Cancelar', it: 'Annulla'));
    nextPermission = MicPermission.granted;
    nextFail = true;
    await tapText(startLabel, wait: 1500);
    check(showsPart(tr(zh: '无法启动麦克风录音', en: 'Could not start microphone recording', zht: '無法啟動麥克風錄音', ja: 'マイクの録音を開始できませんでした', ko: '마이크 녹음을 시작할 수 없습니다', de: 'Die Mikrofonaufnahme konnte nicht starten', fr: 'Impossible de démarrer l’enregistrement du micro', es: 'No se pudo iniciar la grabación del micrófono', pt: 'Não foi possível iniciar a gravação do microfone', it: 'Impossibile avviare la registrazione dal microfono')) && shows(tr(zh: '重试', en: 'Retry', zht: '重試', ja: '再試行', ko: '다시 시도', de: 'Erneut versuchen', fr: 'Réessayer', es: 'Reintentar', pt: 'Tentar de novo', it: 'Riprova')), 'F2 recorder failure is visible with Retry');
    await shot('e2e-27-mic-error');
    await tapText(tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', ko: '취소', de: 'Abbrechen', fr: 'Annuler', es: 'Cancelar', pt: 'Cancelar', it: 'Annulla'));
    nextFail = false;
    check(store.sessions.length == count0, 'F2 failed starts save nothing');

    // ===================================================== History (free)
    await tapText(tr(zh: '历史', en: 'History', zht: '歷史', ja: '履歴', ko: '기록', de: 'Verlauf', fr: 'Historique', es: 'Historial', pt: 'Histórico', it: 'Cronologia'), wait: 1500);
    final hidden = store.sessions.length - 3;
    check(store.visibleSessions.length == 3 && find.byType(NightRow).evaluate().length == 3, 'F12 free history shows the latest 3 nights');
    check(showsPart(tr(zh: '另外 $hidden 晚仍在本机', en: '$hidden older nights are still on this device', zht: '另外 $hidden 晚仍在本機', ja: 'ほかに$hidden夜分がこの端末に保存されており', ko: '이전 기록 $hidden일분이 이 기기에 남아 있으며', de: '$hidden ältere Nächte sind noch auf diesem Gerät', fr: '$hidden nuits plus anciennes sont encore sur cet appareil', es: '$hidden noches anteriores siguen en este dispositivo', pt: '$hidden noites mais antigas continuam neste aparelho', it: '$hidden notti precedenti sono ancora su questo dispositivo')), 'F12 free history says $hidden older nights are kept');
    await shot('e2e-28-history-free');
    await tapText(tr(zh: '免费 · 最近 3 晚', en: 'Free · last 3 nights', zht: '免費 · 最近 3 晚', ja: '無料 · 直近3夜', ko: '무료 · 최근 3일', de: 'Gratis · letzte 3 Nächte', fr: 'Gratuit · 3 dernières nuits', es: 'Gratis · últimas 3 noches', pt: 'Grátis · últimas 3 noites', it: 'Gratis · ultime 3 notti'), wait: 1500);
    check(shows(tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro')), 'F18 history chip opens the paywall');
    // A completed store purchase fires exactly this (purchase.dart).
    store.unlockPro();
    PurchaseService.instance.unlocked.value++;
    await settle(t, 1500);
    check(store.pro && shows(tr(zh: 'Pro · 完整历史', en: 'Pro · full history', zht: 'Pro · 完整歷史', ja: 'Pro · 全履歴', ko: 'Pro · 전체 기록', de: 'Pro · ganzer Verlauf', fr: 'Pro · historique complet', es: 'Pro · historial completo', pt: 'Pro · histórico completo', it: 'Pro · cronologia completa')), 'F18 Pro unlocked: paywall closed itself, history now full');
    check(store.visibleSessions.length == store.sessions.length && find.byType(NightRow).evaluate().length >= 5, 'F18 older nights revealed (${find.byType(NightRow).evaluate().length} rows on screen)');
    await shot('e2e-29-history-pro');

    // F15 per-night CSV (Pro): use the test night's ID, regardless of date grouping.
    if (sa != null) {
      final nightRow = find.byWidgetPredicate((widget) =>
          widget is NightRow && widget.session.id == sa.id);
      await tapFinder(nightRow, 'night A row', wait: 1500);
      final selectedReport = find.byWidgetPredicate((widget) =>
          widget is ReportScreen && widget.session.id == sa.id);
      check(selectedReport.evaluate().isNotEmpty, 'F15 night A report opens from history');
      final s0 = shared.length;
      await tapText(tr(zh: '导出 CSV', en: 'Export CSV', zht: '匯出 CSV', ja: 'CSV 書き出し', ko: 'CSV 내보내기', de: 'CSV-Export', fr: 'Exporter CSV', es: 'Exportar CSV', pt: 'Exportar CSV', it: 'Esporta CSV'), wait: 2000);
      final expectedFileName = '${sa.id}.csv';
      String? csvPath;
      for (var attempt = 0; attempt < 25 && csvPath == null; attempt++) {
        csvPath = shared
            .skip(s0)
            .expand((params) => params.files ?? <XFile>[])
            .where((file) => file.name == expectedFileName)
            .firstOrNull
            ?.path;
        if (csvPath == null) await settle(t, 250);
      }
      check(csvPath != null, 'F15 shares the CSV for the selected night');
      final rows = csvPath == null ? <String>[] : (await File(csvPath).readAsString()).trim().split('\n');
      check(rows.isNotEmpty && rows.first == 'index,start_time,duration_ms,peak_dbfs,avg_dbfs', 'F15 night CSV has the documented header');
      var csvOk = rows.length == 20;
      for (var i = 1; csvOk && i < rows.length; i++) {
        final f = rows[i].split(',');
        final x = expectedA[i - 1];
        final e = sa.events[i - 1];
        csvOk = f[0] == '$i' && f[1] == formatClock(e.startMs) && f[2] == '${x.durMs}' && (double.parse(f[3]) - withRoom(x.db)).abs() <= 0.06;
        if (!csvOk) debugPrint('  csv row $i: ${rows[i]}');
      }
      check(csvOk, 'F15 night CSV: 19 rows, lengths and peaks match the timeline');
      await back();
      await back();
    }

    // ===================================================== Trends (Pro)
    await tapText(tr(zh: '查看趋势', en: 'See trends', zht: '查看趨勢', ja: '推移を見る', ko: '추이 보기', de: 'Trends ansehen', fr: 'Voir les tendances', es: 'Ver tendencias', pt: 'Ver tendências', it: 'Vedi andamento'), wait: 2000);
    final today = DateTime.now();
    final end = DateTime(today.year, today.month, today.day + 1);
    bool inRange(SleepSession s, DateTime from, DateTime to) {
      final e = DateTime.fromMillisecondsSinceEpoch(s.endMs);
      return !e.isBefore(from) && e.isBefore(to);
    }

    // Truth per night: events and hours actually listened, from the timelines
    // and seeds above (not from the app's own getters).
    final truth = <String, (int, double)>{
      'seed-9': (30, 7.0),
      'seed-8': (50, 7.0),
      'seed-5': (40, 6.0),
      'seed-3': (25, 7.0),
      'night-$aStart': (19, endAMs / 3600000),
      'night-$bStart': (1, 1200000 / 3600000),
      'night-$cStart': (0, 180000 / 3600000),
    };
    double avgOf(Iterable<SleepSession> ns) {
      var ev = 0, h = 0.0;
      for (final s in ns) {
        final x = truth[s.id];
        if (x == null) continue;
        ev += x.$1;
        h += x.$2;
      }
      return h == 0 ? 0 : ev / h;
    }

    Future<void> checkPeriod(String name, int days, int offset, String shotName) async {
      final to = end.subtract(Duration(days: offset));
      final from = to.subtract(Duration(days: days));
      final ns = store.sessions.where((s) => inRange(s, from, to)).toList();
      final prev = store.sessions.where((s) => inRange(s, from.subtract(Duration(days: days)), from)).toList();
      final avg = avgOf(ns), pAvg = avgOf(prev);
      check(shows(tr(zh: '平均每小时 ${dec(avg)} 次', en: '${dec(avg)} events per hour', zht: '平均每小時 ${dec(avg)} 次', ja: '1時間あたり平均 ${dec(avg)} 回', ko: '시간당 평균 ${dec(avg)}회', de: '${dec(avg)} Ereignisse pro Stunde', fr: '${dec(avg)} épisodes par heure', es: '${dec(avg)} episodios por hora', pt: '${dec(avg)} episódios por hora', it: '${dec(avg)} episodi all’ora')),
          'F16 $name: hour-weighted average ${avg.toStringAsFixed(1)}/h over ${ns.length} nights');
      final prevWord = days == 30 ? tr(zh: '上个 30 天', en: 'the 30 days before', zht: '前 30 天', ja: 'その前の30日間', ko: '이전 30일', de: 'den 30 Tagen davor', fr: 'les 30 jours précédents', es: 'los 30 días anteriores', pt: 'nos 30 dias anteriores', it: 'nei 30 giorni precedenti') : tr(zh: '前一周', en: 'the week before', zht: '前一週', ja: '前の週', ko: '지난주', de: 'der Vorwoche', fr: 'la semaine précédente', es: 'la semana anterior', pt: 'na semana anterior', it: 'nella settimana precedente');
      String want;
      if (prev.isEmpty || pAvg == 0) {
        want = tr(zh: '$prevWord没有可比的记录。', en: 'No nights to compare in $prevWord.', zht: '$prevWord沒有可比較的記錄。', ja: '$prevWordには比較できる記録がありません。', ko: '$prevWord에는 비교할 기록이 없습니다.', de: 'Keine Nächte zum Vergleich in $prevWord.', fr: 'Aucune nuit à comparer sur $prevWord.', es: 'No hay noches para comparar en $prevWord.', pt: 'Sem noites para comparar $prevWord.', it: 'Nessuna notte da confrontare $prevWord.');
      } else {
        final pct = ((avg - pAvg) / pAvg * 100).round();
        want = pct == 0
            ? tr(zh: '与$prevWord持平(${dec(pAvg)})。', en: 'Level with ${dec(pAvg)} in $prevWord.', zht: '與$prevWord持平（${dec(pAvg)}）。', ja: '$prevWord（${dec(pAvg)}）と同じです。', ko: '$prevWord 대비 변화 없음(${dec(pAvg)}).', de: 'Gleich wie in $prevWord (${dec(pAvg)}).', fr: 'Stable\u00A0: ${dec(pAvg)} sur $prevWord.', es: 'Igual que en $prevWord (${dec(pAvg)}).', pt: 'Igual ao registrado $prevWord (${dec(pAvg)}).', it: 'Stabile rispetto a ${dec(pAvg)} $prevWord.')
            : pct < 0
                ? tr(zh: '比$prevWord的 ${dec(pAvg)} 下降 ${-pct}%。', en: 'Down ${-pct}% from ${dec(pAvg)} in $prevWord.', zht: '比$prevWord的 ${dec(pAvg)} 下降 ${-pct}%。', ja: '$prevWordの ${dec(pAvg)} から ${-pct}% 減少。', ko: '$prevWord ${dec(pAvg)} 대비 ${-pct}% 감소.', de: '${-pct}\u00A0% weniger als in $prevWord (${dec(pAvg)}).', fr: 'En baisse de ${-pct}\u00A0% (${dec(pAvg)} sur $prevWord).', es: '${-pct}\u00A0% menos que en $prevWord (${dec(pAvg)}).', pt: '${-pct}% a menos que $prevWord (${dec(pAvg)}).', it: '−${-pct}% rispetto a ${dec(pAvg)} $prevWord.')
                : tr(zh: '比$prevWord的 ${dec(pAvg)} 上升 $pct%。', en: 'Up $pct% from ${dec(pAvg)} in $prevWord.', zht: '比$prevWord的 ${dec(pAvg)} 上升 $pct%。', ja: '$prevWordの ${dec(pAvg)} から $pct% 増加。', ko: '$prevWord ${dec(pAvg)} 대비 $pct% 증가.', de: '$pct\u00A0% mehr als in $prevWord (${dec(pAvg)}).', fr: 'En hausse de $pct\u00A0% (${dec(pAvg)} sur $prevWord).', es: '$pct\u00A0% más que en $prevWord (${dec(pAvg)}).', pt: '$pct% a mais que $prevWord (${dec(pAvg)}).', it: '+$pct% rispetto a ${dec(pAvg)} $prevWord.');
      }
      check(shows(want), 'F16 $name: "$want"');
      final mornings = ns.map((s) {
        final e = DateTime.fromMillisecondsSinceEpoch(s.endMs);
        return '${e.year}-${e.month}-${e.day}';
      }).toSet().length;
      check(shows(tr(zh: '$mornings / $days', en: '$mornings of $days', zht: '$mornings / $days', ja: '$mornings / $days', ko: '$mornings / $days', de: '$mornings von $days', fr: '$mornings sur $days', es: '$mornings de $days', pt: '$mornings de $days', it: '$mornings su $days')), 'F16 $name: nights recorded $mornings of $days (${ns.length} recordings)');
      await shot(shotName);
    }

    await checkPeriod('this week', 7, 0, 'e2e-30-trends-week');
    check(shows(tr(zh: '期间改动过', en: 'Changed in this period', zht: '期間內有變更', ja: '期間中に変更あり', ko: '기간 중 변경됨', de: 'Im Zeitraum geändert', fr: 'Modifiée sur la période', es: 'Cambió en este periodo', pt: 'Mudou no período', it: 'Cambiata nel periodo')) && shows(tr(zh: '设置不同 · 仅供参考', en: 'Different settings · compare with care', zht: '設定不同 · 僅供參考', ja: '設定が異なる · 参考程度に', ko: '설정이 다름 · 참고용', de: 'Andere Einstellungen · mit Vorsicht vergleichen', fr: 'Réglages différents · à comparer avec prudence', es: 'Ajustes distintos · compara con cuidado', pt: 'Ajustes diferentes · compare com cuidado', it: 'Impostazioni diverse · confronta con cautela')),
        'F16 this week mixes Medium and High: flagged as not comparable');
    final naive = store.sessions.where((s) => inRange(s, end.subtract(const Duration(days: 7)), end)).map((s) => s.snoreIndexPerHour);
    debugPrint('  (unweighted mean of nightly rates would be ${(naive.fold<double>(0, (p, v) => p + v) / naive.length).toStringAsFixed(2)})');
    // F17 trend CSV of this week
    final s1 = shared.length;
    await tapText(tr(zh: '导出趋势 CSV', en: 'Export trend CSV', zht: '匯出趨勢 CSV', ja: '推移を CSV で書き出し', ko: '추이 CSV 내보내기', de: 'Trends als CSV', fr: 'Exporter les tendances (CSV)', es: 'Exportar tendencias CSV', pt: 'Exportar tendências CSV', it: 'Esporta andamento CSV'), last: true, wait: 2000);
    final tPath = shared.length > s1 ? shared.last.files?.firstOrNull?.path : null;
    final tRows = tPath == null ? <String>[] : (await File(tPath).readAsString()).trim().split('\n');
    String iso(int ms) => DateTime.fromMillisecondsSinceEpoch(ms).toIso8601String().substring(0, 16);
    final aRow = tRows.where((r) => r.startsWith('${iso(aStart)},')).firstOrNull?.split(',');
    check(tRows.length == 1 + store.sessions.where((s) => inRange(s, end.subtract(const Duration(days: 7)), end)).length, 'F17 trend CSV has one row per night of the week (${tRows.length - 1})');
    check(aRow != null && aRow[2] == '71' && aRow[3] == '15' && aRow[4] == '19' && aRow[5] == '16.00' && aRow[10] == 'false',
        'F17 trend CSV row for night A: 71 min listened, 15 min gap, 19 events, 16.00/h (${aRow?.join(',')})');
    await tapText(tr(zh: '上周', en: 'Previous week', zht: '上週', ja: '先週', ko: '지난주', de: 'Vorwoche', fr: 'Semaine précédente', es: 'Semana anterior', pt: 'Semana anterior', it: 'Settimana prima'), wait: 1200);
    await checkPeriod('previous week', 7, 7, 'e2e-31-trends-prev-week');
    await tapText(tr(zh: '30 天', en: 'Month', zht: '30 天', ja: '30日間', ko: '30일', de: '30 Tage', fr: '30 jours', es: '30 días', pt: '30 dias', it: '30 giorni'), wait: 1200);
    await checkPeriod('month', 30, 0, 'e2e-32-trends-month');
    await back();

    // F17 all nights CSV from settings
    await openSettings();
    final s2 = shared.length;
    await tapText(tr(zh: '导出 CSV', en: 'Export CSV', zht: '匯出 CSV', ja: 'CSV 書き出し', ko: 'CSV 내보내기', de: 'CSV-Export', fr: 'Exporter CSV', es: 'Exportar CSV', pt: 'Exportar CSV', it: 'Esporta CSV'), wait: 2000);
    final allPath = shared.length > s2 ? shared.last.files?.firstOrNull?.path : null;
    final allRows = allPath == null ? <String>[] : (await File(allPath).readAsString()).trim().split('\n');
    check(allRows.length == 1 + store.sessions.length && allRows[1].startsWith(iso(store.sessions.last.startMs)),
        'F17 settings CSV: all ${store.sessions.length} nights, oldest first');
    check(shows(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '잠금 해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato')), 'F19 Pro card says Unlocked');
    await shot('e2e-33-settings-pro');
    await back();

    // ===================================================== Night D: app dies
    nextStart = now0 - 50 * 60000;
    final dStart = nextStart;
    await tapText(startLabel, wait: 1500);
    final d = live!;
    await feed(d, 0, 120000, const [Burst(30000, 1000, -24), Burst(34000, 1000, -24)]);
    // The recording screen checkpoints once a minute (real time).
    for (var i = 0; i < 80 && store.inProgress == null; i++) {
      await settle(t, 1000);
    }
    final cp = await disk('autosnore-inprogress.json');
    final cpS = cp['session'] as Map<String, dynamic>?;
    check(cpS != null && cpS['id'] == 'night-$dStart' && (cpS['events'] as List).length == 2 && cpS['endedEarly'] == true,
        'F10 minute checkpoint on disk while recording (2 events so far)');
    await wake();
    await shot('e2e-34-live-D');
    // The process dies here. The next launch builds a fresh store from disk.
    final relaunched = AutoSnoreStore();
    await relaunched.load();
    final rd = relaunched.sessions.where((s) => s.id == 'night-$dStart').firstOrNull;
    check(relaunched.recoveredOnLaunch && rd != null && rd.endedEarly && rd.events.length == 2 && rd.durationMs == 120000,
        'F10 next launch recovers the cut-off night (2 events, 2 min, ended early)');
    check((await diskNight('night-$dStart')) != null && (await disk('autosnore-inprogress.json')).isEmpty,
        'F10 recovered night written to history, checkpoint cleared');
    nav().push(MaterialPageRoute(builder: (_) => HomeScreen(store: relaunched)));
    await settle(t, 2000);
    check(showsPart(tr(zh: '上次记录没有正常结束', en: 'Last night did not end normally', zht: '上次記錄沒有正常結束', ja: '前回の記録は正常に終了しませんでした', ko: '지난 기록이 정상적으로 끝나지 않았습니다', de: 'Die letzte Nacht wurde nicht normal beendet', fr: 'La dernière nuit ne s’est pas terminée normalement', es: 'La última noche no terminó con normalidad', pt: 'A última noite não terminou normalmente', it: 'L’ultima notte non è terminata normalmente')), 'F10 home tells the user the night was restored');
    await shot('e2e-35-recovered-home');
    await tapText(tr(zh: '打开报告', en: 'Open report', zht: '打開報告', ja: 'レポートを開く', ko: '리포트 열기', de: 'Bericht öffnen', fr: 'Ouvrir le rapport', es: 'Abrir informe', pt: 'Abrir relatório', it: 'Apri report'), wait: 1500);
    check(showsPart(tr(zh: '这一晚没有正常结束', en: 'This night did not end normally', zht: '這一晚沒有正常結束', ja: 'この夜は正常に終了しませんでした', ko: '이 밤은 정상적으로 끝나지 않았습니다', de: 'Diese Nacht wurde nicht normal beendet', fr: 'Cette nuit ne s’est pas terminée normalement', es: 'Esta noche no terminó con normalidad', pt: 'Esta noite não terminou normalmente', it: 'Questa notte non è terminata normalmente')), 'F10 recovered report says it ended early');
    await shot('e2e-36-recovered-report');

    // Verify the native handoff without opening the App Store on the simulator.
    const reviewChannel = MethodChannel('dev.britannio.in_app_review');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? reviewAppId;
    messenger.setMockMethodCallHandler(reviewChannel, (call) async {
      if (call.method == 'openStoreListing') reviewAppId = call.arguments as String?;
      return null;
    });
    try {
      nav().push(MaterialPageRoute(builder: (_) => SettingsScreen(store: app.tool.store)));
      await settle(t, 1200);
      await tapText(tr(zh: '给我们评分', en: 'Rate this app', zht: '為我們評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app'), wait: 2500);
      check(reviewAppId == '6806894495', 'F19 Rate this app requests the correct App Store listing');
    } finally {
      messenger.setMockMethodCallHandler(reviewChannel, null);
    }

    debugPrint('E2E SUMMARY: ${checks - failures.length}/$checks PASS (${failures.length} FAIL) lang=$lang');
    for (final f in failures) {
      debugPrint('  FAILED: $f');
    }
    expect(failures, isEmpty);
  });
}
