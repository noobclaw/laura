// AstroPile — G8e feature acceptance on the iOS simulator (independent tester).
//
// Every user-facing feature (PLAN.md, store/listing.md, store-aso/spec.json
// and the UI) and how it is checked here:
//
//  F1  Pick photos (home): picker refused → reason + Settings; one photo →
//      "at least two"; a non-image file is skipped with its reason.
//      SYNTHETIC: the image_picker platform channel returns files written by
//      this test (the system photo picker cannot be driven from a test). The
//      files then go through the app's own import code unchanged.
//  F2  Frame list pre-checks: a different pixel size is marked red and cannot
//      be ticked; an EXIF exposure outlier is flagged; the free 6-frame cap
//      opens the paywall and keeps the first six; ticking a 7th asks again.
//  F3  Reference frame: tap a thumbnail.
//  F4  Align + mean stack of a synthetic star field with KNOWN offsets, one
//      rotated frame, one defocused frame and one starless frame: dropped
//      frames and reasons, reported shift/rotation vs the truth, stacked star
//      positions vs the truth, star sharpness kept, quality scores.
//  F5  Per-frame report + residual bars (run, result, report, home): the
//      numbering follows the user's frames; values match the run.
//  F6  "Change frames & stack again": untick the bad frames, stack again.
//  F7  Noise falls with frame count: 2, 4, 6 frames, measured against the
//      noiseless truth (≈ 1/√N).
//  F8  Tone: black point / brightness / saturation sliders, reset to auto;
//      the exported sky sits at the brightness asked for.
//  F9  Export: Share and Save to Photos write a full-resolution JPEG; Photos
//      refused → reason + Settings. SYNTHETIC: share_plus, gal and the
//      permission_handler channel are answered by this test.
//  F10 Star trails (free): per-pixel maximum of the frames, no alignment,
//      "Not aligned" in the report — compared byte for byte.
//  F11 Pro gates (free): median, kappa-sigma, calibration, >6 frames, burst
//      counts above 6 all open the paywall; star trails does not.
//  F12 Pro (unlocked through AstroStore.unlockPro, the callback StoreKit's
//      purchase/restore fires): 8 frames; median and kappa-sigma remove a
//      satellite trail that mean keeps; half resolution halves the output;
//      dark + flat calibration remove hot pixels and vignetting (picked
//      through the calibration page; wrong-size set refused); settings are
//      remembered.
//  F13 Stop a running stack: stops, keeps what it learned, Back works.
//  F14 Camera burst screen on a device without a camera: a reason, Try
//      again, Pick from Photos instead, keep-originals switch, Pro counts.
//  F15 Settings: language switch, privacy, clear temporary files, open-source
//      credits, rate (App Store id), restore, about. Paywall: buy and restore
//      answer visibly, terms and privacy open.
//  F16 Review prompt after the third finished stack (system prompt only).
//
// Not testable here (reported, not faked): a real StoreKit purchase, the real
// photo picker / camera / Photos permission alerts, HEIC decoding, burst
// capture itself, real 12-48 MP phone photos, dark-mode rendering.
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:astropile/core/l10n.dart';
import 'package:astropile/main.dart' as app;
import 'package:astropile/tool/engine/asterism.dart';
import 'package:astropile/tool/engine/output.dart';
import 'package:astropile/tool/engine/stack.dart';
import 'package:astropile/tool/models.dart';
import 'package:astropile/tool/pro.dart';
import 'package:astropile/tool/store.dart';
import 'package:astropile/tool/ui/capture_screen.dart';
import 'package:astropile/tool/ui/frames_screen.dart';
import 'package:astropile/tool/ui/home_screen.dart';
import 'package:astropile/tool/ui/report_screen.dart';
import 'package:astropile/tool/ui/result_screen.dart';
import 'package:astropile/tool/ui/run_screen.dart';
import 'package:astropile/tool/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';

import 'expect_l10n.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');
/// Expected UI text for the running language. en/zh are given at the call
/// site; the other eight come from the named overrides (for strings built
/// from test values) or from [kExpect], generated from the app's tr() calls.
String l(String en, String zh, {String? zht, String? ja, String? de}) {
  if (lang == 'en') return en;
  if (lang == 'zh') return zh;
  final named = <String, String?>{'zht': zht, 'ja': ja, 'de': de}[lang];
  return named ?? kExpect[en]?[lang] ?? en;
}

/// The language the switch test flips to and back from.
const otherLang = lang == 'en' ? 'zh' : 'en';
String lo(String en, String zh) => otherLang == 'zh' ? zh : en;

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<bool> waitFor(WidgetTester t, bool Function() ok, {int seconds = 60}) async {
  for (var i = 0; i < seconds * 10; i++) {
    if (ok()) return true;
    await t.pump(const Duration(milliseconds: 100));
  }
  return ok();
}

// ---------------------------------------------------------------------------
// Synthetic sky. Everything is defined in sky coordinates; frame i sees the
// sky rotated by rot[i] about the centre and shifted by (dx[i], dy[i]).
// ---------------------------------------------------------------------------

const int kW = 960, kH = 720;
const double kPsf = 1.4;

class Star {
  const Star(this.x, this.y, this.peak);
  final double x, y, peak;
}

List<Star> skyStars() {
  final rnd = math.Random(7);
  final out = <Star>[];
  while (out.length < 300) {
    final x = 30 + rnd.nextDouble() * (kW - 60), y = 30 + rnd.nextDouble() * (kH - 60);
    if (out.any((s) => (s.x - x).abs() < 14 && (s.y - y).abs() < 14)) continue;
    out.add(Star(x, y, 40 + 200 * math.pow(rnd.nextDouble(), 3).toDouble()));
  }
  return out;
}

double skyBg(double sx, double sy) => 40 + 6 * sx / kW + 4 * sy / kH;

/// Fixed sensor defects, in sensor coordinates (they do not move with the sky).
List<(int, int)> hotPixels() {
  final rnd = math.Random(99);
  return [for (var i = 0; i < 60; i++) (20 + rnd.nextInt(kW - 40), 20 + rnd.nextInt(kH - 40))];
}

double vignette(double x, double y) {
  final rx = (x - kW / 2) / (kW / 2), ry = (y - kH / 2) / (kH / 2);
  return 1 - 0.35 * (rx * rx + ry * ry) / 2;
}

class Spec {
  const Spec({
    this.kind = 'light',
    this.w = kW,
    this.h = kH,
    this.dx = 0,
    this.dy = 0,
    this.rotDeg = 0,
    this.psf = kPsf,
    this.peakScale = 1,
    this.seed = 1,
    this.noise = 8,
    this.stars = true,
    this.trail = false,
    this.hot = false,
    this.vig = false,
    this.jpeg = false,
    this.iso = 1600,
  });
  final String kind; // light | dark | flat
  final int w, h;
  final double dx, dy, rotDeg, psf, peakScale, noise;
  final int seed, iso;
  final bool stars, trail, hot, vig, jpeg;
}

/// Sensor position of a sky point in frame [s].
(double, double) toSensor(Spec s, double sx, double sy) {
  final a = s.rotDeg * math.pi / 180, c = math.cos(a), si = math.sin(a);
  final x = sx - kW / 2, y = sy - kH / 2;
  return (c * x - si * y + kW / 2 + s.dx, si * x + c * y + kH / 2 + s.dy);
}

