// PixelLift 1.2 acceptance test (G8e), on the iOS simulator. Every feature
// is driven through the screens a user taps, and every output is opened and
// checked: file format and size, pixels, EXIF / DPI, persisted state, and
// that the words on the result screen say what really happened.
//
// Feature list covered (PLAN.md, store-aso/spec.json, paywall):
//  1. upgrade from a 1.1 data file (history, quota, Pro flag kept)
//  2. free tier: 2x only, 3 a day, corner tag; every Pro gate opens the
//     paywall (4x, 8x, PNG, HEIC, batch, daily limit); paywall buttons
//  3. model packs: ask first, Not now, cancel mid-way, download, SHA-256,
//     resume after a dropped connection, checksum failure, HTTP error
//  4. face restoration: off / Natural / Strong, per-face skip in a group
//  5. colorize, Photo / Art / Document modes, 8x, PNG, HEIC
//  6. capture date and location kept or removed, 300 dpi, print size
//  7. cancel mid-run (button and back), double tap on Start
//  8. batch restore, Stop all
//  9. photos handed in from Shortcuts / the share sheet
// 10. Photos editing + share extensions and the Shortcuts action are in the
//     bundle (they cannot be driven from a Flutter test, see AUDIT-1.2.md)
// 11. Settings: pack rows and removing a pack; state reloads from disk
//
// Synthetic parts, by necessity: Pro is unlocked with store.unlockPro()
// (StoreKit cannot complete a purchase on a CI simulator); the Shortcuts /
// share hand-off is the same platform message the Swift side sends; the
// dropped connection and the corrupt pack come from a local server inside
// the test. Everything else runs the app's real code paths, and the packs
// come from the real host (the app default).
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photolift/core/l10n.dart';
import 'package:photolift/main.dart' as app;
import 'package:photolift/tool/batch_screen.dart';
import 'package:photolift/tool/compare_slider.dart';
import 'package:photolift/tool/lift_screen.dart';
import 'package:photolift/tool/media.dart';
import 'package:photolift/tool/models.dart';
import 'package:photolift/tool/native_upscaler.dart';
import 'package:photolift/tool/packs.dart';
import 'package:photolift/tool/pro.dart';
import 'package:photolift/tool/result_screen.dart';
import 'package:photolift/tool/store.dart';
import 'package:photolift/tool/ui/settings_screen.dart';
import 'package:photolift/tool/upscaler.dart';

import 'demo_photo.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');
const serverRoot = 'http://127.0.0.1:8765/';

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<Uint8List> fetch(String url) async {
  final c = HttpClient();
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close();
    final b = BytesBuilder();
    await for (final chunk in r) {
      b.add(chunk);
    }
    return b.takeBytes();
  } finally {
    c.close();
  }
}

/// RGBA pixels of any file the iOS codecs read (JPEG, PNG, HEIC).
class Px {
  Px(this.w, this.h, this.rgba);
  final int w, h;
  final Uint8List rgba;
  int at(int x, int y, int c) => rgba[(y * w + x) * 4 + c];
  double lum(int x, int y) => 0.299 * at(x, y, 0) + 0.587 * at(x, y, 1) + 0.114 * at(x, y, 2);
}

Future<Px?> decode(String path) async {
  try {
    final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
    final f = await codec.getNextFrame();
    final bd = await f.image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return Px(f.image.width, f.image.height, bd!.buffer.asUint8List());
  } catch (e) {
    debugPrint('decode $path: $e');
    return null;
  }
}

/// Mean absolute RGB difference inside the normalised rect [x, y, w, h].
double regionDiff(Px a, Px b, List<double> r) {
  if (a.w != b.w || a.h != b.h) return -1;
  final x0 = (r[0] * a.w).floor().clamp(0, a.w - 1), y0 = (r[1] * a.h).floor().clamp(0, a.h - 1);
  final x1 = ((r[0] + r[2]) * a.w).ceil().clamp(x0 + 1, a.w), y1 = ((r[1] + r[3]) * a.h).ceil().clamp(y0 + 1, a.h);
  var d = 0.0, n = 0;
  for (var y = y0; y < y1; y += 2) {
    for (var x = x0; x < x1; x += 2) {
      for (var c = 0; c < 3; c++) {
        d += (a.at(x, y, c) - b.at(x, y, c)).abs();
      }
      n++;
    }
  }
  return n == 0 ? 0 : d / n;
}

double chroma(Px p) {
  var s = 0.0, n = 0;
  for (var y = 0; y < p.h; y += 4) {
    for (var x = 0; x < p.w; x += 4) {
      s += (p.at(x, y, 0) - p.at(x, y, 1)).abs() + (p.at(x, y, 1) - p.at(x, y, 2)).abs();
      n++;
    }
  }
  return s / n;
}

/// Shrinks a normalised box around its centre.
List<double> inner(List<double> b, double f) =>
    [b[0] + b[2] * (1 - f) / 2, b[1] + b[3] * (1 - f) / 2, b[2] * f, b[3] * f];

/// DPI a JPEG declares in its JFIF header, or null.
int? jfifDpi(Uint8List b) {
  var i = 2;
  while (i + 18 < b.length && i < 65536) {
    if (b[i] != 0xFF) return null;
    final m = b[i + 1];
    final len = (b[i + 2] << 8) | b[i + 3];
    if (m == 0xE0 && String.fromCharCodes(b.sublist(i + 4, i + 8)) == 'JFIF') {
      return b[i + 11] == 1 ? (b[i + 12] << 8) | b[i + 13] : null;
    }
    if (m == 0xDA) return null;
    i += 2 + len;
  }
  return null;
}

/// DPI a PNG declares in its pHYs chunk, or null.
int? pngDpi(Uint8List b) {
  var i = 8;
  while (i + 12 < b.length) {
    final len = ByteData.sublistView(b, i, i + 4).getUint32(0);
    final type = String.fromCharCodes(b.sublist(i + 4, i + 8));
    if (type == 'pHYs' && b[i + 16] == 1) {
      return (ByteData.sublistView(b, i + 8, i + 12).getUint32(0) * 0.0254).round();
    }
    if (type == 'IDAT') return null;
    i += 12 + len;
  }
  return null;
}