Uint8List renderFrame(Spec s) {
  final rnd = math.Random(s.seed);
  double gauss() {
    final u1 = rnd.nextDouble().clamp(1e-12, 1.0), u2 = rnd.nextDouble();
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }

  final v = Float64List(s.w * s.h);
  final a = -s.rotDeg * math.pi / 180, ca = math.cos(a), sa = math.sin(a);
  for (var y = 0; y < s.h; y++) {
    for (var x = 0; x < s.w; x++) {
      double val;
      if (s.kind == 'dark') {
        val = 3;
      } else if (s.kind == 'flat') {
        val = 180 * vignette(x.toDouble(), y.toDouble());
      } else {
        final px = x - kW / 2 - s.dx, py = y - kH / 2 - s.dy;
        val = skyBg(ca * px - sa * py + kW / 2, sa * px + ca * py + kH / 2);
      }
      v[y * s.w + x] = val;
    }
  }
  if (s.kind == 'light' && s.stars) {
    final rad = (s.psf * 4).ceil();
    for (final st in skyStars()) {
      final (cx, cy) = toSensor(s, st.x, st.y);
      final peak = st.peak * s.peakScale;
      for (var y = math.max(0, cy.floor() - rad); y <= math.min(s.h - 1, cy.ceil() + rad); y++) {
        for (var x = math.max(0, cx.floor() - rad); x <= math.min(s.w - 1, cx.ceil() + rad); x++) {
          final d2 = (x - cx) * (x - cx) + (y - cy) * (y - cy);
          v[y * s.w + x] += peak * math.exp(-d2 / (2 * s.psf * s.psf));
        }
      }
    }
  }
  if (s.trail) {
    // A satellite crossing this one exposure, in sensor coordinates.
    for (var x = 100; x < 860; x++) {
      final yc = 100 + (x - 100) * 520 / 760;
      for (var dy = -1; dy <= 1; dy++) {
        final y = yc.round() + dy;
        if (y >= 0 && y < s.h) v[y * s.w + x] += 180;
      }
    }
  }
  if (s.vig && s.kind == 'light') {
    for (var y = 0; y < s.h; y++) {
      for (var x = 0; x < s.w; x++) {
        v[y * s.w + x] *= vignette(x.toDouble(), y.toDouble());
      }
    }
  }
  if (s.hot) {
    if (s.kind == 'light') {
      for (var i = 0; i < v.length; i++) {
        v[i] += 3; // dark current, matched by the dark frames
      }
    }
    for (final (x, y) in hotPixels()) {
      v[y * s.w + x] += 150;
    }
  }
  final im = img.Image(width: s.w, height: s.h);
  int q(double x) => x.round().clamp(0, 255);
  for (var y = 0; y < s.h; y++) {
    for (var x = 0; x < s.w; x++) {
      final base = v[y * s.w + x];
      im.setPixelRgb(x, y, q(base + gauss() * s.noise), q(base + gauss() * s.noise), q(base + gauss() * s.noise));
    }
  }
  if (s.jpeg) {
    im.exif.exifIfd[0x8827] = img.IfdValueShort(s.iso);
    im.exif.exifIfd[0x829a] = img.IfdValueRational(1, 4);
    im.exif.exifIfd[0x920a] = img.IfdValueRational(26, 1);
    return img.encodeJpg(im, quality: 95);
  }
  return img.encodePng(im, level: 1);
}

/// Noiseless G value of the reference frame (sky + stars) at (x, y).
double truthAt(Spec ref, List<Star> stars, int x, int y) {
  final px = x - kW / 2 - ref.dx, py = y - kH / 2 - ref.dy;
  var v = skyBg(px + kW / 2, py + kH / 2);
  for (final st in stars) {
    final (cx, cy) = toSensor(ref, st.x, st.y);
    final d2 = (x - cx) * (x - cx) + (y - cy) * (y - cy);
    if (d2 < 36) v += st.peak * math.exp(-d2 / (2 * kPsf * kPsf));
  }
  return v;
}

/// 1 where a star of the reference frame is within 10 px.
Uint8List nearStars(Spec ref, List<Star> stars) {
  final near = Uint8List(kW * kH);
  for (final st in stars) {
    final (cx, cy) = toSensor(ref, st.x, st.y);
    for (var y = math.max(0, cy.round() - 10); y <= math.min(kH - 1, cy.round() + 10); y++) {
      for (var x = math.max(0, cx.round() - 10); x <= math.min(kW - 1, cx.round() + 10); x++) {
        near[y * kW + x] = 1;
      }
    }
  }
  return near;
}

/// Background pixels (every second one) at least 10 px from every star and
/// [margin] from the border, in the reference grid.
List<int> backgroundMask(Spec ref, List<Star> stars, int margin) {
  final near = nearStars(ref, stars);
  return [
    for (var y = margin; y < kH - margin; y += 2)
      for (var x = margin; x < kW - margin; x += 2)
        if (near[y * kW + x] == 0) y * kW + x,
  ];
}

/// Std and mean of (G − truth) over [mask]; [rgb] is packed RGB kW × kH.
(double, double) residual(Uint8List rgb, Spec ref, List<int> mask) {
  var s = 0.0, s2 = 0.0;
  for (final k in mask) {
    final d = rgb[k * 3 + 1] - skyBg(k % kW - ref.dx, k ~/ kW - ref.dy);
    s += d;
    s2 += d * d;
  }
  final m = s / mask.length;
  return (math.sqrt(math.max(0, s2 / mask.length - m * m)), m);
}

/// Top-level so the isolate closure captures nothing but [s] (a closure made
/// inside the test body would drag the tester along and fail to send).
Future<Uint8List> renderInIsolate(Spec s) => Isolate.run(() => renderFrame(s));