String expectedPrint(int w, int h) {
  String f(double v) => v >= 10 ? v.round().toString() : v.toStringAsFixed(1);
  final wi = w / 300, hi = h / 300;
  return '${f(wi)} × ${f(hi)} in · ${f(wi * 2.54)} × ${f(hi * 2.54)} cm';
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PixelLift 1.2 acceptance', timeout: const Timeout(Duration(minutes: 60)), (t) async {
    final failures = <String>[];
    void check(bool ok, String what) {
      debugPrint('${ok ? 'PASS' : 'FAIL'} $what');
      if (!ok) failures.add(what);
    }

    var shotNo = 0;
    Future<void> shot(String name) async {
      shotNo++;
      await binding.takeScreenshot('e2e-${shotNo.toString().padLeft(2, '0')}-$name');
    }

    // ---- 0. A data file exactly as 1.1 wrote it, before the app starts.
    await AppLanguage.set(lang);
    final docs = await getApplicationDocumentsDirectory();
    final lifted = Directory('${docs.path}/lifted')..createSync(recursive: true);
    final demo = img.decodeJpg(base64Decode(demoPhotoBase64))!;
    final small = img.copyResize(demo, width: 200, height: 150);
    const oldId = '1733000000000-1';
    File('${lifted.path}/src_$oldId.jpg').writeAsBytesSync(img.encodeJpg(small, quality: 90), flush: true);
    File('${lifted.path}/out_$oldId.jpg')
        .writeAsBytesSync(img.encodeJpg(img.copyResize(small, width: 400, height: 300), quality: 90), flush: true);
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final today = '${now.year}-${two(now.month)}-${two(now.day)}';
    File('${docs.path}/photolift.json').writeAsStringSync(jsonEncode({
      'pro': false,
      'useGpu': true,
      'defaultDenoise': 1,
      'quota': {'used': 2, 'day': today},
      'eta': {'ncnn-cpu': 0.9},
      'lastEngine': 'ncnn-cpu',
      'history': [
        {
          'id': oldId,
          'sourceName': 'src_$oldId.jpg',
          'outputName': 'out_$oldId.jpg',
          'scale': 2,
          'denoise': 1,
          'createdAt': '2026-11-30T10:00:00.000',
          'inWidth': 200,
          'inHeight': 150,
          'outWidth': 400,
          'outHeight': 300,
          'engine': 'ncnn-cpu',
          'elapsedMs': 4200,
          'tagged': true,
        }
      ],
    }));

    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    final runner = app.tool.runner;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    final packs = PackManager.instance;
    await packs.init();
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    final dir = await getTemporaryDirectory();
    final support = await getApplicationSupportDirectory();

    // ---- helpers
    Finder text(String s) => find.text(s);
    Finder has(String s) => find.textContaining(s);
    Future<bool> reveal(Finder f) async {
      for (final delta in [250.0, -250.0]) {
        if (f.evaluate().isNotEmpty) break;
        try {
          await t.scrollUntilVisible(f, delta, scrollable: find.byType(Scrollable).first, maxScrolls: 30);
        } catch (_) {}
      }
      if (f.evaluate().isEmpty) return false;
      await t.ensureVisible(f.first);
      await settle(t, 500);
      return true;
    }

    Future<bool> visible(String s) => reveal(has(s));
    Finder switchFor(String title) => find.descendant(
        of: find.ancestor(of: text(title), matching: find.byType(Row)).first, matching: find.byType(Switch));
    Future<void> setSwitch(String title, bool on) async {
      if (!await reveal(text(title))) {
        check(false, 'switch "$title" is on screen');
        return;
      }
      if (t.widget<Switch>(switchFor(title)).value != on) {
        await t.tap(switchFor(title));
        await settle(t, 1200);
      }
    }

    Future<void> tapText(String s) async {
      if (!await reveal(text(s))) {
        check(false, '"$s" is on screen');
        return;
      }
      await t.tap(text(s).first);
      await settle(t, 900);
    }

    void clearSnacks() {
      for (final e in find.byType(ScaffoldMessenger).evaluate()) {
        final st = (e as StatefulElement).state;
        if (st is ScaffoldMessengerState) st.clearSnackBars();
      }
    }

    Future<void> home() async {
      nav.popUntil((r) => r.isFirst);
      clearSnacks();
      await settle(t, 1200);
    }

    Future<void> toTop() async {
      for (var i = 0; i < 6; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, 600), warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 100));
      }
      await settle(t, 800);
    }

    Future<String> waitSnack(String not) async {
      for (var i = 0; i < 250; i++) {
        await t.pump(const Duration(milliseconds: 100));
        final msg = find.descendant(of: find.byType(SnackBar), matching: find.byType(Text)).evaluate()
            .map((e) => (e.widget as Text).data ?? '').join(' ');
        if (msg.isNotEmpty && msg != not) return msg;
      }
      return '';
    }

    Future<void> section(String name, Future<void> Function() body) async {
      debugPrint('== $name');
      try {
        await body();
      } catch (e, st) {
        check(false, '$name threw: $e');
        debugPrint('$st');
        try {
          await shot('crash-$name');
        } catch (_) {}
      }
      // Leave dialogs / sheets / pages behind for the next section.
      for (var i = 0; i < 4 && find.byType(AlertDialog).evaluate().isNotEmpty; i++) {
        nav.pop();
        await settle(t, 600);
      }
      await home();
    }

    Future<void> openLift(PickedPhoto p) async {
      nav.push(MaterialPageRoute(builder: (_) => LiftScreen(photo: p, store: store, runner: runner)));
      await settle(t, 3000);
      clearSnacks();
    }

    /// Taps Start on the open setup page and waits for the result page.
    Future<LiftRecord?> start(String name, {int maxSec = 420, bool doubleTap = false}) async {
      final before = store.history.length;
      clearSnacks();
      await t.pump();
      await t.tap(find.byIcon(Icons.arrow_forward));
      if (doubleTap) await t.tap(find.byIcon(Icons.arrow_forward), warnIfMissed: false);
      for (var i = 0; i < maxSec * 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
        if (find.byType(ResultScreen).evaluate().isNotEmpty || find.byType(AlertDialog).evaluate().isNotEmpty) break;
      }
      await settle(t, 2500);
      if (find.byType(AlertDialog).evaluate().isNotEmpty) {
        final msgs = find.descendant(of: find.byType(AlertDialog), matching: find.byType(Text)).evaluate()
            .map((e) => (e.widget as Text).data).join(' / ');
        await shot('$name-error');
        check(false, '$name: run failed: $msgs');
        return null;
      }
      final ok = find.byType(ResultScreen).evaluate().isNotEmpty && store.history.length == before + 1;
      check(ok, '$name: finished, result page open, one history entry added (${store.history.length - before})');
      await shot(name);
      return ok ? store.history.first : null;
    }

    Future<PickedPhoto> save(String name, img.Image im, {bool png = false}) async {
      final p = '${dir.path}/$name';
      await File(p).writeAsBytes(png ? img.encodePng(im) : img.encodeJpg(im, quality: 92), flush: true);
      return PickedPhoto(path: p, width: im.width, height: im.height);
    }

    String outPath(LiftRecord r) => store.outputPath(r);
    final engineLabel = EngineKind.coreml.label;
    final faceTitle = tr(zh: '修复人脸', en: 'Restore faces', zht: '修復人臉');
    final colorTitle = tr(zh: '黑白照片上色', en: 'Colorize black & white', zht: '黑白照片上色');
    final keepTitle = tr(zh: '保留拍摄日期和地点', en: 'Keep date and location', zht: '保留拍攝日期和地點');
    final alsoDone = tr(zh: '额外处理', en: 'Also done', zht: '額外處理');
    final printLabel = tr(zh: '可清晰打印', en: 'Prints sharp up to', zht: '可清晰列印');
    String facesWord(int f) => tr(zh: '修复 $f 张脸', en: '$f face${f == 1 ? '' : 's'} restored', zht: '修復 $f 張臉');
    String quotaWord(int r) => tr(zh: '今天还剩 $r/3 张', en: '$r of 3 free left today', zht: '今天還剩 $r/3 張');
    final tagNote = tr(zh: '右下角有一个小小的 PixelLift 标签', en: 'A small PixelLift tag sits in the bottom-right corner', zht: '右下角有一個小小的 PixelLift 標籤');

    /// Result-page wording against the record and the file.
    Future<void> resultWords(String name, LiftRecord r, {String? extra, bool tagged = false}) async {
      check(await visible('${r.outWidth} × ${r.outHeight} · ${r.format.label}'), '$name: page says "${r.outWidth} × ${r.outHeight} · ${r.format.label}"');
      check(await visible(printLabel) && await visible(expectedPrint(r.outWidth, r.outHeight)),
          '$name: "$printLabel ${expectedPrint(r.outWidth, r.outHeight)}" shown');
      check(await visible(engineLabel), '$name: engine "$engineLabel" shown');
      if (extra != null) {
        check(await visible(extra), '$name: "$alsoDone" says "$extra"');
      } else {
        check(!await visible(alsoDone), '$name: no "$alsoDone" row (nothing extra was done)');
      }
      check(await visible(tagNote) == tagged, '$name: corner-tag note ${tagged ? 'shown' : 'absent'}');
    }

    // Inputs.
    final smallP = await save('small.jpg', small);
    final faceBytes = await fetch('${serverRoot}test/face.png');
    final faceFull = img.decodeImage(faceBytes)!;
    final faceFullP = await save('face_full.png', faceFull, png: true);
    // Full size: Vision's landmarks on the 520-px copy's small faces were unreliable.
    final faceSmall = faceFull;
    final faceP = await save('face.jpg', faceSmall);

    // ================= 1. Upgrade from 1.1
    await section('upgrade', () async {
      check(store.history.length == 1 && store.history.first.id == oldId, 'upgrade: 1.1 history entry loaded (${store.history.length})');
      final r = store.history.isEmpty ? null : store.history.first;
      check(r != null && r.mode == LiftMode.photo && r.faces == 0 && !r.colorized && r.format == OutputFormat.jpeg,
          'upgrade: new fields default for the old entry');
      check(!store.pro && store.remainingToday() == 1, 'upgrade: quota kept (${store.remainingToday()} left)');
      check(await visible(quotaWord(1)), 'upgrade: home says "${quotaWord(1)}"');
      await shot('home-after-upgrade');
      if (r != null) {
        nav.push(MaterialPageRoute(builder: (_) => ResultScreen(record: r, store: store, fresh: false)));
        await settle(t, 2500);
        check(find.byType(CompareSlider).evaluate().isNotEmpty && await visible('400 × 300'), 'upgrade: old result opens with its before/after');
        check(await visible(EngineKind.ncnnCpu.label), 'upgrade: old engine label kept');
        await shot('old-result');
      }
    });

    // ================= 2. Free-tier gates
    Future<void> paywallOpened(String gate, String reasonPart) async {
      await settle(t, 1500);
      final open = find.byType(PaywallScreen).evaluate().isNotEmpty;
      check(open, '$gate: paywall opens');
      if (open) {
        check(has(reasonPart).evaluate().isNotEmpty, '$gate: paywall explains why ("$reasonPart")');
        await t.tap(find.byIcon(Icons.close).last);
        await settle(t, 1200);
      }
    }

    await section('free-gates', () async {
      await openLift(smallP);
      check(await visible('400 × 300 · 0.12 MP'), 'free: output size row 400 × 300 at 2x');
      await tapText('4× · Pro');
      await paywallOpened('4x', tr(zh: '4x 放大是 Pro 功能', en: '4x upscaling is a Pro feature', zht: '4x 放大是 Pro 功能'));
      await tapText('8× · Pro');
      await paywallOpened('8x', tr(zh: '8x 放大是 Pro 功能', en: '8x upscaling is a Pro feature', zht: '8x 放大是 Pro 功能'));
      await tapText('PNG · Pro');
      await paywallOpened('PNG', tr(zh: 'PNG(无损)和 HEIC 输出是 Pro 功能', en: 'PNG (lossless) and HEIC output are Pro features', zht: 'PNG（無損）和 HEIC 輸出是 Pro 功能'));
      await tapText('HEIC · Pro');
      await paywallOpened('HEIC', tr(zh: 'PNG(无损)和 HEIC 输出是 Pro 功能', en: 'PNG (lossless) and HEIC output are Pro features', zht: 'PNG（無損）和 HEIC 輸出是 Pro 功能'));
      check(await visible('400 × 300 · 0.12 MP'), 'free: closing the paywall leaves 2x JPEG selected');
      await home();

      // The paywall itself: what Pro adds, price, buy, restore.
      nav.push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => PaywallScreen(store: store)));
      await settle(t, 2500);
      await shot('paywall');
      for (final b in [
        tr(zh: '以 4 倍尺寸修复', en: 'Restore at 4× size', zht: '以 4 倍尺寸修復'),
        tr(zh: '不再受每日限制', en: 'Leave the daily limit behind', zht: '不再受每日限制'),
        tr(zh: '画面保持干净', en: 'Keep the image clean', zht: '畫面保持乾淨'),
        tr(zh: '8 倍、批量、无损导出', en: '8×, batches and lossless export', zht: '8 倍、批次、無損匯出'),
        tr(zh: '在「照片」里直接修复', en: 'Restore right inside Photos', zht: '在「照片」裡直接修復'),
      ]) {
        check(await visible(b), 'paywall lists "$b"');
      }
      check(await visible(r'$') || await visible('¥') || await visible('US'), 'paywall shows a price');
      await tapText(tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro'));
      final buyNotice = await waitSnack('');
      check(buyNotice.isNotEmpty && !store.pro, 'Unlock Pro without a purchasable product says so ("$buyNotice"), Pro stays off');
      await shot('paywall-buy-notice');
      clearSnacks();
      await settle(t, 600);
      await tapText(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買'));
      final looking = tr(zh: '正在查找已购记录…', en: 'Looking for past purchases…', zht: '正在尋找購買紀錄…');
      await settle(t, 600);
      check(has(looking).evaluate().isNotEmpty, 'Restore purchases answers at once ("$looking")');
      // The outcome depends on Apple's sandbox answering the simulator; wait
      // for it, and report what came back.
      final restoreNotice = await waitSnack(looking);
      debugPrint('restore outcome: "$restoreNotice"');
      check(!store.pro, 'Restore with nothing bought leaves Pro off');
      await shot('paywall-restore-notice');
      await home();

      // Batch link on home.
      clearSnacks();
      await settle(t, 400);
      await t.tap(has(tr(zh: '批量修复 · Pro', en: 'Batch restore · Pro', zht: '批次修復 · Pro')));
      await paywallOpened('batch', tr(zh: '批量修复是 Pro 功能', en: 'Batch restore is a Pro feature', zht: '批次修復是 Pro 功能'));
    });

    // ================= 3. A free run: 2x, JPEG, tag, quota
    LiftRecord? freeRec;
    await section('free-run', () async {
      await openLift(smallP);
      freeRec = await start('free-2x');
      final r = freeRec;
      if (r == null) return;
      final b = File(outPath(r)).readAsBytesSync();
      final px = await decode(outPath(r));
      check(b[0] == 0xFF && b[1] == 0xD8 && px?.w == 400 && px?.h == 300, 'free: JPEG 400x300 written (${px?.w}x${px?.h})');
      check(r.tagged && r.scale == 2 && r.engine == EngineKind.coreml, 'free: 2x on Core ML, tagged');
      check(jfifDpi(b) == 300 || (img.decodeJpgExif(b)?.imageIfd['XResolution']?.toString() ?? '').contains('300'),
          'free: JPEG declares 300 dpi (jfif ${jfifDpi(b)})');
      await resultWords('free', r, tagged: true);
      check(await visible(tr(zh: '修复完成', en: 'Restored photo', zht: '修復完成')), 'free: title says restored');
      check(store.remainingToday() == 0, 'free: quota used (${store.remainingToday()} left)');
      await home();
      check(await visible(quotaWord(0)), 'free: home says "${quotaWord(0)}"');
      await shot('home-quota-used');
      // Fourth photo of the day.
      await openLift(smallP);
      final before = store.history.length;
      await t.tap(find.byIcon(Icons.arrow_forward));
      await paywallOpened('daily limit', tr(zh: '免费额度已用完', en: 'free photos are used up', zht: '免費額度已用完'));
      check(store.history.length == before, 'daily limit: nothing processed');
    });

    // ================= 4. Model packs from the real host (as a free user)
    await section('packs', () async {
      for (final f in PackFeature.values) {
        if (packs.installed(f)) await packs.remove(f);
      }
      check(packs.supported, 'packs supported on iOS');
      await openLift(faceP);
      await shot('setup-before-packs');
      final size = formatMB(packs.spec(PackFeature.faces)!.bytes);
      check(size == '88.3 MB', 'pack size shown in decimal MB like the listing ("$size", listing says 88 MB)');
      await reveal(text(faceTitle));
      check(has('${tr(zh: '需下载', en: 'download', zht: '需下載')} $size').evaluate().isNotEmpty, 'switch row says the download size before asking');
      await t.tap(switchFor(faceTitle));
      await settle(t, 1500);
      check(has(size).evaluate().isNotEmpty && packs.state(PackFeature.faces).phase == PackPhase.absent,
          'ask first: prompt shows $size, nothing downloading yet');
      await shot('download-prompt');
      await t.tap(has(tr(zh: '以后再说', en: 'Not now', zht: '以後再說')));
      await settle(t, 1200);
      check(packs.active == null && !packs.installed(PackFeature.faces) && !t.widget<Switch>(switchFor(faceTitle)).value,
          'Not now: no download, switch stays off');

      await reveal(text(faceTitle));
      await t.tap(switchFor(faceTitle));
      await settle(t, 1200);
      await t.tap(has(tr(zh: '下载 ·', en: 'Download ·', zht: '下載 ·')));
      for (var i = 0; i < 600 && packs.state(PackFeature.faces).received < 8 << 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final got = packs.state(PackFeature.faces).received;
      check(got > 0 && has(' / $size').evaluate().isNotEmpty, 'download sheet shows progress (${formatMB(got)} / $size)');
      await shot('downloading');
      await t.tap(has(tr(zh: '取消下载', en: 'Cancel download', zht: '取消下載')));
      final t0 = DateTime.now();
      for (var i = 0; i < 100 && packs.active != null; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final stopMs = DateTime.now().difference(t0).inMilliseconds;
      await settle(t, 800);
      final staging = Directory('${support.path}/packs/.staging');
      final left = await staging.exists() && (await staging.list(recursive: true).where((e) => e is File).toList()).isNotEmpty;
      check(packs.active == null && stopMs < 5000 && !left && !packs.installed(PackFeature.faces),
          'Cancel stops at once (${stopMs}ms) and removes the partial files');
      check(has(tr(zh: '已取消下载', en: 'Download cancelled', zht: '已取消下載')).evaluate().isNotEmpty, 'Cancel: toast says cancelled');
      check(!t.widget<Switch>(switchFor(faceTitle)).value, 'Cancel: switch stays off');

      await reveal(text(faceTitle));
      await t.tap(switchFor(faceTitle));
      await settle(t, 1200);
      await t.tap(has(tr(zh: '下载 ·', en: 'Download ·', zht: '下載 ·')));
      for (var i = 0; i < 3000 && !packs.installed(PackFeature.faces); i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await settle(t, 2000);
      check(packs.installed(PackFeature.faces) && t.widget<Switch>(switchFor(faceTitle)).value, 'faces pack installed, switch turns on');
      await toTop();
      check(find.byIcon(Icons.check_circle).evaluate().length == 3, 'face boxes drawn on the preview once faces are on (${find.byIcon(Icons.check_circle).evaluate().length})');
      await shot('setup-faces-on');

      await setSwitch(colorTitle, true);
      await t.tap(has(tr(zh: '下载 ·', en: 'Download ·', zht: '下載 ·')));
      for (var i = 0; i < 3000 && !packs.installed(PackFeature.color); i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await settle(t, 2000);
      check(packs.installed(PackFeature.color) && t.widget<Switch>(switchFor(colorTitle)).value, 'colour pack installed, switch turns on');

      // Independent SHA-256 of what landed on disk.
      for (final f in PackFeature.values) {
        var ok = true;
        for (final file in packs.spec(f)!.files) {
          final fl = File('${support.path}/packs/${f.id}.mlpackage/${file.path}');
          ok &= await fl.exists() && sha256.convert(await fl.readAsBytes()).toString() == file.sha256;
        }
        check(ok, '${f.id}: every installed file matches the manifest SHA-256');
      }
    });

    // ================= 5. Pro
    store.unlockPro(); // synthetic: StoreKit cannot complete a purchase here
    await section('pro', () async {
      nav.push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => PaywallScreen(store: store)));
      await settle(t, 2000);
      check(await visible(tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖')), 'paywall says Pro is unlocked');
      await home();
      check(has(quotaWord(0)).evaluate().isEmpty, 'Pro: home no longer shows the daily quota');
    });

    // ================= 6. Faces: off / Natural / Strong
    LiftRecord? plain, natural, strong;
    await section('faces', () async {
      await openLift(faceP);
      await setSwitch(faceTitle, false);
      plain = await start('faces-off');
      if (plain != null) await resultWords('faces off', plain!);
      await home();

      await openLift(faceP);
      check(t.widget<Switch>(switchFor(faceTitle)).value, 'faces default on once the model is installed');
      check(find.descendant(of: find.ancestor(of: text(tr(zh: '修复力度', en: 'Strength', zht: '修復力度')), matching: find.byType(Row)).first,
              matching: text(tr(zh: '自然', en: 'Natural', zht: '自然'))).evaluate().isNotEmpty,
          'strength defaults to "Natural"');
      natural = await start('faces-natural');
      if (natural != null) {
        check(natural!.faces >= 1, 'Natural: faces restored (${natural!.faces})');
        await resultWords('faces natural', natural!, extra: facesWord(natural!.faces));
      }
      await home();

      await openLift(faceP);
      await reveal(find.byType(Slider));
      // The Cupertino slider only takes a drag that starts on its thumb:
      // 0.5 on a 0.2-1.0 track sits 37.5 % along it.
      final sr = t.getRect(find.byType(Slider));
      await t.dragFrom(Offset(sr.left + 14 + 0.375 * (sr.width - 28), sr.center.dy), Offset(sr.width, 0));
      await settle(t, 800);
      await reveal(text(tr(zh: '修复力度', en: 'Strength', zht: '修復力度')));
      check(find.descendant(of: find.ancestor(of: text(tr(zh: '修复力度', en: 'Strength', zht: '修復力度')), matching: find.byType(Row)).first,
              matching: text(tr(zh: '强', en: 'Strong', zht: '強'))).evaluate().isNotEmpty,
          'slider to the right reads "Strong"');
      await shot('setup-strong');
      strong = await start('faces-strong');
      await home();

      final boxes = await NativeUpscaler.detectFaces(faceP.path);
      check(boxes.isNotEmpty, 'faces found in the portrait (${boxes.length})');
      if (plain != null && natural != null && strong != null && boxes.isNotEmpty) {
        final a = await decode(outPath(plain!)), n = await decode(outPath(natural!)), s = await decode(outPath(strong!));
        var dn = 0.0, ds = 0.0;
        for (final b in boxes) {
          dn += regionDiff(a!, n!, inner(b, 0.6));
          ds += regionDiff(a, s!, inner(b, 0.6));
        }
        dn /= boxes.length;
        ds /= boxes.length;
        final whole = regionDiff(a!, n!, [0, 0, 1, 1]);
        check(dn > 1.0, 'Natural visibly changes the faces (mean diff inside face boxes ${dn.toStringAsFixed(2)}; whole frame ${whole.toStringAsFixed(2)})');
        check(ds > dn * 1.3, 'Strong changes the faces more than Natural (${ds.toStringAsFixed(2)} > ${dn.toStringAsFixed(2)})');
        // Crops of the two biggest faces (source, off, Natural, Strong), to look at.
        Uint8List crop(String path, List<double> b, {int? upTo}) {
          var im = img.decodeImage(File(path).readAsBytesSync())!;
          if (upTo != null) im = img.copyResize(im, width: upTo, interpolation: img.Interpolation.nearest);
          final x = (b[0] * im.width).round(), y = (b[1] * im.height).round();
          final c = img.copyCrop(im, x: x, y: y, width: (b[2] * im.width).round(), height: (b[3] * im.height).round());
          return img.encodePng(c);
        }

        final outW = plain!.outWidth;
        final rows = [
          for (final b in boxes.take(2))
            [crop(faceP.path, b, upTo: outW), crop(outPath(plain!), b), crop(outPath(natural!), b), crop(outPath(strong!), b)],
        ];
        nav.push(MaterialPageRoute(
          builder: (_) => Scaffold(
            body: SafeArea(
              child: Column(children: [
                const Row(children: [
                  Expanded(child: Text('source', textAlign: TextAlign.center)),
                  Expanded(child: Text('faces off', textAlign: TextAlign.center)),
                  Expanded(child: Text('Natural', textAlign: TextAlign.center)),
                  Expanded(child: Text('Strong', textAlign: TextAlign.center)),
                ]),
                for (final r in rows)
                  Expanded(
                    child: Row(children: [
                      for (final c in r) Expanded(child: Image.memory(c, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                    ]),
                  ),
              ]),
            ),
          ),
        ));
        await settle(t, 1500);
        await shot('face-crops-off-natural-strong');
      }
    });

    String? fullOffPath;
    // ================= 6b. Same portrait through both engines (artefact hunt)
    await section('engine-check', () async {
      final eng = await runner.engine();
      Future<String?> one(String engine) async {
        try {
          final r = await eng.run(UpscaleRequest(
              jobId: 'eng-$engine', inputPath: faceP.path, outputPath: '${dir.path}/eng_$engine.png', scale: 2,
              denoise: DenoiseLevel.light, useGpu: false, tag: false, forceEngine: engine,
              options: const LiftOptions(format: OutputFormat.png)));
          debugPrint('engine $engine -> ${r.engine.wire} ${r.outWidth}x${r.outHeight} ${r.elapsedMs} ms');
          return r.outputPath;
        } catch (e) {
          check(false, 'engine $engine ran ($e)');
          return null;
        }
      }

      final cm = await one('coreml'), nc = await one('ncnn');
      if (cm == null || nc == null) return;
      final a = (await decode(cm))!, b = (await decode(nc))!;
      final boxes = await NativeUpscaler.detectFaces(faceP.path);
      final whole = regionDiff(a, b, [0, 0, 1, 1]);
      final faces = [for (final bx in boxes) regionDiff(a, b, bx)];
      final fs = faces.map((v) => v.toStringAsFixed(2)).join(', ');
      debugPrint('engine-check: mean abs diff whole ${whole.toStringAsFixed(2)}, faces $fs');
      check(faces.isNotEmpty && faces.every((v) => v < 4), 'Core ML and ncnn agree on the faces (mean abs diff $fs; whole ${whole.toStringAsFixed(2)})');
      Uint8List crop(String path, List<double> bx, {int? upTo}) {
        var im = img.decodeImage(File(path).readAsBytesSync())!;
        if (upTo != null) im = img.copyResize(im, width: upTo, interpolation: img.Interpolation.nearest);
        final x = (bx[0] * im.width).round(), y = (bx[1] * im.height).round();
        return img.encodePng(img.copyCrop(im, x: x, y: y, width: (bx[2] * im.width).round(), height: (bx[3] * im.height).round()));
      }

      final rows = [for (final bx in boxes.take(3)) [crop(faceP.path, bx, upTo: a.w), crop(cm, bx), crop(nc, bx)]];
      nav.push(MaterialPageRoute(
        builder: (_) => Scaffold(
          body: SafeArea(
            child: Column(children: [
              const Row(children: [
                Expanded(child: Text('source', textAlign: TextAlign.center)),
                Expanded(child: Text('Core ML', textAlign: TextAlign.center)),
                Expanded(child: Text('ncnn', textAlign: TextAlign.center)),
              ]),
              for (final r in rows)
                Expanded(
                  child: Row(children: [
                    for (final c in r) Expanded(child: Image.memory(c, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                  ]),
                ),
            ]),
          ),
        ),
      ));
      await settle(t, 1500);
      await shot('engine-crops-coreml-ncnn');

      // Face restoration must stay on the faces: the full portrait at 2x,
      // faces on vs off, compared on the dress and floor (no faces there).
      const ch = MethodChannel('photolift/upscale');
      Future<Map<String, dynamic>?> raw(bool faces, String name, [String? input]) => ch.invokeMapMethod<String, dynamic>('upscale', {
            'jobId': 'raw-$name', 'inputPath': input ?? faceFullP.path, 'outputPath': '${dir.path}/raw_$name.png', 'scale': 2,
            'model': DenoiseLevel.light.modelKey, 'useGpu': false, 'tag': false, 'tagText': 'PixelLift',
            'maxOutPixels': 24000000, 'maxOutLongEdge': 8192,
            ...LiftOptions(faces: faces, format: OutputFormat.png).toWire(),
          });
      final off = await raw(false, 'off'), on = await raw(true, 'on');
      fullOffPath = off?['outputPath'] as String?;
      debugPrint('full portrait faces: ${on?['faces']} restored, ${on?['facesRejected']} skipped, '
          'kept ${on?['faceInfo']}, skipped ${on?['faceRejectedInfo']}');
      final gr = await raw(true, 'group', (await save('group_raw.png', () {
        final h = img.Image.from(faceFull);
        final g = img.Image(width: h.width * 2, height: h.height);
        img.compositeImage(g, h, dstX: 0, dstY: 0);
        img.compositeImage(g, img.flipHorizontal(img.Image.from(h)), dstX: h.width, dstY: 0);
        return g;
      }(), png: true)).path);
      debugPrint('group faces (raw): ${gr?['faces']} restored, ${gr?['facesRejected']} skipped, kept ${gr?['faceInfo']}, skipped ${gr?['faceRejectedInfo']}');
      final sm = await raw(true, 'small', (await save('face_520.jpg', img.copyResize(faceFull, width: 520))).path);
      debugPrint('small portrait faces: ${sm?['faces']} restored, ${sm?['facesRejected']} skipped, '
          'kept ${sm?['faceInfo']}, skipped ${sm?['faceRejectedInfo']}');
      check((on?['faces'] as int? ?? 0) == 3, 'all 3 faces of the portrait are restored (${on?['faces']})');
      if (off != null && on != null) {
        final x = (await decode(off['outputPath'] as String))!, y = (await decode(on['outputPath'] as String))!;
        final below = regionDiff(x, y, [0, 0.62, 1, 0.38]), whole = regionDiff(x, y, [0, 0, 1, 1]);
        check(below < 0.5 && whole < 2.5,
            'face restoration stays on the faces (dress / floor diff ${below.toStringAsFixed(2)}, whole ${whole.toStringAsFixed(2)}, ${on['faces']} faces)');
      } else {
        check(false, 'full portrait runs with faces on and off');
      }
    });

    // ================= 7. Group photo: skip one face
    await section('face-skip', () async {
      final half = img.Image.from(faceSmall);
      final group = img.Image(width: half.width * 2, height: half.height);
      img.compositeImage(group, half, dstX: 0, dstY: 0);
      img.compositeImage(group, img.flipHorizontal(img.Image.from(half)), dstX: half.width, dstY: 0);
      final gP = await save('group.jpg', group);
      final boxes = await NativeUpscaler.detectFaces(gP.path);
      debugPrint('group faces: $boxes');
      check(boxes.length >= 2, 'group: several faces found (${boxes.length})');
      await openLift(gP);
      await setSwitch(faceTitle, false);
      final base = await start('group-faces-off');
      await home();
      await openLift(gP);
      await toTop();
      final n = boxes.length;
      check(await visible(tr(zh: '修复 $n / $n 张脸', en: '$n of $n faces', zht: '修復 $n / $n 張臉')), 'group: row says all $n faces will be restored');
      await toTop();
      // Tap the face the test's own detection lists second: match the
      // on-screen boxes to it through the preview's cover mapping.
      final prev = t.getRect(find.byType(AspectRatio).first);
      final sc = math.max(prev.width / gP.width, prev.height / gP.height);
      final ox = prev.left + (prev.width - gP.width * sc) / 2, oy = prev.top + (prev.height - gP.height * sc) / 2;
      final icons = find.byIcon(Icons.check_circle);
      var pick = 0;
      var best = double.infinity;
      for (var i = 0; i < icons.evaluate().length; i++) {
        final r = t.getRect(find.ancestor(of: icons.at(i), matching: find.byType(AnimatedContainer)).first);
        final nx = (r.left - ox) / (gP.width * sc), ny = (r.top - oy) / (gP.height * sc);
        final d = (nx - boxes[1][0]).abs() + (ny - boxes[1][1]).abs();
        if (d < best) {
          best = d;
          pick = i;
        }
      }
      check(best < 0.02, 'group: on-screen face box matches the detected face (off by ${best.toStringAsFixed(3)})');
      await t.tap(icons.at(pick));
      await settle(t, 800);
      check(await visible(tr(zh: '修复 ${n - 1} / $n 张脸', en: '${n - 1} of $n faces', zht: '修復 ${n - 1} / $n 張臉')), 'group: tapping a face drops it from the count');
      await toTop();
      check(find.byIcon(Icons.remove_circle).evaluate().length == 1, 'group: the skipped face is marked');
      await shot('group-one-skipped');
      final r = await start('group-one-skipped-result');
      debugPrint('group restored ${r?.faces} of $n');
      if (r != null && base != null) {
        check(r.faces >= 1 && r.faces <= n - 1, 'group: the skipped face is not counted (${r.faces} restored of $n)');
        await resultWords('group', r, extra: facesWord(r.faces));
        final a = await decode(outPath(base)), b = await decode(outPath(r));
        final skipped = regionDiff(a!, b!, inner(boxes[1], 0.5)), kept = regionDiff(a, b, inner(boxes[0], 0.5));
        check(skipped < 0.6 && kept > 1.0, 'group: skipped face untouched (${skipped.toStringAsFixed(2)}), kept face restored (${kept.toStringAsFixed(2)})');
      }
    });

    // ================= 8. Colorize
    await section('colorize', () async {
      final gray = img.grayscale(img.Image.from(img.copyResize(demo, width: 400)));
      final gP = await save('bw.jpg', gray);
      await openLift(gP);
      await setSwitch(faceTitle, false);
      await setSwitch(colorTitle, true);
      final r = await start('colorize');
      if (r == null) return;
      final before = chroma((await decode(gP.path))!), after = chroma((await decode(outPath(r)))!);
      check(after > before + 8, 'colorize adds colour (chroma ${before.toStringAsFixed(1)} -> ${after.toStringAsFixed(1)})');
      check(r.colorized, 'colorize: recorded');
      await resultWords('colorize', r, extra: tr(zh: '已上色', en: 'colorized', zht: '已上色'));
    });

    // ================= 9. Document mode
    await section('document', () async {
      final page = img.Image(width: 400, height: 300);
      for (var y = 0; y < 300; y++) {
        for (var x = 0; x < 400; x++) {
          final shade = (200 - x * 0.18 - y * 0.12).round().clamp(0, 255);
          page.setPixelRgb(x, y, shade, shade, (shade * 0.95).round());
        }
      }
      for (var line = 0; line < 8; line++) {
        img.fillRect(page, x1: 30, y1: 30 + line * 30, x2: 360, y2: 36 + line * 30, color: img.ColorRgb8(35, 35, 40));
      }
      final pP = await save('page.jpg', page);
      await openLift(pP);
      await tapText(LiftMode.document.label);
      check(text(faceTitle).evaluate().isEmpty && text(colorTitle).evaluate().isEmpty, 'document: face and colour switches hidden');
      await shot('setup-document');
      final r = await start('document');
      if (r == null) return;
      final d = (await decode(outPath(r)))!;
      final paper = d.lum(d.w - 20, d.h - 20), ink = d.lum(400, 66);
      check(paper > 225 && ink < 90, 'document: shaded paper white (${paper.round()}), ink dark (${ink.round()})');
      check(r.mode == LiftMode.document && r.denoise == DenoiseLevel.strong, 'document: strong denoise picked for pages');
      await resultWords('document', r, extra: LiftMode.document.label);
    });

    // ================= 10. Art mode, 4x
    await section('art', () async {
      await openLift(smallP);
      await tapText(LiftMode.art.label);
      await tapText('4×');
      check(text(tr(zh: '降噪', en: 'Denoise', zht: '降噪')).evaluate().isEmpty, 'art: denoise choice hidden (the illustration network has none)');
      final r = await start('art-4x');
      if (r == null) return;
      final px = await decode(outPath(r));
      check(r.mode == LiftMode.art && r.engine == EngineKind.coreml && px?.w == 800 && px?.h == 600, 'art: Core ML, 800x600 (${px?.w}x${px?.h})');
      await resultWords('art', r, extra: LiftMode.art.label);
    });

    // ================= 11. 8x to PNG
    await section('8x-png', () async {
      await openLift(smallP);
      await tapText('8×');
      check(await visible('1600 × 1200 · 1.92 MP'), '8x: setup shows 1600 × 1200 before starting');
      await tapText('PNG');
      await shot('setup-8x-png');
      final r = await start('8x-png');
      if (r == null) return;
      final b = File(outPath(r)).readAsBytesSync();
      final px = await decode(outPath(r));
      check(b.length > 8 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47 && outPath(r).endsWith('.png'), 'PNG: file is a .png');
      check(px?.w == 1600 && px?.h == 1200, '8x: 200x150 -> ${px?.w}x${px?.h}');
      check(pngDpi(b) == 300, 'PNG declares 300 dpi (${pngDpi(b)})');
      check(!r.tagged, 'Pro: no tag');
      await resultWords('8x png', r);
    });

    // ================= 12. HEIC, and the Pro result carries no tag
    await section('heic', () async {
      await openLift(smallP);
      await setSwitch(faceTitle, false);
      await tapText('HEIC');
      final r = await start('heic');
      if (r == null) return;
      final b = File(outPath(r)).readAsBytesSync();
      check(b.length > 12 && String.fromCharCodes(b.sublist(4, 8)) == 'ftyp' && outPath(r).endsWith('.heic'), 'HEIC: file is a .heic (${b.length} bytes)');
      final h = await decode(outPath(r));
      check(h?.w == 400 && h?.h == 300, 'HEIC: decodes 400x300 for the result page');
      check(find.byType(ResultScreen).evaluate().isNotEmpty && has(tr(zh: '结果文件已不存在', en: 'The result file is gone', zht: '結果檔案已不存在')).evaluate().isEmpty,
          'HEIC: result page shows the image');
      await resultWords('heic', r);
      if (freeRec != null && h != null) {
        final f = (await decode(outPath(freeRec!)))!;
        final corner = regionDiff(f, h, [0.72, 0.84, 0.27, 0.15]), rest = regionDiff(f, h, [0, 0, 1, 0.6]);
        check(corner > rest + 15, 'free result has the corner tag, Pro result has none (corner ${corner.toStringAsFixed(1)} vs rest ${rest.toStringAsFixed(1)})');
      }
    });

    // ================= 13. Date and location kept / removed; double tap on Start
    await section('metadata', () async {
      final ex = img.Image.from(small);
      ex.exif.exifIfd['DateTimeOriginal'] = img.IfdValueAscii('1988:07:14 15:20:00');
      ex.exif.gpsIfd[0x0001] = img.IfdValueAscii('N');
      ex.exif.gpsIfd[0x0002] = _rat3(46, 1, 33, 1, 1800, 100);
      ex.exif.gpsIfd[0x0003] = img.IfdValueAscii('E');
      ex.exif.gpsIfd[0x0004] = _rat3(8, 1, 1, 1, 4200, 100);
      final eP = await save('exif.jpg', ex);
      await openLift(eP);
      await reveal(text(keepTitle));
      check(t.widget<Switch>(switchFor(keepTitle)).value, 'keep date and location is on by default');
      final runsBefore = store.history.length;
      final kept = await start('metadata-kept', doubleTap: true);
      check(store.history.length == runsBefore + 1 && find.byType(AlertDialog).evaluate().isEmpty, 'double tap on Start runs once, no error');
      if (kept != null) {
        final k = img.decodeJpgExif(File(outPath(kept)).readAsBytesSync());
        check((k?.exifIfd['DateTimeOriginal']?.toString() ?? '').contains('1988:07:14'), 'kept: capture date in the result');
        check(k != null && !k.gpsIfd.isEmpty, 'kept: location in the result');
      }
      await home();
      await openLift(eP);
      await setSwitch(keepTitle, false);
      final dropped = await start('metadata-removed');
      if (dropped != null) {
        final d = img.decodeJpgExif(File(outPath(dropped)).readAsBytesSync());
        check(d == null || (d.gpsIfd.isEmpty && d.exifIfd['DateTimeOriginal'] == null), 'switch off: date and location removed');
      }
    });

    // ================= 14. Cancel mid-run
    Future<int> liftedCount() async => (await lifted.list().where((e) => e is File).toList()).length;
    await section('cancel', () async {
      for (final viaBack in [false, true]) {
        final name = viaBack ? 'back' : 'button';
        await openLift(PickedPhoto(path: faceFullP.path, width: faceFull.width, height: faceFull.height));
        await tapText('4×');
        final files = await liftedCount(), hist = store.history.length;
        await t.tap(find.byIcon(Icons.arrow_forward));
        for (var i = 0; i < 40; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await settle(t, 2500);
        if (!viaBack) await shot('progress');
        if (viaBack) {
          await nav.maybePop();
        } else {
          await t.tap(has(tr(zh: '取消修复', en: 'Cancel restoration', zht: '取消修復')));
        }
        var back = false;
        for (var i = 0; i < 600 && !back; i++) {
          await t.pump(const Duration(milliseconds: 100));
          back = find.byType(ResultScreen).evaluate().isEmpty && has(tr(zh: '开始修复', en: 'Restore photo', zht: '開始修復')).evaluate().isNotEmpty;
        }
        await settle(t, 500);
        check(back && find.byType(LiftScreen).evaluate().isNotEmpty, 'cancel ($name): back on the setup page');
        check(has(tr(zh: '已取消，原图没有改动', en: 'Cancelled. Your original is unchanged.', zht: '已取消，原圖沒有改動')).evaluate().isNotEmpty,
            'cancel ($name): says it was cancelled');
        await settle(t, 1500);
        check(store.history.length == hist && await liftedCount() == files, 'cancel ($name): no entry, no leftover files');
        if (viaBack) await shot('cancelled');
        await home();
      }
    });

    // ================= 15. Batch, then Stop all
    await section('batch', () async {
      final photos = <PickedPhoto>[
        for (var i = 0; i < 3; i++) await save('batch_$i.jpg', img.copyResize(demo, width: 300 + i * 40)),
      ];
      final hist = store.history.length;
      nav.push(MaterialPageRoute(builder: (_) => BatchScreen(photos: photos, store: store, runner: runner)));
      await settle(t, 2500);
      await shot('batch-setup');
      await t.tap(find.byIcon(Icons.arrow_forward));
      for (var i = 0; i < 1500 && store.history.length < hist + 3; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await settle(t, 2500);
      check(store.history.length == hist + 3, 'batch: 3 photos restored');
      var ok = true;
      for (var i = 0; i < 3; i++) {
        final r = store.history[2 - i];
        final px = await decode(outPath(r));
        ok &= px != null && px.w == photos[i].width * 2 && px.h == photos[i].height * 2;
      }
      check(ok, 'batch: every output exists at 2x its own size');
      check(has(tr(zh: '完成 3 / 3', en: '3 of 3 done', zht: '完成 3 / 3')).evaluate().isNotEmpty, 'batch: says 3 of 3 done');
      check(has(tr(zh: '全部存入相册 · 3 张', en: 'Save all to Photos · 3', zht: '全部存入相簿 · 3 張')).evaluate().isNotEmpty, 'batch: offers to save all 3');
      await shot('batch-done');
      await home();

      final big = [for (var i = 0; i < 3; i++) PickedPhoto(path: faceFullP.path, width: faceFull.width, height: faceFull.height)];
      final h2 = store.history.length, files = await liftedCount();
      nav.push(MaterialPageRoute(builder: (_) => BatchScreen(photos: big, store: store, runner: runner)));
      await settle(t, 2500);
      await t.tap(find.byIcon(Icons.arrow_forward));
      for (var i = 0; i < 1500 && store.history.length < h2 + 1; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await settle(t, 1000);
      await t.tap(has(tr(zh: '全部停止', en: 'Stop all', zht: '全部停止')));
      for (var i = 0; i < 600 && find.byIcon(Icons.download).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await settle(t, 1500);
      final done = store.history.length - h2;
      check(done >= 1 && done < 3, 'Stop all: stops after $done of 3');
      check(has(tr(zh: '已跳过', en: 'Skipped', zht: '已略過')).evaluate().isNotEmpty, 'Stop all: the rest are marked skipped');
      check(await liftedCount() == files + done * 2, 'Stop all: no partial files left');
      // The finished item must look like the plain upscale away from the
      // faces (a bad face alignment once ghosted the whole picture here).
      if (fullOffPath != null && done >= 1) {
        final r = store.history[done - 1];
        final x = (await decode(fullOffPath!))!, y = (await decode(outPath(r)))!;
        final below = regionDiff(x, y, [0, 0.62, 1, 0.38]);
        check(below < 8, 'Stop all: the finished photo is clean away from the faces (dress / floor diff ${below.toStringAsFixed(2)})');
      }
      await shot('batch-stopped');
    });

    // ================= 16. A photo from Shortcuts / the share sheet
    await section('incoming', () async {
      final p = '${dir.path}/from_shortcut.jpg';
      File(smallP.path).copySync(p);
      final msg = const StandardMethodCodec().encodeMethodCall(MethodCall('incoming', {'path': p, 'width': 200, 'height': 150}));
      ui.channelBuffers.push('photolift/media', msg, (_) {});
      await settle(t, 3000);
      check(find.byType(LiftScreen).evaluate().isNotEmpty && has('from_shortcut.jpg').evaluate().isNotEmpty,
          'a photo sent from Shortcuts opens on the restore setup');
      await shot('incoming');
    });

    // ================= 17. Extensions and the Shortcuts action are in the app
    await section('bundle', () async {
      final appDir = File(Platform.resolvedExecutable).parent.path;
      bool contains(String path, String needle) {
        final f = File(path);
        if (!f.existsSync()) return false;
        // .strings may be copied as UTF-16: drop the zero bytes before searching.
        return latin1.decode(f.readAsBytesSync().where((b) => b != 0).toList(), allowInvalid: true).contains(needle);
      }

      check(contains('$appDir/PlugIns/PixelLiftEdit.appex/Info.plist', 'com.apple.photo-editing'), 'Photos editing extension embedded');
      check(contains('$appDir/PlugIns/PixelLiftShare.appex/Info.plist', 'com.apple.share-services'), 'share extension embedded');
      for (final ext in ['PixelLiftEdit', 'PixelLiftShare']) {
        check(Directory('$appDir/PlugIns/$ext.appex/general-x4v3-dn05.mlmodelc').existsSync(), '$ext carries its Core ML model');
      }
      for (final l in ['zh-Hans', 'ja', 'de']) {
        check(contains('$appDir/PlugIns/PixelLiftShare.appex/$l.lproj/InfoPlist.strings', 'NSPhotoLibraryAddUsageDescription'),
            'share extension permission text localised ($l)');
      }
      final intents = Directory('$appDir/Metadata.appintents');
      final found = intents.existsSync() &&
          intents.listSync(recursive: true).whereType<File>().any((f) => contains(f.path, 'RestorePhotoIntent'));
      check(found, 'Shortcuts action "Restore Photo" registered (Metadata.appintents)');
    });

    // ================= 18. Settings: packs, remove one
    await section('settings', () async {
      nav.push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
      await settle(t, 2000);
      final fSize = formatMB(packs.spec(PackFeature.faces)!.bytes), cSize = formatMB(packs.spec(PackFeature.color)!.bytes);
      final dl = tr(zh: '已下载 · ', en: 'Downloaded · ', zht: '已下載 · ');
      check(await visible('$dl$fSize') && await visible('$dl$cSize'), 'settings: both packs listed as downloaded ($fSize, $cSize)');
      await shot('settings-packs');
      await tapText(PackFeature.color.title);
      await settle(t, 800);
      await shot('settings-remove-sheet');
      await t.tap(text(tr(zh: '删除', en: 'Remove', zht: '刪除')).last);
      await settle(t, 1500);
      final gone = !Directory('${support.path}/packs/${PackFeature.color.id}.mlpackage').existsSync() &&
          !Directory('${support.path}/packs/${PackFeature.color.id}.mlmodelc').existsSync();
      check(gone && !packs.installed(PackFeature.color), 'settings: removing the colour pack deletes its files');
      check(await visible('${tr(zh: '未下载 · ', en: 'Not downloaded · ', zht: '未下載 · ')}$cSize'), 'settings: row now says not downloaded');
      await shot('settings-removed');
    });

    // ================= 19. Everything reloads from disk
    await section('reload', () async {
      await settle(t, 1500);
      final again = PhotoLiftStore();
      await again.load();
      check(again.pro && again.history.length == store.history.length &&
              again.history.map((r) => '${r.id}${r.outputName}${r.faces}${r.mode.wire}${r.colorized}').join() ==
                  store.history.map((r) => '${r.id}${r.outputName}${r.faces}${r.mode.wire}${r.colorized}').join(),
          'reload: Pro and ${store.history.length} entries come back from photolift.json with faces / mode / colour');
      check(again.history.every((r) => File(again.outputPath(r)).existsSync()), 'reload: every result file still there');
    });

    // ================= 20. Download faults, against a local server
    await section('pack-faults', () async {
      final data = Uint8List.fromList(List.generate(3 << 20, (i) => (i * 2654435761) >> 13 & 0xFF));
      final sum = sha256.convert(data).toString();
      var mode = 'drop';
      final ranges = <String>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final range = req.headers.value(HttpHeaders.rangeHeader);
        ranges.add(range ?? '-');
        if (mode == '404') {
          req.response.statusCode = 404;
          await req.response.close();
          return;
        }
        final body = mode == 'corrupt' ? (Uint8List.fromList(data)..[1000] ^= 0xFF) : data;
        if (range != null) {
          final from = int.parse(range.substring(6, range.length - 1));
          req.response.statusCode = 206;
          req.response.headers.set(HttpHeaders.contentRangeHeader, 'bytes $from-${body.length - 1}/${body.length}');
          req.response.contentLength = body.length - from;
          req.response.add(body.sublist(from));
          await req.response.close();
          return;
        }
        if (mode == 'drop' && ranges.length == 1) {
          // First request: half the file, then the connection dies.
          final s = await req.response.detachSocket(writeHeaders: false);
          s.add(utf8.encode('HTTP/1.1 200 OK\r\nContent-Length: ${body.length}\r\nAccept-Ranges: bytes\r\n\r\n'));
          s.add(body.sublist(0, body.length ~/ 2));
          await s.flush();
          s.destroy();
          return;
        }
        req.response.contentLength = body.length;
        req.response.add(body);
        await req.response.close();
      });
      final root = Directory('${dir.path}/fakepacks')..createSync(recursive: true);
      packs.debugReset(supported: true, root: root, specs: {
        PackFeature.faces.id: PackSpec(PackFeature.faces.id, [PackFile('Data/w.bin', data.length, sum)]),
        PackFeature.color.id: PackSpec(PackFeature.color.id, [PackFile('Data/w.bin', data.length, sum)]),
      });
      packs.baseUrl = 'http://127.0.0.1:${server.port}/';
      try {
        await packs.download(PackFeature.faces);
        final f = File('${root.path}/${PackFeature.faces.id}.mlpackage/Data/w.bin');
        check(packs.installed(PackFeature.faces) && sha256.convert(f.readAsBytesSync()).toString() == sum,
            'resume: dropped connection recovered, file verified');
        check(ranges.length == 2 && ranges[1].startsWith('bytes=') && ranges[1] != 'bytes=0-',
            'resume: second request continues where it stopped (${ranges.join(', ')})');
      } catch (e) {
        check(false, 'resume: download after a dropped connection ($e)');
      }

      // Corrupt file through the UI: integrity message, switch stays off.
      mode = 'corrupt';
      ranges.clear();
      await packs.remove(PackFeature.faces);
      await openLift(faceP);
      await reveal(text(faceTitle));
      await t.tap(switchFor(faceTitle));
      await settle(t, 1200);
      await t.tap(has(tr(zh: '下载 ·', en: 'Download ·', zht: '下載 ·')));
      for (var i = 0; i < 300 && find.byType(AlertDialog).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await settle(t, 800);
      final why = describePackError(const PackException('checksum'));
      check(find.byType(AlertDialog).evaluate().isNotEmpty && has(why).evaluate().isNotEmpty, 'checksum failure: dialog says "$why"');
      await shot('pack-checksum-failed');
      await t.tap(text(tr(zh: '好', en: 'OK', zht: '好')).last);
      await settle(t, 1000);
      final staging = Directory('${root.path}/.staging');
      final left = staging.existsSync() && staging.listSync(recursive: true).whereType<File>().isNotEmpty;
      check(!packs.installed(PackFeature.faces) && !left && !t.widget<Switch>(switchFor(faceTitle)).value,
          'checksum failure: nothing installed, nothing left, switch off');
      await home();

      mode = '404';
      try {
        await packs.download(PackFeature.color);
        check(false, 'HTTP 404: download should fail');
      } catch (e) {
        check(e is PackException && e.code == 'network' && describePackError(e).isNotEmpty, 'HTTP 404: reported as a network failure ($e)');
      }
      await server.close(force: true);
    });

    await home();
    await shot('home-end');
    debugPrint('E2E SUMMARY: ${failures.isEmpty ? 'ALL PASS' : 'FAILED ${failures.length}: ${failures.join(' | ')}'}');
    expect(failures, isEmpty);
  });
}

img.IfdValueRational _rat3(int n1, int d1, int n2, int d2, int n3, int d3) {
  final b = ByteData(24);
  for (final (i, v) in [n1, d1, n2, d2, n3, d3].indexed) {
    b.setUint32(i * 4, v, Endian.little);
  }
  return img.IfdValueRational.data(img.InputBuffer(b.buffer.asUint8List()), 3);
}