Uint8List decodeRgb(Uint8List bytes) => img.decodeImage(bytes)!.getBytes(order: img.ChannelOrder.rgb);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AstroPile features end to end', timeout: const Timeout(Duration(minutes: 55)), (t) async {
    final failures = <String>[];
    void check(bool ok, String what) {
      debugPrint('${ok ? 'PASS' : 'FAIL'} $what');
      if (!ok) failures.add(what);
    }

    void note(String what) => debugPrint('NOTE $what');
    var shotNo = 0;
    Future<void> shot(String name) async {
      shotNo++;
      await binding.takeScreenshot('e2e-${shotNo.toString().padLeft(2, '0')}-$name');
    }

    // ---- Platform channels the simulator cannot answer for a test. ----
    final mm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    List<Object?> pickerReply = const [<String>[]];
    var pickerCalls = 0;
    mm.setMockMessageHandler('dev.flutter.pigeon.image_picker_ios.ImagePickerApi.pickMultiImage', (ByteData? msg) async {
      pickerCalls++;
      return const StandardMessageCodec().encodeMessage(pickerReply);
    });
    final shares = <Map<Object?, Object?>>[];
    mm.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'), (call) async {
      shares.add(Map<Object?, Object?>.from(call.arguments as Map));
      return 'dev.fluttercommunity.plus/share/unavailable';
    });
    var galAccess = false;
    final galPuts = <String>[];
    mm.setMockMethodCallHandler(const MethodChannel('gal'), (call) async {
      switch (call.method) {
        case 'hasAccess':
        case 'requestAccess':
          return galAccess;
        case 'putImage':
          galPuts.add('${(call.arguments as Map)['path']}');
          return null;
      }
      return null;
    });
    final settingsCalls = <String>[];
    mm.setMockMethodCallHandler(const MethodChannel('flutter.baseflow.com/permissions/methods'), (call) async {
      settingsCalls.add(call.method);
      return call.method == 'openAppSettings' ? true : null;
    });
    final reviewCalls = <String>[];
    mm.setMockMethodCallHandler(const MethodChannel('dev.britannio.in_app_review'), (call) async {
      reviewCalls.add('${call.method}:${call.arguments}');
      return call.method == 'isAvailable' ? true : null;
    });

    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    await waitFor(t, () => store.loaded, seconds: 30);
    var nav = t.state<NavigatorState>(find.byType(Navigator).first);

    Finder pageScroll() => find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;
    Future<void> reveal(Finder f) async {
      for (final dir in [200.0, -200.0]) {
        if (f.evaluate().isNotEmpty) break;
        try {
          await t.scrollUntilVisible(f, dir, scrollable: pageScroll(), maxScrolls: 60);
        } catch (_) {}
      }
      if (f.evaluate().isNotEmpty) {
        try {
          await t.ensureVisible(f.first);
        } catch (_) {}
        await settle(t, 300);
      }
    }

    Future<bool> tapOn(Finder f, [int wait = 1200]) async {
      await reveal(f);
      if (f.evaluate().isEmpty) return false;
      await t.tap(f.first, warnIfMissed: false);
      await settle(t, wait);
      return true;
    }

    String snackText() => find.descendant(of: find.byType(SnackBar), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').join(' ');
    void hideSnack() => t.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first).hideCurrentSnackBar();
    bool onScreen(String s) => find.text(s).evaluate().isNotEmpty;

    // ---- Write the synthetic bursts (in isolates; PNG/JPEG encoding is slow). ----
    final dir = (await t.runAsync(() => Directory.systemTemp.createTemp('e2e')))!;
    final stars = skyStars();
    Future<List<String>> write(String tag, List<Spec> specs) async {
      final paths = <String>[];
      final bytes = await t.runAsync(() => Future.wait([for (final s in specs) renderInIsolate(s)]));
      for (var i = 0; i < specs.length; i++) {
        final p = '${dir.path}/${tag}_${(i + 1).toString().padLeft(2, '0')}.${specs[i].jpeg ? 'jpg' : 'png'}';
        await t.runAsync(() => File(p).writeAsBytes(bytes![i], flush: true));
        paths.add(p);
      }
      return paths;
    }

    // Burst A (JPEG with EXIF): frame 2 defocused, frame 3 the reference,
    // frame 4 shot at ISO 3200, frame 5 rotated 0.5°, frame 6 starless,
    // frames 7-8 over the free cap, frame 9 a different pixel size.
    final aSpecs = [
      const Spec(jpeg: true, dx: 0, dy: 0, seed: 11),
      const Spec(jpeg: true, dx: 4, dy: -2, seed: 12, psf: 3.6, peakScale: 3.0),
      const Spec(jpeg: true, dx: 9, dy: 5, seed: 13),
      const Spec(jpeg: true, dx: -7, dy: 8, seed: 14, iso: 3200),
      const Spec(jpeg: true, dx: 6, dy: -4, rotDeg: 0.5, seed: 15),
      const Spec(jpeg: true, dx: 2, dy: 2, seed: 16, stars: false),
      const Spec(jpeg: true, dx: 3, dy: 1, seed: 17),
      const Spec(jpeg: true, dx: -3, dy: -6, seed: 18),
      const Spec(jpeg: true, w: 800, h: 600, seed: 19),
    ];
    final aPaths = await write('A', aSpecs);
    final aNames = [for (final p in aPaths) p.split('/').last];
    {
      final ex = img.decodeJpgExif(File(aPaths[3]).readAsBytesSync());
      check(ex?.exifIfd[0x8827]?.toInt() == 3200, 'SETUP synthetic JPEG carries EXIF ISO (${ex?.exifIfd[0x8827]})');
    }
    // Burst B (PNG, lossless): integer offsets only, for the noise figures.
    final bSpecs = [for (var i = 0; i < 6; i++) Spec(dx: [0, 5, -4, 8, -6, 3][i].toDouble(), dy: [0, -3, 6, 2, -5, 7][i].toDouble(), seed: 21 + i)];
    final bPaths = await write('B', bSpecs);
    // Burst C (PNG, Pro): 8 frames, a satellite trail across frame 4.
    final cSpecs = [for (var i = 0; i < 8; i++) Spec(dx: [0, 3, -2, 5, -4, 2, 6, -3][i].toDouble(), dy: [0, 2, -3, -1, 4, 5, -2, 3][i].toDouble(), seed: 31 + i, trail: i == 3)];
    final cPaths = await write('C', cSpecs);
    // Burst D (PNG, Pro): hot pixels + vignetting, with darks and flats.
    final dSpecs = [for (var i = 0; i < 4; i++) Spec(dx: [0, 4, -3, 6][i].toDouble(), dy: [0, -2, 5, 3][i].toDouble(), seed: 41 + i, hot: true, vig: true)];
    final dPaths = await write('D', dSpecs);
    final darkPaths = await write('dark', [for (var i = 0; i < 3; i++) Spec(kind: 'dark', seed: 51 + i, noise: 2, hot: true)]);
    final flatPaths = await write('flat', [for (var i = 0; i < 3; i++) Spec(kind: 'flat', seed: 61 + i, noise: 3)]);
    final wrongCal = await write('wrongcal', [const Spec(kind: 'dark', w: 800, h: 600, seed: 70, noise: 2)]);
    final notImage = '${dir.path}/notes.txt';
    await t.runAsync(() => File(notImage).writeAsString('not a photo'));
    note('synthetic bursts written to ${dir.path}');

    // ===== F1 picking =====
    await shot('home-first-run');
    check(onScreen(l('Illustration', '示意图')) && onScreen(l('Your first stack appears here', '你的第一张叠加图会在这里')), 'F1 first run: home shows the illustration, labelled as one');
    final pickBtn = find.text(l('Pick photos to stack', '选择照片开始叠加'));
    pickerReply = const ['photo_access_denied', 'The user did not allow photo access.', null];
    await tapOn(pickBtn, 1500);
    final deniedText = snackText();
    check(deniedText.contains(l('Photos permission was denied', '没有相册访问权限', zht: '沒有照片存取權限', ja: '写真へのアクセスが許可されていません', de: 'Kein Zugriff auf Fotos')) && find.descendant(of: find.byType(SnackBar), matching: find.text(l('Settings', '去设置'))).evaluate().isNotEmpty,
        'F1 picker refused: "$deniedText" with Settings');
    await shot('pick-denied');
    await tapOn(find.descendant(of: find.byType(SnackBar), matching: find.text(l('Settings', '去设置'))), 600);
    check(settingsCalls.contains('openAppSettings'), 'F1 Settings opens the system settings');
    hideSnack();
    pickerReply = [<String>[aPaths[0]]];
    await tapOn(pickBtn, 2000);
    check(snackText().contains(l('Stacking needs at least two photos', '叠加至少需要 2 张', zht: '疊加至少需要 2 張', ja: '重ねるには同じ場面の写真が 2 枚以上', de: 'Zum Stapeln braucht es mindestens zwei Fotos')) && find.byType(FramesScreen).evaluate().isEmpty, 'F1 one photo: "needs at least two", no frame list');
    hideSnack();
    pickerReply = [<String>[notImage, bPaths[0], bPaths[1]]];
    await tapOn(pickBtn, 3000);
    check(snackText().contains('notes.txt') && snackText().contains(l('not a recognisable image', '不是可识别的图片')), 'F1 a non-image file is skipped with its reason ("${snackText()}")');
    check(find.byType(FramesScreen).evaluate().isNotEmpty && onScreen(l('2 frames', '2 张', zht: '2 張', ja: '2 枚', de: '2 Bilder')), 'F1 the two good photos open the frame list');
    hideSnack();
    nav.popUntil((r) => r.isFirst);
    await settle(t);

    // ===== F2 / F3 / F11 frame list (free) =====
    pickerReply = [aPaths];
    await tapOn(pickBtn, 4000);
    check(find.byType(PaywallScreen).evaluate().isNotEmpty, 'F2 picking 8 usable photos on the free tier opens the paywall');
    check(find.textContaining(l('you picked 9', '你选了 9 张', zht: '你選了 9 張', ja: '9 枚選ばれています', de: 'gewählt hast du 9')).evaluate().isNotEmpty || find.textContaining(l('The first 6 are kept', '已为你保留前 6 张', zht: '已為你保留前 6 張', ja: '最初の 6 枚を残し', de: 'Die ersten 6 bleiben')).evaluate().isNotEmpty,
        'F2 the paywall says the first six were kept');
    await shot('frames-cap-paywall');
    await tapOn(find.byIcon(Icons.close).last);
    check(onScreen(l('6 frames', '6 张', zht: '6 張', ja: '6 枚', de: '6 Bilder')), 'F2 six frames are included after the cap');
    await shot('frames-list');
    Finder rowOf(String name) => find.ancestor(of: find.text(name), matching: find.byType(Row)).first;
    Finder inRow(String name, Finder f) => find.descendant(of: rowOf(name), matching: f);
    await reveal(find.text(aNames[8]));
    check(inRow(aNames[8], find.text(l('Size differs', '尺寸不符'))).evaluate().isNotEmpty, 'F2 the 800×600 photo is marked "Size differs"');
    await tapOn(inRow(aNames[8], find.byType(IconButton)), 800);
    check(onScreen(l('Stack 6 photos', '叠加 6 张', zht: '疊加 6 張', ja: '6 枚を重ねる', de: '6 Fotos stapeln')), 'F2 a different-size photo cannot be ticked');
    await reveal(find.text(aNames[3]));
    check(inRow(aNames[3], find.text(l('Exposure differs', '曝光不同'))).evaluate().isNotEmpty, 'F2 the ISO 3200 frame is flagged "Exposure differs"');
    check(inRow(aNames[0], find.textContaining('ISO 1600')).evaluate().isNotEmpty, 'F2 EXIF exposure is listed (ISO 1600 · 1/4 s · 26mm)');
    await reveal(find.text(aNames[6]));
    await tapOn(inRow(aNames[6], find.byIcon(Icons.add)), 1500);
    check(find.byType(PaywallScreen).evaluate().isNotEmpty, 'F2 ticking a 7th frame on the free tier opens the paywall');
    await tapOn(find.byIcon(Icons.close).last);
    for (final (label, what) in [(l('Median · Pro', '中值叠加 · Pro', zht: '中值疊加 · Pro', ja: '中央値 · Pro', de: 'Median · Pro'), 'median'), (l('Kappa-sigma · Pro', 'κ-σ 剪切 · Pro', zht: 'κ-σ 剪裁 · Pro', ja: 'κ-σ クリップ · Pro', de: 'Kappa-Sigma · Pro'), 'kappa-sigma')]) {
      await tapOn(find.text(label), 1500);
      check(find.byType(PaywallScreen).evaluate().isNotEmpty, 'F11 $what on the free tier opens the paywall');
      await tapOn(find.byIcon(Icons.close).last);
    }
    check(store.settings.mode == StackMode.mean, 'F11 mode stays mean without Pro');
    await tapOn(find.text(l('Calibration · optional', '校准 · 可选')));
    await tapOn(find.text(l('Pick', '选择')), 1500);
    check(find.byType(PaywallScreen).evaluate().isNotEmpty && pickerCalls == 4, 'F11 calibration "Pick" on the free tier opens the paywall, not the picker');
    await tapOn(find.byIcon(Icons.close).last);
    nav.pop();
    await settle(t);
    // Reference = frame 3.
    await reveal(find.text(aNames[2]));
    await tapOn(inRow(aNames[2], find.byType(FrameThumb)), 800);
    check(inRow(aNames[2], find.text(l('Reference', '参考帧'))).evaluate().isNotEmpty, 'F3 tapping frame 3\'s thumbnail makes it the reference');
    await shot('frames-reference');

    // ===== F4 run A =====
    Future<StackOutcome?> runStack() async {
      final btn = find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith(l('Stack ', '叠加 ', zht: '疊加 ', ja: '', de: '')) && (w.data ?? '').endsWith(l('photos', '张', zht: '張', ja: '枚を重ねる', de: ' Fotos stapeln')));
      if (!await tapOn(btn, 1000)) note('stack button not found');
      final ok = await waitFor(t, () => find.byType(ResultScreen).evaluate().isNotEmpty || onScreen(l('Back', '返回')), seconds: 300);
      // A finished run shows "Done" (with its Back button) for the frame in
      // which the result route is pushed offstage; give the push a moment.
      if (ok) await waitFor(t, () => find.byType(ResultScreen).evaluate().isNotEmpty, seconds: 8);
      if (!ok || find.byType(ResultScreen).evaluate().isEmpty) return null;
      await settle(t, 2500);
      return t.widget<ResultScreen>(find.byType(ResultScreen)).outcome;
    }

    final tapRunAt = DateTime.now();
    await tapOn(find.byWidgetPredicate((w) => w is Text && (w.data ?? '') == l('Stack 6 photos', '叠加 6 张', zht: '疊加 6 張', ja: '6 枚を重ねる', de: '6 Fotos stapeln')), 300);
    await waitFor(t, () => find.textContaining(l('Frame 3 of', '第 3 / ', zht: '第 3 / ', ja: '3 / ', de: 'Bild 3 von')).evaluate().isNotEmpty, seconds: 60);
    await settle(t, 300);
    await shot('run-progress');
    check(find.byType(RunScreen).evaluate().isNotEmpty, 'F4 stacking starts on this device (run screen)');
    await waitFor(t, () => find.byType(ResultScreen).evaluate().isNotEmpty || onScreen(l('Back', '返回')), seconds: 300);
    await waitFor(t, () => find.byType(ResultScreen).evaluate().isNotEmpty, seconds: 8);
    await settle(t, 2500);
    note('run A took ${DateTime.now().difference(tapRunAt).inSeconds} s');
    final oa = find.byType(ResultScreen).evaluate().isEmpty ? null : t.widget<ResultScreen>(find.byType(ResultScreen)).outcome;
    check(oa != null, 'F4 run A finishes and opens the result');
    if (oa != null) {
      final names = [for (final r in oa.reports) r.name];
      check(names.join(',') == aNames.take(6).join(','), 'F5 report rows follow the user\'s frame order ($names)');
      final byName = {for (final r in oa.reports) r.name: r};
      check(byName[aNames[2]]?.isReference == true, 'F4 frame 3 is the reference');
      check(byName[aNames[1]]?.failure == AlignFailure.blurry, 'F4 defocused frame 2 dropped as blurry (${byName[aNames[1]]?.failure})');
      check(byName[aNames[5]]?.failure == AlignFailure.tooFewStars, 'F4 starless frame 6 dropped: too few stars (${byName[aNames[5]]?.failure})');
      check(oa.usedFrames == 4 && oa.failedFrames == 2, 'F4 4 stacked, 2 dropped (${oa.usedFrames}/${oa.failedFrames})');
      check(onScreen(l('4 stacked · 2 dropped', '叠加 4 张 · 丢弃 2 张', zht: '疊加 4 張 · 丟棄 2 張', ja: '4 枚合成 · 2 枚除外', de: '4 gestapelt · 2 verworfen')), 'F4 result headline "4 stacked · 2 dropped"');
      check(oa.width == kW && oa.height == kH && oa.mode == StackMode.mean, 'F4 output ${oa.width}×${oa.height} mean');
      final ref = aSpecs[2];
      for (final i in [0, 3]) {
        final r = byName[aNames[i]]!;
        final want = math.sqrt(math.pow(ref.dx - aSpecs[i].dx, 2) + math.pow(ref.dy - aSpecs[i].dy, 2));
        check(r.ok && (r.shiftPixels - want).abs() < 0.3 && r.rotationDegrees.abs() < 0.05 && r.rmsPixels < 0.6 && r.score >= 80,
            'F4 frame ${i + 1}: shift ${r.shiftPixels.toStringAsFixed(2)} px (truth ${want.toStringAsFixed(2)}), rot ${r.rotationDegrees.toStringAsFixed(3)}°, rms ${r.rmsPixels.toStringAsFixed(2)} px, score ${r.score}, ${r.matchedStars}/${r.starsDetected} stars');
      }
      {
        final r = byName[aNames[4]]!;
        const th = -0.5 * math.pi / 180;
        final s5 = aSpecs[4];
        final cx = kW / 2 + s5.dx, cy = kH / 2 + s5.dy;
        final tx = kW / 2 + ref.dx - (math.cos(th) * cx - math.sin(th) * cy), ty = kH / 2 + ref.dy - (math.sin(th) * cx + math.cos(th) * cy);
        final want = math.sqrt(tx * tx + ty * ty);
        check(r.ok && (r.rotationDegrees.abs() - 0.5).abs() < 0.05 && (r.shiftPixels - want).abs() < 0.6,
            'F4 rotated frame 5: rotation ${r.rotationDegrees.toStringAsFixed(3)}° (truth ±0.500°), shift ${r.shiftPixels.toStringAsFixed(2)} px (truth ${want.toStringAsFixed(2)})');
      }
      // Stacked stars sit where the reference saw them, and stay sharp.
      final raw = File(oa.rawPath).readAsBytesSync();
      final bright = [...stars]..sort((a, b) => b.peak.compareTo(a.peak));
      var err2 = 0.0, n = 0, width = 0.0;
      for (final st in bright.take(25)) {
        final (ex, ey) = toSensor(ref, st.x, st.y);
        if (ex < 20 || ey < 20 || ex > kW - 20 || ey > kH - 20) continue;
        var sw = 0.0, sx = 0.0, sy = 0.0, sxx = 0.0;
        final bg = skyBg(st.x, st.y);
        for (var y = ey.round() - 4; y <= ey.round() + 4; y++) {
          for (var x = ex.round() - 4; x <= ex.round() + 4; x++) {
            final v = math.max(0.0, raw[(y * kW + x) * 3 + 1] - bg);
            sw += v;
            sx += v * x;
            sy += v * y;
            sxx += v * ((x - ex) * (x - ex) + (y - ey) * (y - ey));
          }
        }
        if (sw <= 0) continue;
        err2 += math.pow(sx / sw - ex, 2) + math.pow(sy / sw - ey, 2);
        width += math.sqrt(sxx / sw / 2);
        n++;
      }
      final rms = math.sqrt(err2 / math.max(1, n)), sig = width / math.max(1, n);
      check(n >= 15 && rms < 0.3, 'F4 stacked star centroids land on the reference positions: RMS ${rms.toStringAsFixed(3)} px over $n stars');
      check(sig < kPsf * 1.3, 'F4 stacked stars stay sharp: second-moment σ ${sig.toStringAsFixed(2)} px (single frame ${kPsf.toStringAsFixed(2)})');
    }
    await shot('result-A');

    // ===== F5 report =====
    await tapOn(find.text(l('View report', '查看报告')), 1500);
    check(find.byType(ReportScreen).evaluate().isNotEmpty, 'F5 View report opens the per-frame report');
    check(find.textContaining(l('Frame 02: ', '02:', zht: '02:', ja: '02:', de: 'Bild 02: ')).evaluate().isNotEmpty && find.textContaining(l('Stars are more than twice as fat', '星点比参考帧粗一倍以上', zht: '星點比參考幀粗一倍以上', ja: '星像が基準の 2 倍以上太い', de: 'Sterne mehr als doppelt so dick')).evaluate().isNotEmpty,
        'F5 the report names frame 02 as dropped: stars twice as fat');
    final rowTexts = find.descendant(of: find.byType(ReportScreen), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').toList();
    if (oa != null) {
      final f1 = oa.reports.firstWhere((r) => r.name == aNames[0]);
      check(rowTexts.contains(f1.rmsPixels.toStringAsFixed(2)) && rowTexts.contains('${f1.starsDetected} / ${f1.matchedStars}'), 'F5 report row 01 shows its stars/fit and RMS (${f1.starsDetected} / ${f1.matchedStars}, ${f1.rmsPixels.toStringAsFixed(2)})');
    }
    final bars = find.descendant(of: find.byType(ResidualBars), matching: find.byType(AnimatedContainer));
    check(bars.evaluate().length == 6, 'F5 residual bars: one per frame (${bars.evaluate().length})');
    check(find.descendant(of: find.byType(ResidualBars), matching: find.text(l('4 aligned · 2 dropped', '可用 4 · 丢弃 2', zht: '可用 4 · 丟棄 2', ja: '使用 4 · 除外 2', de: '4 ausgerichtet · 2 verworfen'))).evaluate().isNotEmpty, 'F5 residual bars caption "4 aligned · 2 dropped"');
    await shot('report-A');
    await tapOn(find.text(l('Change frame', '换一帧')), 1200);
    check(onScreen('01 · ${aNames[0]}') && onScreen('03 · ${aNames[2]}'), 'F5 "Choose a frame" lists 01 · ${aNames[0]} … 03 · ${aNames[2]}');
    await tapOn(find.text('05 · ${aNames[4]}'), 1000);
    check(find.textContaining(l('Frame 05 details', '第 05 帧详情', zht: '第 05 幀詳情', ja: 'フレーム 05 の詳細', de: 'Bild 05 im Detail')).evaluate().isNotEmpty && find.textContaining(l('Rotation', '旋转')).evaluate().isNotEmpty, 'F5 frame 05 details show shift and rotation');
    await shot('report-frame-05');
    nav.pop();
    await settle(t);

    // ===== F8 tone + F9 export =====
    if (oa != null) {
      final sliders = find.byType(Slider);
      check(sliders.evaluate().length == 3, 'F8 three tone sliders');
      final brightBefore = t.widget<Slider>(sliders.at(1)).value;
      final satBefore = t.widget<Slider>(sliders.at(2)).value;
      shares.clear();
      await tapOn(find.text(l('Share result', '分享结果')), 500);
      await waitFor(t, () => shares.isNotEmpty, seconds: 120);
      await settle(t, 800);
      final p1 = shares.isEmpty ? '' : '${(shares.last['paths'] as List).first}';
      final j1 = p1.isEmpty ? null : File(p1).readAsBytesSync();
      final d1 = j1 == null ? null : img.decodeImage(j1);
      check(j1 != null && j1[0] == 0xFF && j1[1] == 0xD8 && d1 != null && d1.width == oa.width && d1.height == oa.height,
          'F9 Share hands over a full-resolution JPEG (${d1?.width}×${d1?.height}, ${j1?.length} bytes)');
      double medianLuma(img.Image im) {
        final v = <int>[];
        for (var y = 40; y < im.height - 40; y += 7) {
          for (var x = 40; x < im.width - 40; x += 7) {
            final p = im.getPixel(x, y);
            v.add((77 * p.r + 150 * p.g + 29 * p.b).toInt() >> 8);
          }
        }
        v.sort();
        return v[v.length ~/ 2].toDouble();
      }

      if (d1 != null) {
        final m1 = medianLuma(d1);
        check((m1 - brightBefore * 255).abs() < 14, 'F8 exported sky median ${m1.toStringAsFixed(0)} matches the brightness setting (${(brightBefore * 100).round()}% → ${(brightBefore * 255).round()})');
      }
      await t.drag(sliders.at(1), const Offset(90, 0));
      await settle(t, 1500);
      final brightAfter = t.widget<Slider>(sliders.at(1)).value;
      check(brightAfter > brightBefore + 0.03 && onScreen('${(brightAfter * 100).toStringAsFixed(0)}%'), 'F8 brightness slider moves (${(brightBefore * 100).round()}% → ${(brightAfter * 100).round()}%)');
      await shot('result-brighter');
      shares.clear();
      await tapOn(find.text(l('Share result', '分享结果')), 500);
      await waitFor(t, () => shares.isNotEmpty, seconds: 120);
      final p2 = shares.isEmpty ? '' : '${(shares.last['paths'] as List).first}';
      final d2 = p2.isEmpty ? null : img.decodeImage(File(p2).readAsBytesSync());
      if (d1 != null && d2 != null) {
        final m1 = medianLuma(d1), m2 = medianLuma(d2);
        check(p2 != p1 && m2 > m1 + 5 && (m2 - brightAfter * 255).abs() < 14, 'F8 a brighter setting exports a brighter picture (sky ${m1.toStringAsFixed(0)} → ${m2.toStringAsFixed(0)})');
      } else {
        check(false, 'F8 second export missing');
      }
      await t.drag(sliders.at(2), const Offset(-200, 0));
      await settle(t, 800);
      check(t.widget<Slider>(sliders.at(2)).value < 0.6, 'F8 saturation slider moves');
      await tapOn(find.text(l('Reset to auto', '恢复自动值')), 1000);
      check((t.widget<Slider>(sliders.at(1)).value - brightBefore).abs() < 1e-9 && (t.widget<Slider>(sliders.at(2)).value - satBefore).abs() < 1e-9, 'F8 Reset to auto restores the automatic values');
      // Save: refused, then allowed.
      galAccess = false;
      galPuts.clear();
      await tapOn(find.text(l('Save to Photos', '保存到相册')), 500);
      await waitFor(t, () => find.byType(SnackBar).evaluate().isNotEmpty, seconds: 120);
      await settle(t, 500);
      check(snackText().contains(l('Photos permission was denied', '没有相册写入权限', zht: '沒有相簿寫入權限', ja: '写真への追加が許可されてい', de: 'Kein Zugriff auf Fotos')) && find.descendant(of: find.byType(SnackBar), matching: find.text(l('Settings', '去设置'))).evaluate().isNotEmpty && galPuts.isEmpty,
          'F9 Photos refused: "${snackText()}" with Settings, nothing saved');
      await shot('save-denied');
      hideSnack();
      await settle(t, 1000); // the snack bar covers the Save button while it slides out
      galAccess = true;
      await tapOn(find.text(l('Save to Photos', '保存到相册')), 500);
      await waitFor(t, () => galPuts.isNotEmpty && find.byType(SnackBar).evaluate().isNotEmpty, seconds: 120);
      await settle(t, 500);
      final saved = galPuts.isEmpty ? null : img.decodeImage(File(galPuts.last).readAsBytesSync());
      check(snackText().contains(l('Saved to Photos', '已保存到相册')) && saved != null && saved.width == oa.width && saved.height == oa.height,
          'F9 Save to Photos writes a ${saved?.width}×${saved?.height} JPEG and says so (saved paths $galPuts, notice "${snackText()}")');
      await shot('save-allowed');
      hideSnack();
      await tapOn(find.text(l('Tap for full screen', '点击全屏')), 1200);
      check(find.byType(InteractiveViewer).evaluate().isNotEmpty, 'F8 tapping the preview opens it full screen');
      await shot('result-fullscreen');
      nav.pop();
      await settle(t);
    }

    // ===== F6 change frames & stack again =====
    await tapOn(find.text(l('Change frames & stack again', '调整选片,重新叠加')), 1500);
    check(find.byType(FramesScreen).evaluate().isNotEmpty, 'F6 "Change frames & stack again" returns to the frame list');
    for (final i in [1, 5]) {
      await reveal(find.text(aNames[i]));
      await tapOn(inRow(aNames[i], find.byIcon(Icons.check)), 600);
    }
    final ob = await runStack();
    check(ob != null && ob.usedFrames == 4 && ob.failedFrames == 0 && ob.reports.length == 4, 'F6 after unticking the two bad frames: ${ob?.usedFrames} stacked, ${ob?.failedFrames} dropped');
    nav.popUntil((r) => r.isFirst);
    await settle(t, 2500);

    // ===== F5 home shows the latest stack =====
    check(onScreen(l('Latest stack', '最近一次叠加')) && onScreen(l('4 stacked · 0 dropped', '叠加 4 张 · 丢弃 0 张', zht: '疊加 4 張 · 丟棄 0 張', ja: '4 枚合成 · 0 枚除外', de: '4 gestapelt · 0 verworfen')), 'F5 home shows the latest stack and its figures');
    check(find.byType(ResidualBars).evaluate().isNotEmpty, 'F5 home shows the latest residual strip');
    await shot('home-latest');

    // ===== F7 noise vs frame count (burst B, PNG) =====
    pickerReply = [bPaths];
    await tapOn(pickBtn, 3000);
    final bRef = bSpecs[0];
    final mask = backgroundMask(bRef, stars, 14);
    final single = residual(decodeRgb(File(bPaths[0]).readAsBytesSync()), bRef, mask);
    final sigmas = <int, double>{};
    for (final n in [6, 4, 2]) {
      if (n < 6) {
        nav.pop(); // result → frames
        await settle(t, 1500);
        for (final i in n == 4 ? [4, 5] : [2, 3]) {
          final name = bPaths[i].split('/').last;
          await reveal(find.text(name));
          await tapOn(inRow(name, find.byIcon(Icons.check)), 500);
        }
      }
      final o = await runStack();
      if (o == null) {
        check(false, 'F7 $n-frame stack did not finish');
        continue;
      }
      final (sd, bias) = residual(File(o.rawPath).readAsBytesSync(), bRef, mask);
      sigmas[n] = sd;
      final expect = math.sqrt(single.$1 * single.$1 / n + 1 / 12);
      check(o.usedFrames == n && sd > expect * 0.8 && sd < expect * 1.2 && bias.abs() < 1.0,
          'F7 $n frames: background noise ${sd.toStringAsFixed(2)} (single ${single.$1.toStringAsFixed(2)}, expected ≈${expect.toStringAsFixed(2)}), bias ${bias.toStringAsFixed(2)}');
    }
    if (sigmas.length == 3) {
      final ratio = sigmas[2]! / sigmas[6]!;
      check(ratio > 1.45 && ratio < 1.95, 'F7 noise 2 frames / 6 frames = ${ratio.toStringAsFixed(2)} (√3 = 1.73)');
    }
    await shot('result-B-2frames');

    // ===== F10 star trails (free) on burst B =====
    nav.pop();
    await settle(t, 1500);
    for (final i in [2, 3, 4, 5]) {
      final name = bPaths[i].split('/').last;
      await reveal(find.text(name));
      await tapOn(inRow(name, find.byIcon(Icons.add)), 500);
    }
    await tapOn(find.text(l('Star trails', '星轨(最大值)')), 800);
    check(find.byType(PaywallScreen).evaluate().isEmpty && store.settings.mode == StackMode.max, 'F10 star trails is free (no paywall)');
    final ot = await runStack();
    if (ot != null) {
      final raw = File(ot.rawPath).readAsBytesSync();
      final frames = [for (final p in bPaths) decodeRgb(File(p).readAsBytesSync())];
      var diff = 0;
      for (var k = 0; k < raw.length; k++) {
        var m = 0;
        for (final f in frames) {
          if (f[k] > m) m = f[k];
        }
        if (raw[k] != m) diff++;
      }
      check(diff == 0 && ot.reports.every((r) => r.unaligned) && ot.mode == StackMode.max, 'F10 star-trail output is the per-pixel maximum of the 6 frames as shot ($diff of ${raw.length} bytes differ)');
      await shot('result-trails');
      await tapOn(find.text(l('View report', '查看报告')), 1500);
      check(find.text(l('Not aligned', '未对齐')).evaluate().length >= 5 && find.byType(ResidualBars).evaluate().isEmpty, 'F10 the report says "Not aligned" and shows no residual bars');
      await shot('report-trails');
      nav.pop();
      await settle(t);
    } else {
      check(false, 'F10 star-trail stack did not finish');
    }
    nav.popUntil((r) => r.isFirst);
    await settle(t, 2000);
    check(reviewCalls.where((c) => c.startsWith('requestReview')).length == 1, 'F16 the system review prompt was requested once by the third finished stack (${reviewCalls.where((c) => c.startsWith('requestReview')).length})');

    // ===== F14 camera burst screen =====
    await tapOn(find.text(l('Shoot a camera burst', '用相机连拍一组')), 3000);
    check(find.byType(CaptureScreen).evaluate().isNotEmpty, 'F14 the burst screen opens');
    check(find.textContaining(l('No usable camera was found', '找不到可用的相机', zht: '找不到可用的相機', ja: '使えるカメラが見つかりません', de: 'keine nutzbare Kamera gefunden')).evaluate().isNotEmpty || find.textContaining(l('The camera could not be opened', '相机打不开')).evaluate().isNotEmpty,
        'F14 without a camera the screen says why');
    check(onScreen(l('Try again', '再试一次')), 'F14 "Try again" is offered');
    await reveal(find.textContaining(l('cannot set a long exposure', '不能设置长曝光', zht: '不能設定長曝光', ja: '長時間露光を設定できません', de: 'Langzeitbelichtung lässt sich hier nicht einstellen')));
    check(find.textContaining(l('cannot set a long exposure', '不能设置长曝光', zht: '不能設定長曝光', ja: '長時間露光を設定できません', de: 'Langzeitbelichtung lässt sich hier nicht einstellen')).evaluate().isNotEmpty, 'F14 the screen says it cannot set a long exposure');
    await shot('burst-no-camera');
    await tapOn(find.text('16 · Pro'), 1500);
    check(find.byType(PaywallScreen).evaluate().isNotEmpty, 'F14 16 frames on the free tier opens the paywall');
    await tapOn(find.byIcon(Icons.close).last);
    await tapOn(find.byType(Switch), 800);
    await reveal(find.textContaining(l('deleted afterwards', '叠完就删除', zht: '疊完就刪除', ja: '終わったら削除されます', de: 'danach gelöscht')));
    check(find.textContaining(l('deleted afterwards', '叠完就删除', zht: '疊完就刪除', ja: '終わったら削除されます', de: 'danach gelöscht')).evaluate().isNotEmpty, 'F14 turning originals off explains they are deleted after the stack');
    pickerReply = [<String>[bPaths[0], bPaths[1]]];
    await tapOn(find.text(l('Pick from Photos instead', '改为从相册选择')), 3000);
    check(find.byType(FramesScreen).evaluate().isNotEmpty, 'F14 "Pick from Photos instead" goes to the picker and on to the frame list');
    nav.popUntil((r) => r.isFirst);
    await settle(t);

    // ===== F15 settings + paywall (free) =====
    final leftover = await t.runAsync(() async {
      final d = await WorkDirs.fresh('e2e-leftover'); // SYNTHETIC: what an interrupted run leaves behind
      await File('${d.path}/x.raw').writeAsBytes(Uint8List(3 << 20));
      return d;
    });
    await tapOn(find.byIcon(Icons.settings_outlined));
    check(find.byType(SettingsScreen).evaluate().isNotEmpty, 'F15 settings opens from home');
    await settle(t, 1500);
    check(find.textContaining('3.0 MB').evaluate().isNotEmpty, 'F15 "Clear temporary files" shows the space in use (3.0 MB)');
    await shot('settings-free');
    await tapOn(find.text(l('Clear temporary files', '清理临时文件')), 2000);
    check(!(await t.runAsync(() => leftover!.exists()))! && find.textContaining('0 B').evaluate().isNotEmpty, 'F15 clearing removes the leftovers (now 0 B)');
    await tapOn(find.text(l('Open-source credits', '开源致谢')), 2500);
    final creditsOk = find.textContaining('astroalign').evaluate().isNotEmpty || find.textContaining('AstroPile').evaluate().isNotEmpty;
    await reveal(find.textContaining('astroalign'));
    check(find.textContaining('astroalign').evaluate().isNotEmpty, 'F15 open-source credits list astroalign (credits page ${creditsOk ? 'opened' : 'missing'})');
    await shot('credits');
    nav.pop();
    await settle(t, 1000);
    reviewCalls.clear();
    await tapOn(find.text(l('Rate this app', '给我们评分')));
    check(reviewCalls.any((c) => c.startsWith('openStoreListing') && c.contains('6811097582')), 'F15 Rate this app opens the App Store page for id 6811097582 ($reviewCalls)');
    await tapOn(find.text(l('Restore purchases', '恢复购买')), 500);
    check(await waitFor(t, () => find.byType(SnackBar).evaluate().isNotEmpty, seconds: 15), 'F15 Restore purchases answers visibly (${snackText()})');
    hideSnack();
    await tapOn(find.text(l('About', '关于')));
    check(find.textContaining('astroalign').evaluate().isNotEmpty, 'F15 About names the projects followed');
    nav.pop();
    await settle(t, 800);
    await tapOn(find.text(l('Privacy policy', '隐私政策')));
    const privacyText = {'en': 'The developer does not collect personal data from this app', 'zh': '开发者不会从本应用收集个人数据', 'zht': '開發者不會從本 App 收集個人資料', 'ja': '開発元はこのアプリから個人データを収集しません', 'ko': '개발자는 이 앱에서 개인정보를 수집하지 않습니다', 'de': 'Der Entwickler erhebt über diese App keine personenbezogenen Daten', 'fr': 'Le développeur ne collecte aucune donnée personnelle via cette app', 'es': 'El desarrollador no recopila datos personales a través de esta app', 'pt': 'O desenvolvedor não coleta dados pessoais por meio deste app', 'it': 'Lo sviluppatore non raccoglie dati personali tramite questa app'};
    check(find.textContaining(privacyText[AppLanguage.effectiveCode]!).evaluate().isNotEmpty, 'F15 privacy policy opens');
    check(find.byKey(const ValueKey('privacy-online')).evaluate().isNotEmpty, 'F15 official privacy link is available');
    nav.pop();
    await settle(t, 800);
    await tapOn(find.text(l('Explore Pro', '了解 Pro')), 1500);
    check(find.byType(PaywallScreen).evaluate().isNotEmpty, 'F15 Explore Pro opens the paywall');
    await shot('paywall');
    await tapOn(find.text(l('Unlock Pro', '解锁 Pro')), 500);
    final bought = await waitFor(t, () => find.byType(SnackBar).evaluate().isNotEmpty, seconds: 25);
    check(bought, 'F15 Unlock Pro answers visibly on the simulator: "${snackText()}"');
    hideSnack();
    await tapOn(find.text(l('Terms of use', '使用条款')));
    check(find.textContaining('stdeula').evaluate().isNotEmpty, 'F15 terms page links Apple\'s EULA');
    nav.pop();
    await settle(t, 800);
    await tapOn(find.byIcon(Icons.close).last);
    // Language.
    await tapOn(find.text(l('Language', '语言')));
    await tapOn(find.text(AppLanguage.label(otherLang)), 2500);
    check(onScreen(lo('Pick photos to stack', '选择照片开始叠加')) || onScreen(lo('Settings', '设置')), 'F15 language switch applies at once');
    await shot('language-switched');
    if (find.byType(SettingsScreen).evaluate().isEmpty) await tapOn(find.byIcon(Icons.settings_outlined).first);
    await tapOn(find.text(lo('Language', '语言')));
    await tapOn(find.text(AppLanguage.label(lang)), 2500);
    check(AppLanguage.override.value == lang, 'F15 language switched back to $lang');
    nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.popUntil((r) => r.isFirst);
    await settle(t);

    // ===== F12 Pro =====
    store.unlockPro(); // what PurchaseService's onUnlocked does after a StoreKit purchase or restore
    await settle(t, 800);
    pickerReply = [cPaths];
    await tapOn(pickBtn, 4000);
    check(find.byType(PaywallScreen).evaluate().isEmpty && onScreen(l('8 frames', '8 张', zht: '8 張', ja: '8 枚', de: '8 Bilder')), 'F12 Pro takes all 8 frames, no paywall');
    final cRef = cSpecs[0];
    final trailMask = <int>[];
    {
      // The trail of frame 4, moved into the reference grid (integer offsets).
      final near = nearStars(cRef, stars);
      final d = cSpecs[3];
      for (var x = 120; x < 840; x += 3) {
        final yc = (100 + (x - 100) * 520 / 760).round();
        final rx = (x - d.dx + cRef.dx).round(), ry = (yc - d.dy + cRef.dy).round();
        if (rx < 12 || ry < 12 || rx >= kW - 12 || ry >= kH - 12) continue;
        if (near[ry * kW + rx] == 0) trailMask.add(ry * kW + rx);
      }
    }
    note('trail sample: ${trailMask.length} background pixels on the satellite trail');
    final trailLift = <StackMode, double>{};
    for (final (mode, label) in [(StackMode.mean, l('Mean', '平均叠加')), (StackMode.median, l('Median', '中值叠加')), (StackMode.kappaSigma, l('Kappa-sigma', 'κ-σ 剪切'))]) {
      if (mode != StackMode.mean) {
        nav.pop();
        await settle(t, 1500);
      }
      await tapOn(find.text(label), 600);
      check(store.mode == mode, 'F12 the "$label" chip selects ${mode.name} (store says ${store.mode.name})');
      final o = await runStack();
      if (o == null || o.mode != mode) {
        final why = find.byType(RunScreen).evaluate().isEmpty
            ? ''
            : find.descendant(of: find.byType(RunScreen), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').join(' | ');
        await shot('run-${mode.name}-unfinished');
        check(false, 'F12 ${mode.name} stack did not finish (outcome mode ${o?.mode.name}; run screen: $why)');
        continue;
      }
      final raw = File(o.rawPath).readAsBytesSync();
      var s = 0.0;
      for (final k in trailMask) {
        s += raw[k * 3 + 1] - skyBg(k % kW - cRef.dx, k ~/ kW - cRef.dy);
      }
      trailLift[mode] = trailMask.isEmpty ? 999 : s / trailMask.length;
      if (mode == StackMode.kappaSigma) await shot('result-kappa-sigma');
    }
    check((trailLift[StackMode.mean] ?? 0) > 12, 'F12 mean keeps the satellite trail (+${trailLift[StackMode.mean]?.toStringAsFixed(1)} over the sky)');
    check((trailLift[StackMode.median] ?? 99).abs() < 3, 'F12 median removes the trail (${trailLift[StackMode.median]?.toStringAsFixed(1)})');
    check((trailLift[StackMode.kappaSigma] ?? 99).abs() < 3, 'F12 kappa-sigma removes the trail (${trailLift[StackMode.kappaSigma]?.toStringAsFixed(1)})');
    // Half resolution.
    nav.pop();
    await settle(t, 1500);
    await tapOn(find.text(l('Half resolution', '半分辨率')), 600);
    final oh = await runStack();
    check(oh != null && oh.width == kW ~/ 2 && oh.height == kH ~/ 2, 'F12 half resolution stacks at ${oh?.width}×${oh?.height}');
    nav.pop();
    await settle(t, 1500);
    // ===== F13 stop =====
    await tapOn(find.text(l('Full resolution', '全分辨率')), 600);
    await tapOn(find.byWidgetPredicate((w) => w is Text && (w.data ?? '') == l('Stack 8 photos', '叠加 8 张', zht: '疊加 8 張', ja: '8 枚を重ねる', de: '8 Fotos stapeln')), 200);
    await waitFor(t, () => find.textContaining(l('Frame 2 of', '第 2 / ', zht: '第 2 / ', ja: '2 / ', de: 'Bild 2 von')).evaluate().isNotEmpty, seconds: 60);
    await tapOn(find.text(l('Stop stacking', '停止叠加')), 300);
    check(onScreen(l('Stopping…', '正在停止…')) || onScreen(l('Stopped', '已停止')), 'F13 Stop answers at once ("Stopping…")');
    await waitFor(t, () => onScreen(l('Back', '返回')), seconds: 120);
    await settle(t, 800);
    check(onScreen(l('Stopped', '已停止')) && find.byType(ResultScreen).evaluate().isEmpty, 'F13 the run stops and says "Stopped"');
    check(find.descendant(of: find.byType(ResidualBars), matching: find.textContaining(l('pending', '待处理', zht: '待處理', ja: '待機', de: 'offen'))).evaluate().isNotEmpty, 'F13 frames already processed stay on screen, the rest marked pending');
    await shot('run-stopped');
    await tapOn(find.text(l('Back', '返回')), 1200);
    check(find.byType(FramesScreen).evaluate().isNotEmpty, 'F13 Back returns to the frame list');
    nav.popUntil((r) => r.isFirst);
    await settle(t);

    // ===== F12 calibration (burst D) =====
    pickerReply = [dPaths];
    await tapOn(pickBtn, 3000);
    await tapOn(find.text(l('Mean', '平均叠加')), 500);
    await tapOn(find.text(l('Calibration · optional', '校准 · 可选')));
    pickerReply = [wrongCal];
    await tapOn(find.text(l('Pick', '选择')).first, 3000);
    check(snackText().contains('800×600') && snackText().contains('960×720'), 'F12 a wrong-size calibration set is refused with both sizes ("${snackText()}")');
    hideSnack();
    pickerReply = [darkPaths];
    await tapOn(find.text(l('Pick', '选择')).first, 3000);
    pickerReply = [flatPaths];
    await tapOn(find.text(l('Pick', '选择')).last, 3000);
    check(find.text(l('3 selected · 960 × 720', '已选 3 张 · 960 × 720', zht: '已選 3 張 · 960 × 720', ja: '3 枚選択 · 960 × 720', de: '3 gewählt · 960 × 720')).evaluate().length == 2, 'F12 3 darks and 3 flats selected');
    await shot('calibration');
    await tapOn(find.text(l('Use these calibration frames', '使用这些校准帧')));
    check(onScreen(l('Calibration · 3 dark · 3 flat', '校准 · 暗场 3 · 平场 3', zht: '校正 · 暗場 3 · 平場 3', ja: '補正 · ダーク 3 · フラット 3', de: 'Kalibrierung · 3 Dark · 3 Flat')), 'F12 the frame list shows the calibration sets');
    final oc = await runStack();
    if (oc != null) {
      final raw = File(oc.rawPath).readAsBytesSync();
      final dRef = dSpecs[0];
      double bgAround(int x, int y) {
        final v = <int>[];
        for (var yy = y - 6; yy <= y + 6; yy += 3) {
          for (var xx = x - 6; xx <= x + 6; xx += 3) {
            if ((xx - x).abs() < 3 && (yy - y).abs() < 3) continue;
            v.add(raw[(yy * kW + xx) * 3 + 1]);
          }
        }
        v.sort();
        return v[v.length ~/ 2].toDouble();
      }

      var worstHot = 0.0;
      for (final (x, y) in hotPixels()) {
        if (x < 10 || y < 10 || x > kW - 10 || y > kH - 10) continue;
        worstHot = math.max(worstHot, raw[(y * kW + x) * 3 + 1] - bgAround(x, y));
      }
      check(worstHot < 15, 'F12 dark calibration removes the hot pixels (worst remaining +${worstHot.toStringAsFixed(0)}; uncalibrated +150)');
      final m = backgroundMask(dRef, stars, 14);
      // Calibrated sky = true sky × mean(vignette): flat across the frame.
      double meanWhere(bool Function(int x, int y) f) {
        var s = 0.0, n = 0;
        for (final k in m) {
          final x = k % kW, y = k ~/ kW;
          if (!f(x, y)) continue;
          s += raw[k * 3 + 1] / skyBg(x - dRef.dx, y - dRef.dy);
          n++;
        }
        return s / math.max(1, n);
      }

      final centre = meanWhere((x, y) => (x - kW / 2).abs() < 120 && (y - kH / 2).abs() < 90);
      final corner = meanWhere((x, y) => x < 160 && y < 130);
      check(centre > 0.5 && (corner / centre) > 0.95 && (corner / centre) < 1.05,
          'F12 flat calibration evens out the vignetting: corner/centre ${(corner / centre).toStringAsFixed(3)} (uncalibrated ${(vignette(80, 65) / vignette(kW / 2, kH / 2)).toStringAsFixed(3)})');
      check(oc.darkFrames == 3 && oc.flatFrames == 3, 'F12 outcome records 3 darks and 3 flats');
      await tapOn(find.text(l('View report', '查看报告')), 1500);
      check(find.textContaining(l('Calibrated with 3 dark and 3 flat frames', '暗场 3 张、平场 3 张', zht: '暗場 3 張、平場 3 張', ja: 'ダーク 3 枚とフラット 3 枚で補正', de: 'Kalibriert mit 3 Darks und 3 Flats')).evaluate().isNotEmpty, 'F12 the report says it was calibrated with 3 darks and 3 flats');
      await shot('report-calibrated');
      nav.pop();
      await settle(t);
    } else {
      final why = find.descendant(of: find.byType(RunScreen), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').join(' | ');
      await shot('run-calibrated-unfinished');
      check(false, 'F12 calibrated stack did not finish (run screen: $why)');
    }
    nav.popUntil((r) => r.isFirst);
    await settle(t, 1500);

    // ===== Persistence =====
    final again = AstroStore();
    await again.load();
    check(again.pro && again.mode == StackMode.mean && again.scale == WorkScale.full && again.stackedCount == store.stackedCount && again.last != null,
        'F12 a fresh start reads back Pro, the last mode/resolution, ${again.stackedCount} stacks and the latest stack');

    debugPrint('E2E SUMMARY: ${failures.isEmpty ? 'ALL PASS' : '${failures.length} FAIL'} (lang $lang)');
    for (final f in failures) {
      debugPrint('E2E FAIL: $f');
    }
    expect(failures, isEmpty);
  });
}
