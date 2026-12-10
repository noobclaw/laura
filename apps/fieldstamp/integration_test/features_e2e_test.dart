// SiteStamp (apps/fieldstamp) — G8e feature acceptance on the iOS simulator.
//
// Every user-facing feature, from PLAN.md, store/listing.md, store-aso
// spec.json (com.noobclaw.fieldstamp) and the UI itself:
//
//  F1  Camera home: viewfinder, live stamp band, GPS state line, visible
//      camera error with a way out (Retry / Open Settings).
//  F2  Flash toggle (label follows the state).
//  F3  Capture: GPS lat/lon, altitude, bearing (compass ruler), accuracy,
//      time with UTC offset and project name burned into the photo pixels;
//      the free plan adds a small "SiteStamp" tag; labels and decimals in
//      the app language (ten languages).
//  F4  Capture without a GPS fix: "No GPS fix" stamp, no coordinates saved.
//  F5  Landscape photos: the band keeps a portrait proportion (whatsNew).
//  F6  EXIF in the saved photo: capture time with its UTC offset, GPS
//      position/altitude/bearing ("GPS Geotag Camera").
//  F7  "Stamped photo" screen from the newest-photo thumbnail.
//  F8  Gallery grouped by day of the stamp's own clock, time · bearing per
//      tile, photo count.
//  F9  Photo detail: every recorded value, inspection note (autosaves).
//  F10 Projects: one free project; New project is Pro; rename; delete with
//      its photos; the last project cannot be deleted; switch from the
//      camera header; long names do not break layouts.
//  F11 Settings: coordinate format (DMS is Pro), altitude unit, language
//      switch (立即生效), privacy policy, how the stamp works, about,
//      rate row, restore purchases.
//  F12 Paywall on every Pro gate (new project, DMS, PDF, CSV) with the
//      price, Unlock and Restore; a purchase landing closes it and the gated
//      action continues; selection survives a refused gate.
//  F13 Pro: DMS on the stamp, no corner tag.
//  F14 Exports keep the time zone each photo was taken in (whatsNew).
//  F15 CSV ledger: BOM, header, one row per photo, quoting of commas /
//      quotes / newlines, formula guard.
//  F16 PDF inspection report: preview of page 1, one page per photo.
//  F17 Delete selected photos (files leave the device).
//  F18 Share a stamped photo (system share sheet).
//  F19 Persistence across a restart (photos, notes, projects, settings, Pro).
//  F20 GPS and compass pause in the background and resume (whatsNew).
//
// SYNTHETIC INPUTS (the simulator has no camera, and location permission
// cannot be granted from inside the test):
//  * Photos are generated JPEGs, pushed through the same code path the
//    shutter runs after takePicture(): stampFor() → burnWatermark(reading:)
//    → FieldStampStore.saveCapture().
//  * GPS readings are hand-made StampReadings at Yosemite Valley
//    (37.7456, -119.5936, the workflow's simulator location).
//  * Two records carry a foreign UTC offset (−08:00 and +05:30), written the
//    way a photo taken in that zone is stored, to test the exports.
//  * A Pro purchase "landing" is simulated with store.unlockPro() plus the
//    PurchaseService.unlocked bump the real purchase stream makes.
//  * Share sheets cannot be completed; the exported file is read back from
//    the temp folder where the app writes it before the sheet opens.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:fieldstamp/core/l10n.dart';
import 'package:fieldstamp/core/purchase.dart';
import 'package:fieldstamp/main.dart' as app;
import 'package:fieldstamp/tool/export.dart';
import 'package:fieldstamp/tool/models.dart';
import 'package:fieldstamp/tool/store.dart';
import 'package:fieldstamp/tool/watermark.dart';
import 'package:fieldstamp/tool/ui/camera_screen.dart';
import 'package:fieldstamp/tool/ui/gallery_screen.dart';
import 'package:fieldstamp/tool/ui/stamp_band.dart';

import 'l10n_expect.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');
final zh = lang == 'zh';
/// Expected UI text in the run language: en and zh are written here, the
/// other eight come from the app's translation table (l10n_expect.dart).
String tx(String en, String zhText) => switch (lang) {
      'en' => en,
      'zh' => zhText,
      _ => kTr[en]?[lang] ?? en,
    };

/// "2 selected" etc. in the run language (count templates).
String nSelected(int n) => switch (lang) {
      'zh' => '已选 $n 张', 'zht' => '已選 $n 張', 'ja' => '$n 枚を選択', 'ko' => '$n장 선택됨', 'de' => '$n ausgewählt',
      'fr' => '$n sélectionnée(s)', 'es' => '$n seleccionadas', 'pt' => '$n selecionadas', 'it' => '$n selezionate', _ => '$n selected',
    };
String nPages(int n) => switch (lang) {
      'zh' => '$n 页', 'zht' => '$n 頁', 'ja' => '$n ページ', 'ko' => '$n페이지', 'de' => n == 1 ? '1 Seite' : '$n Seiten',
      'fr' => n == 1 ? '1 page' : '$n pages', 'es' || 'pt' => n == 1 ? '1 página' : '$n páginas', 'it' => n == 1 ? '1 pagina' : '$n pagine',
      _ => n == 1 ? '1 page' : '$n pages',
    };
String nDelete(int n) => switch (lang) {
      'zh' => '删除 $n 张', 'zht' => '刪除 $n 張', 'ja' => '$n 枚を削除', 'ko' => '$n장 삭제', 'de' => '$n löschen',
      'fr' => 'Supprimer $n', 'es' => 'Eliminar $n', 'pt' => 'Excluir $n', 'it' => 'Elimina $n', _ => 'Delete $n',
    };

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

String two(int n) => n.toString().padLeft(2, '0');

/// Independent "2026-12-08 10:32:18 -08:00" for [t] at [offsetMin].
String expectStamp(DateTime t, int offsetMin) {
  final w = t.toUtc().add(Duration(minutes: offsetMin));
  final sign = offsetMin < 0 ? '-' : '+';
  return '${w.year}-${two(w.month)}-${two(w.day)} ${two(w.hour)}:${two(w.minute)}:${two(w.second)} '
      '$sign${two(offsetMin.abs() ~/ 60)}:${two(offsetMin.abs() % 60)}';
}

/// Independent DMS ("37°44'44.2\"N").
String expectDms(double v, bool isLat) {
  final hemi = isLat ? (v >= 0 ? 'N' : 'S') : (v >= 0 ? 'E' : 'W');
  final tenths = (v.abs() * 36000).round();
  final d = tenths ~/ 36000, m = (tenths % 36000) ~/ 600;
  final s = (tenths % 600) / 10;
  return "$d°${two(m)}'${dec(s, 1).padLeft(4, '0')}\"$hemi";
}

/// A bright synthetic "photo": gradient plus blocks, so a dark band shows.
Uint8List synthJpeg(int w, int h, int seed) {
  final im = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final block = ((x ~/ 120) + (y ~/ 120) + seed).isEven ? 30 : 0;
      im.setPixelRgb(x, y, 150 + (x * 80 ~/ w) + block ~/ 2, 160 + (y * 60 ~/ h), 140 + block);
    }
  }
  return img.encodeJpg(im, quality: 92);
}

/// The band as the painter draws it over [src] — the reference picture.
Future<img.Image> renderBand(Uint8List src, StampData d) async {
  final s = await decodeImageFromList(src);
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.drawImage(s, Offset.zero, Paint());
  paintStampBandOnPhoto(canvas, s.width, s.height, d);
  final out = await rec.endRecording().toImage(s.width, s.height);
  final bd = await out.toByteData(format: ui.ImageByteFormat.rawRgba);
  final im = img.Image.fromBytes(width: s.width, height: s.height, bytes: bd!.buffer, numChannels: 4, order: img.ChannelOrder.rgba);
  s.dispose();
  out.dispose();
  return im;
}

/// Pixels in rows [y0, y1) whose largest channel difference exceeds 110:
/// text strokes, not JPEG noise.
int strongDiff(img.Image a, img.Image b, int y0, int y1) {
  var n = 0;
  for (var y = y0; y < y1; y++) {
    for (var x = 0; x < a.width; x++) {
      final p = a.getPixel(x, y), q = b.getPixel(x, y);
      final d = [(p.r - q.r).abs(), (p.g - q.g).abs(), (p.b - q.b).abs()].reduce((m, v) => m > v ? m : v);
      if (d > 110) n++;
    }
  }
  return n;
}

double meanLuma(img.Image a, int y0, int y1) {
  var s = 0.0, n = 0;
  for (var y = y0; y < y1; y += 3) {
    for (var x = 0; x < a.width; x += 3) {
      final p = a.getPixel(x, y);
      s += 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
      n++;
    }
  }
  return s / n;
}

/// A minimal, independent EXIF reader (TIFF IFD0 → Exif IFD, GPS IFD).
Map<String, Object> readExif(Uint8List jpg) {
  final out = <String, Object>{};
  var i = 2;
  while (i + 4 < jpg.length && jpg[i] == 0xFF) {
    final marker = jpg[i + 1];
    final len = (jpg[i + 2] << 8) | jpg[i + 3];
    if (marker == 0xDA) break;
    if (marker == 0xE1 && ascii.decode(jpg.sublist(i + 4, i + 8), allowInvalid: true) == 'Exif') {
      final base = i + 10;
      final le = jpg[base] == 0x49;
      int u16(int o) => le ? jpg[base + o] | (jpg[base + o + 1] << 8) : (jpg[base + o] << 8) | jpg[base + o + 1];
      int u32(int o) => le
          ? jpg[base + o] | (jpg[base + o + 1] << 8) | (jpg[base + o + 2] << 16) | (jpg[base + o + 3] << 24)
          : (jpg[base + o] << 24) | (jpg[base + o + 1] << 16) | (jpg[base + o + 2] << 8) | jpg[base + o + 3];
      Map<int, Object> ifd(int off) {
        final m = <int, Object>{};
        final n = u16(off);
        for (var k = 0; k < n; k++) {
          final e = off + 2 + 12 * k;
          final tag = u16(e), type = u16(e + 2), count = u32(e + 4);
          const sizes = {1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 7: 1, 9: 4, 10: 8};
          final size = (sizes[type] ?? 1) * count;
          final at = size <= 4 ? e + 8 : u32(e + 8);
          switch (type) {
            case 2:
              m[tag] = ascii.decode(jpg.sublist(base + at, base + at + count), allowInvalid: true).replaceAll('\u0000', '');
            case 1 || 7:
              m[tag] = [for (var j = 0; j < count; j++) jpg[base + at + j]];
            case 3:
              m[tag] = [for (var j = 0; j < count; j++) u16(at + 2 * j)];
            case 4:
              m[tag] = [for (var j = 0; j < count; j++) u32(at + 4 * j)];
            case 5:
              m[tag] = [for (var j = 0; j < count; j++) u32(at + 8 * j) / u32(at + 8 * j + 4)];
          }
        }
        return m;
      }

      final ifd0 = ifd(u32(4));
      out.addAll({for (final e in ifd0.entries) 'ifd0.${e.key}': e.value});
      final ex = ifd0[0x8769], gp = ifd0[0x8825];
      if (ex is List) out.addAll({for (final e in ifd(ex.first as int).entries) 'exif.${e.key}': e.value});
      if (gp is List) out.addAll({for (final e in ifd(gp.first as int).entries) 'gps.${e.key}': e.value});
    }
    i += 2 + len;
  }
  return out;
}

double? dmsOf(Object? v, Object? ref) {
  if (v is! List || v.length != 3) return null;
  final d = (v[0] as double) + (v[1] as double) / 60 + (v[2] as double) / 3600;
  return ref == 'S' || ref == 'W' ? -d : d;
}

/// RFC 4180 parse (quoted fields may hold commas, quotes, newlines).
List<List<String>> parseCsv(String s) {
  final rows = <List<String>>[];
  var row = <String>[];
  final f = StringBuffer();
  var q = false;
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (q) {
      if (ch == '"') {
        if (i + 1 < s.length && s[i + 1] == '"') {
          f.write('"');
          i++;
        } else {
          q = false;
        }
      } else {
        f.write(ch);
      }
    } else if (ch == '"') {
      q = true;
    } else if (ch == ',') {
      row.add(f.toString());
      f.clear();
    } else if (ch == '\n') {
      row.add(f.toString());
      f.clear();
      rows.add(row);
      row = <String>[];
    } else if (ch != '\r') {
      f.write(ch);
    }
  }
  row.add(f.toString());
  rows.add(row);
  return rows;
}

/// Inflate every Flate stream so object dictionaries inside object streams
/// can be read too.
String pdfText(Uint8List pdf) {
  final raw = latin1.decode(pdf);
  final b = StringBuffer(raw);
  final re = RegExp(r'stream\r?\n');
  for (final m in re.allMatches(raw)) {
    final start = m.end;
    final end = raw.indexOf('endstream', start);
    if (end < 0) continue;
    try {
      b.write(latin1.decode(zlib.decode(pdf.sublist(start, end))));
    } catch (_) {}
  }
  return b.toString();
}

Future<File?> newestTemp(String prefix, String ext, DateTime after) async {
  final dir = await getTemporaryDirectory();
  File? best;
  DateTime? bestAt;
  for (final e in dir.listSync()) {
    if (e is! File) continue;
    final name = e.uri.pathSegments.last;
    if (!name.startsWith(prefix) || !name.endsWith('.$ext')) continue;
    final m = e.lastModifiedSync();
    if (m.isBefore(after.subtract(const Duration(seconds: 2)))) continue;
    if (bestAt == null || m.isAfter(bestAt)) {
      best = e;
      bestAt = m;
    }
  }
  return best;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SiteStamp features end to end', timeout: const Timeout(Duration(minutes: 40)), (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final FieldStampStore store = app.tool.store;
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

    final frameworkErrors = <String>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (d) {
      final s = d.exceptionAsString();
      frameworkErrors.add(s);
      debugPrint('FLUTTER ERROR: ${s.split('\n').first}');
    };

    NavigatorState navRoot() => t.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> section(String name, Future<void> Function() body) async {
      debugPrint('--- $name');
      try {
        await body();
      } catch (e, st) {
        check(false, '$name threw: $e');
        debugPrint('$st'.split('\n').take(8).join('\n'));
        // Back to the camera so the next section starts from home.
        for (var i = 0; i < 6 && navRoot().canPop(); i++) {
          navRoot().pop();
          await settle(t, 500);
        }
      }
    }

    Future<void> shot(String name) async {
      await settle(t, 600);
      await binding.takeScreenshot(name);
    }

    NavigatorState navNow() => t.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> tapText(String s, {bool last = false}) async {
      if (find.text(s).evaluate().isEmpty) {
        await t.scrollUntilVisible(find.text(s), 200, scrollable: find.byType(Scrollable).first);
      }
      final f = last ? find.text(s).last : find.text(s).first;
      await t.ensureVisible(f);
      await t.tap(f);
      await settle(t, 1200);
    }

    Future<void> backTo() async {
      for (var i = 0; i < 6 && navNow().canPop(); i++) {
        navNow().pop();
        await settle(t, 600);
      }
    }

    bool paywallShown() => find.text('SiteStamp Pro').evaluate().isNotEmpty && find.text(tx('Unlock Pro', '解锁 Pro')).evaluate().isNotEmpty;
    Future<void> closePaywall() async {
      await t.tap(find.byIcon(Icons.close).last);
      await settle(t, 1200);
    }

    // ---------------------------------------------------------------- F1 F2
    await section('F1/F2 camera home', () async {
      await shot('e2e-01-camera-home');
      final noCam = find.textContaining(tx('No camera found', '未找到相机')).evaluate().isNotEmpty ||
          find.textContaining(tx('Camera unavailable', '相机不可用')).evaluate().isNotEmpty;
      check(noCam, 'F1 simulator without a camera shows a visible camera error (not a blank viewfinder)');
      check(find.text(tx('Retry', '重试')).evaluate().isNotEmpty, 'F1 camera error offers Retry');
      check(find.textContaining(tx('Gallery ·', '相册 ·')).evaluate().isNotEmpty, 'F1 gallery link with count on the home screen');
      final flash = find.bySemanticsLabel(tx('Flash', '闪光灯'));
      check(find.text(tx('Flash off', '闪光灯关')).evaluate().isNotEmpty, 'F2 flash starts off');
      await t.tap(flash.first);
      await settle(t, 600);
      check(find.text(tx('Flash on', '闪光灯开')).evaluate().isNotEmpty, 'F2 flash toggle → "Flash on"');
      await t.tap(flash.first);
      await settle(t, 600);
      check(find.text(tx('Flash off', '闪光灯关')).evaluate().isNotEmpty, 'F2 flash toggle back → "Flash off"');
      final perm = app.tool.sensors.locationState;
      debugPrint('INFO simulator location state: $perm (permission cannot be granted from the test)');
    });

    // ----------------------------------------------------------- F10 last
    await section('F10 last project cannot be deleted', () async {
      check(store.projects.length == 1, 'F10 fresh install has exactly one (default) project');
      await t.tap(find.byIcon(Icons.settings_outlined));
      await settle(t);
      await tapText(tx('Projects', '项目'));
      await t.tap(find.text(tx('Delete project', '删除项目')).first);
      await settle(t, 800);
      check(find.textContaining(tx('At least one project must remain', '至少要保留一个项目')).evaluate().isNotEmpty,
          'F10 deleting the only project is refused with a visible message');
      check(store.projects.length == 1, 'F10 the only project still exists');
      await backTo();
    });

    // ----------------------------------------------------------- F3–F6
    final docs = await getApplicationDocumentsDirectory();
    final now = DateTime.now();
    final captureTime = DateTime(now.year, now.month, now.day, now.hour, now.minute, now.second);
    final offMin = captureTime.timeZoneOffset.inMinutes;
    debugPrint('INFO device UTC offset on the simulator: $offMin min');
    const lat = 37.7456, lon = -119.5936;
    StampPhoto? photoA, photoB, photoC;
    final srcA = synthJpeg(1200, 1600, 0);
    final srcC = synthJpeg(1600, 1200, 1);

    Future<StampPhoto?> shutter(StampReading r, Uint8List src) async {
      // Same steps as _CameraScreenState._capture after takePicture().
      final data = stampFor(store, r);
      final stamped = await burnWatermark(src, data, reading: r);
      return store.saveCapture(stamped, r, store.currentProjectId);
    }

    await section('F3 capture with GPS fix (free plan)', () async {
      final r = StampReading(latitude: lat, longitude: lon, altitude: 1219.2, accuracy: 4, heading: 214, time: captureTime);
      photoA = await t.runAsync<StampPhoto?>(() => shutter(r, srcA));
      final p = photoA!;
      final f = File(store.photoPath(p.fileName));
      check(f.existsSync() && f.path.startsWith(docs.path), 'F3 stamped JPEG saved in the app sandbox (${f.lengthSync()} bytes)');
      final bytes = f.readAsBytesSync();
      check(bytes[0] == 0xFF && bytes[1] == 0xD8, 'F3 saved file is a JPEG');
      final saved = (await t.runAsync(() async => img.decodeJpg(bytes)))!;
      check(saved.width == 1200 && saved.height == 1600, 'F3 full resolution kept (${saved.width}×${saved.height})');
      final bandTop = 1600 - (1200 * 0.335).round();
      check(meanLuma(saved, bandTop + 10, 1600) < meanLuma(saved, 0, bandTop - 10) - 60,
          'F3 a dark stamp band covers the bottom ${(1200 * 0.335).round()} px');
      final expectTime = expectStamp(captureTime, offMin);
      StampData sd({String? latS, String? time, String? project, String? tag = 'SiteStamp', String? alt}) => StampData(
            project: project ?? store.projectName(store.currentProjectId),
            accuracy: '±4 m',
            latitude: latS ?? dec(37.7456, 6),
            longitude: dec(-119.5936, 6),
            altitude: alt ?? '${dec(1219.2, 1)} m',
            heading: 214,
            time: time ?? expectTime,
            tag: tag,
          );
      final good = await t.runAsync(() => renderBand(srcA, sd()));
      final base = strongDiff(saved, good!, bandTop - 4, 1600);
      final above = strongDiff(saved, good, 0, bandTop - 4);
      debugPrint('INFO strong-diff vs expected band: $base (above band: $above)');
      check(above < 50, 'F3 nothing but the band is painted onto the photo');
      final variants = <String, StampData>{
        'latitude 37.754600': sd(latS: dec(37.7546, 6)),
        'time 11 hours later': sd(time: expectStamp(captureTime.add(const Duration(hours: 11)), offMin)),
        'another project name': sd(project: 'Other site'),
        'no SiteStamp tag (Pro look)': sd(tag: null),
        'altitude 1291.2 m': sd(alt: '${dec(1291.2, 1)} m'),
      };
      for (final v in variants.entries) {
        final wrong = await t.runAsync(() => renderBand(srcA, v.value));
        final n = strongDiff(saved, wrong!, bandTop - 4, 1600);
        debugPrint('INFO strong-diff vs "${v.key}": $n');
        check(n > base * 3 + 60, 'F3 burned band matches the expected text, not "${v.key}" ($base vs $n px)');
      }
      check(base < 400, 'F3 burned band is pixel-for-pixel the expected stamp (lat 37.745600, lon -119.593600, 1219.2 m, 214° SW, $expectTime, project, free tag) — $base px off');
      check(p.latitude == lat && p.longitude == lon && p.altitude == 1219.2 && p.accuracy == 4 && p.heading == 214,
          'F3 record keeps lat/lon/alt/accuracy/heading');
      check(p.stampTime == expectTime, 'F3 record time reads as burned: ${p.stampTime}');
      check(p.utcOffsetMinutes == offMin, 'F3 record keeps the capture UTC offset ($offMin min)');
    });

    await section('F6 EXIF of the stamped photo', () async {
      final bytes = File(store.photoPath(photoA!.fileName)).readAsBytesSync();
      final ex = readExif(bytes);
      debugPrint('INFO EXIF keys: ${ex.keys.join(' ')}');
      final wall = '${captureTime.year}:${two(captureTime.month)}:${two(captureTime.day)} '
          '${two(captureTime.hour)}:${two(captureTime.minute)}:${two(captureTime.second)}';
      final off = '${offMin < 0 ? '-' : '+'}${two(offMin.abs() ~/ 60)}:${two(offMin.abs() % 60)}';
      check(ex['exif.${0x9003}'] == wall, 'F6 EXIF DateTimeOriginal = capture wall clock ($wall), got ${ex['exif.${0x9003}']}');
      check(ex['exif.${0x9011}'] == off, 'F6 EXIF OffsetTimeOriginal = $off, got ${ex['exif.${0x9011}']}');
      final gLat = dmsOf(ex['gps.2'], ex['gps.1']), gLon = dmsOf(ex['gps.4'], ex['gps.3']);
      check(gLat != null && (gLat - lat).abs() < 1e-6, 'F6 EXIF GPSLatitude = $lat (got $gLat ${ex['gps.1']})');
      check(gLon != null && (gLon - lon).abs() < 1e-6, 'F6 EXIF GPSLongitude = $lon (got $gLon ${ex['gps.3']})');
      final alt = ex['gps.6'];
      check(alt is List && ((alt.first as double) - 1219.2).abs() < 0.01 && (ex['gps.5'] as List?)?.first == 0, 'F6 EXIF GPSAltitude = 1219.2 m above sea level');
      final hd = ex['gps.17'];
      check(hd is List && ((hd.first as double) - 214).abs() < 0.01 && ex['gps.16'] == 'M', 'F6 EXIF GPSImgDirection = 214° magnetic');
      // UTC cross-check: wall clock − offset must equal GPSDateStamp + GPSTimeStamp.
      final u = captureTime.toUtc();
      final ts = ex['gps.7'];
      final dsOk = ex['gps.29'] == '${u.year}:${two(u.month)}:${two(u.day)}';
      final tsOk = ts is List && (ts[0] as double) == u.hour && (ts[1] as double) == u.minute && (ts[2] as double) == u.second;
      check(dsOk && tsOk, 'F6 EXIF GPS UTC date/time = local time − offset (${u.toIso8601String()})');
      final orient = ex['ifd0.${0x0112}'];
      check(orient == null || (orient is List && orient.first == 1), 'F6 no rotating Orientation tag on upright pixels');
    });

    await section('F4 capture without a GPS fix', () async {
      final r = StampReading(heading: 30, time: captureTime.add(const Duration(minutes: 1)));
      photoB = await t.runAsync<StampPhoto?>(() => shutter(r, srcA));
      final p = photoB!;
      check(!p.hasFix && p.latitude == null, 'F4 no-fix photo saved without coordinates');
      final bytes = File(store.photoPath(p.fileName)).readAsBytesSync();
      final saved = (await t.runAsync(() async => img.decodeJpg(bytes)))!;
      final bandTop = 1600 - (1200 * 0.335).round();
      final expected = await t.runAsync(() => renderBand(
          srcA,
          StampData(
            project: store.projectName(store.currentProjectId),
            accuracy: tx('No GPS fix', '没有 GPS 定位'),
            latitude: '—',
            longitude: '—',
            altitude: '—',
            heading: 30,
            time: expectStamp(r.time, offMin),
            tag: 'SiteStamp',
          )));
      final n = strongDiff(saved, expected!, bandTop - 4, 1600);
      check(n < 400, 'F4 band reads "No GPS fix" with dashes for lat/lon/alt ($n px off)');
      final ex = readExif(bytes);
      check(ex['exif.${0x9003}'] != null && !ex.containsKey('gps.2'), 'F4 EXIF has the time but no GPS position');
    });

    await section('F5 landscape photo band', () async {
      final r = StampReading(latitude: lat, longitude: lon, altitude: 1219.2, accuracy: 4, heading: 90, time: captureTime.add(const Duration(minutes: 2)));
      photoC = await t.runAsync<StampPhoto?>(() => shutter(r, srcC));
      final saved = (await t.runAsync(() async => img.decodeJpg(File(store.photoPath(photoC!.fileName)).readAsBytesSync())))!;
      check(saved.width == 1600 && saved.height == 1200, 'F5 landscape photo keeps 1600×1200');
      final bh = (1200 * 0.75 * 0.335).round();
      check(meanLuma(saved, 1200 - bh + 8, 1200) < meanLuma(saved, 0, 1200 - bh - 8) - 60,
          'F5 band height is the portrait proportion ($bh px of 1200), not ${(1600 * 0.335).round()}');
      final expected = await t.runAsync(() => renderBand(srcC, stampFor(store, r)));
      final n = strongDiff(saved, expected!, 1200 - bh - 4, 1200);
      check(n < 400, 'F5 centred band drawn as the live band ($n px off)');
    });

    await settle(t, 1500);

    // ---------------------------------------------------------------- F7
    await section('F7 stamped photo screen', () async {
      await t.tap(find.bySemanticsLabel(tx('Open the latest photo', '查看刚拍的照片')));
      await settle(t, 2500);
      check(find.text(tx('Stamped photo', '已盖章的照片')).evaluate().isNotEmpty, 'F7 latest thumbnail opens "Stamped photo"');
      check(find.textContaining('1600 × 1200').evaluate().isNotEmpty, 'F7 shows the real pixel size of the newest (landscape) photo');
      check(find.textContaining(tx('cannot be edited', '不能再修改')).evaluate().isNotEmpty, 'F7 says the stamp cannot be edited');
      await shot('e2e-02-stamped-photo');
      await backTo();
    });

    // --------------------------------------------------------- F14 setup
    StampPhoto? tzWest, tzIndia;
    await section('F14 records taken in other time zones', () async {
      Future<StampPhoto> copyAs(String id, DateTime utc, int tz, String note) async {
        final name = '$id.jpg';
        await File(store.photoPath(photoA!.fileName)).copy(store.photoPath(name));
        final p = StampPhoto(
          id: id,
          fileName: name,
          projectId: store.currentProjectId,
          capturedAt: utc.toLocal(),
          latitude: 34.0522,
          longitude: -118.2437,
          altitude: 71,
          accuracy: 6,
          heading: 359.6,
          utcOffsetMinutes: tz,
        );
        store.photos.add(p);
        store.updateNote(p, note);
        return p;
      }

      tzWest = await t.runAsync(() => copyAs('img-west', DateTime.utc(2026, 7, 4, 7, 30, 5), -480, '=SUM(A1:A9)'));
      tzIndia = await t.runAsync(() => copyAs('img-india', DateTime.utc(2026, 7, 4, 3, 30, 5), 330, 'Crack, 2 mm "hairline"\nsecond line'));
      check(tzWest!.stampTime == '2026-07-03 23:30:05 -08:00', 'F14 −08:00 record (07:30 UTC on 4 July) reads 2026-07-03 23:30:05 -08:00 (${tzWest!.stampTime})');
      check(tzIndia!.stampTime == '2026-07-04 09:00:05 +05:30', 'F14 +05:30 record reads 2026-07-04 09:00:05 +05:30 (${tzIndia!.stampTime})');
      await settle(t, 800);
    });

    // ------------------------------------------------------------ F8 F9
    await section('F8 gallery', () async {
      await t.tap(find.textContaining(tx('Gallery ·', '相册 ·')));
      await settle(t, 2500);
      final n = store.photosForProject(store.currentProjectId).length;
      check(find.text(photoCount(n)).evaluate().isNotEmpty, 'F8 gallery shows the photo count ($n)');
      check(find.text(dayTitle(DateTime(2026, 7, 3))).evaluate().isNotEmpty,
          'F8 the −08:00 photo is filed under its own day (3 July 2026, not the device day)');
      check(find.text(dayTitle(DateTime(2026, 7, 4))).evaluate().isNotEmpty, 'F8 the +05:30 photo is filed under 4 July 2026');
      check(find.text('23:30 · 0° N').evaluate().isNotEmpty, 'F8 tile shows the stamp clock and bearing (23:30 · 0° N, heading 359.6°)');
      check(find.text('${two(captureTime.hour)}:${two(captureTime.minute)} · 214° SW').evaluate().isNotEmpty, 'F8 tile of the first capture reads time · 214° SW');
      await shot('e2e-03-gallery');
    });

    await section('F9 photo detail + note', () async {
      await t.tap(find.text('${two(captureTime.hour)}:${two(captureTime.minute)} · 214° SW'));
      await settle(t, 2500);
      for (final v in [dec(37.7456, 6), dec(-119.5936, 6), '${dec(1219.2, 1)} m', '214° SW', '±4 m', expectStamp(captureTime, offMin), photoA!.fileName]) {
        // The list builds lazily below the photo.
        if (find.text(v).evaluate().isEmpty) {
          await t.scrollUntilVisible(find.text(v), 150, scrollable: find.byType(Scrollable).first);
        }
        check(find.text(v).evaluate().isNotEmpty, 'F9 detail shows "$v"');
      }
      await t.scrollUntilVisible(find.byType(TextField), 150, scrollable: find.byType(Scrollable).first);
      await t.enterText(find.byType(TextField).first, 'Abutment B, north face — no cracks');
      await settle(t, 1800);
      check(photoA!.note == 'Abutment B, north face — no cracks', 'F9 note autosaves after typing stops');
      await shot('e2e-04-photo-detail');
      await backTo();
    });

    // ------------------------------------------------------- F11 settings
    await section('F11 settings pages', () async {
      await t.tap(find.byIcon(Icons.settings_outlined));
      await settle(t);
      await shot('e2e-05-settings');
      final rows = [tx('Language', '语言'), tx('Privacy policy', '隐私政策'), tx('Coordinate format', '坐标格式'), tx('Altitude unit', '海拔单位'),
        tx('Projects', '项目'), tx('How the stamp works', '水印是怎么烧进去的'), tx('Rate this app', '给我们评分'), tx('Restore purchases', '恢复购买'), tx('About', '关于')];
      for (final r in rows) {
        check(find.text(r).evaluate().isNotEmpty, 'F11 settings has "$r"');
      }
      final langY = t.getTopLeft(find.text(tx('Language', '语言')).first).dy;
      final privY = t.getTopLeft(find.text(tx('Privacy policy', '隐私政策')).first).dy;
      final proY = t.getTopLeft(find.text('SiteStamp Pro').first).dy;
      check(proY < langY && langY < privY, 'F11 order: Pro card, Language, Privacy policy');
      await tapText(tx('Privacy policy', '隐私政策'), last: true);
      final privacyLead = {
        'zh': "SiteStamp 不收集个人数据，也不会把设备上的个人数据发送给开发者。",
        'en': "SiteStamp does not collect personal data from your device or send it to the developer.",
        'zht': "SiteStamp 不會將裝置上的個人資料傳送給開發者。",
        'ja': "SiteStamp は端末上の個人データを開発者に送信しません。",
        'ko': "SiteStamp는 기기의 개인 데이터를 개발자에게 보내지 않습니다.",
        'de': "SiteStamp übermittelt keine personenbezogenen Daten von deinem Gerät an den Entwickler.",
        'fr': "SiteStamp ne transmet aucune donnée personnelle de votre appareil au développeur.",
        'es': "SiteStamp no envía los datos personales de tu dispositivo al desarrollador.",
        'pt': "O SiteStamp não envia dados pessoais do seu aparelho ao desenvolvedor.",
        'it': "SiteStamp non invia i dati personali del dispositivo allo sviluppatore.",
      }[lang]!;
      check(find.textContaining(privacyLead).evaluate().isNotEmpty, 'F11 privacy policy opens with its text');
      check(find.byKey(const ValueKey('privacy-online')).evaluate().isNotEmpty, 'F11 official privacy link is available');
      navNow().pop();
      await settle(t);
      await tapText(tx('How the stamp works', '水印是怎么烧进去的'), last: true);
      check(find.textContaining('EXIF').evaluate().isNotEmpty, 'F11 "How the stamp works" explains the pixels and EXIF');
      await shot('e2e-06-how-it-works');
      navNow().pop();
      await settle(t);
      await t.ensureVisible(find.text(tx('About', '关于')).last);
      await tapText(tx('About', '关于'), last: true);
      check(find.textContaining('SiteStamp').evaluate().isNotEmpty, 'F11 About opens');
      navNow().pop();
      await settle(t);
      // Altitude unit.
      await tapText(tx('Altitude unit', '海拔单位'));
      await tapText(tx('Feet', '英尺'), last: true);
      check(store.altUnit == AltUnit.feet, 'F11 altitude unit → feet');
      check(find.text(tx('Feet', '英尺')).evaluate().isNotEmpty, 'F11 altitude row shows Feet');
      await tapText(tx('Altitude unit', '海拔单位'));
      await tapText(tx('Metres', '米'), last: true);
      check(store.altUnit == AltUnit.meters, 'F11 altitude unit back to metres');
      // DMS is Pro.
      await tapText(tx('Coordinate format', '坐标格式'));
      await tapText(tx('Degrees, minutes, seconds (Pro)', '度分秒（Pro）'), last: true);
      await settle(t, 1200);
      check(paywallShown(), 'F12 DMS on the free plan opens the paywall');
      check(find.textContaining(tx('DMS coordinates are part of Pro', '度分秒坐标是 Pro 功能')).evaluate().isNotEmpty, 'F12 paywall says why (DMS)');
      check(find.textContaining(RegExp(r'[\$€£¥]\s?\d')).evaluate().isNotEmpty, 'F12 paywall shows a price');
      check(find.text(tx('Restore purchases', '恢复购买')).evaluate().isNotEmpty, 'F12 paywall has Restore purchases');
      check(find.text(tx('Terms of use', '使用条款')).evaluate().isNotEmpty && find.text(tx('Privacy policy', '隐私政策')).evaluate().isNotEmpty,
          'F12 paywall links terms and privacy');
      await shot('e2e-07-paywall-dms');
      await closePaywall();
      check(store.coordFormat == CoordFormat.decimal, 'F12 refused DMS gate leaves decimal coordinates');
      await backTo();
    });

    await section('F11 language switch', () async {
      await t.tap(find.byIcon(Icons.settings_outlined));
      await settle(t);
      await tapText(tx('Language', '语言'));
      await tapText(AppLanguage.label(zh ? 'en' : 'zh'), last: true);
      await settle(t, 2000);
      check(AppLanguage.effectiveCode == (zh ? 'en' : 'zh'), 'F11 language switches in the app');
      check(find.textContaining(zh ? 'Gallery ·' : '相册 ·').evaluate().isNotEmpty, 'F11 the home screen redraws in the new language at once');
      check(find.text(zh ? 'Default project' : '默认项目').evaluate().isNotEmpty, 'F11 the built-in project name follows the language');
      check(find.text(tx('Default project', '默认项目')).evaluate().isEmpty, 'F11 no run-language project name left after the switch');
      await shot('e2e-08-language-switched');
      // Back to the run language.
      await t.tap(find.byIcon(Icons.settings_outlined));
      await settle(t);
      await tapText(zh ? 'Language' : '语言');
      await tapText(AppLanguage.label(lang), last: true);
      await settle(t, 2000);
      check(AppLanguage.effectiveCode == lang, 'F11 language switched back to $lang');
    });

    // ------------------------------------------- F12 gates in the gallery
    await section('F12 PDF / CSV gates on the free plan', () async {
      await t.tap(find.textContaining(tx('Gallery ·', '相册 ·')));
      await settle(t, 2000);
      await tapText(tx('Select', '选择'));
      await t.tap(find.byType(PhotoTile).at(0));
      await t.tap(find.byType(PhotoTile).at(1));
      await settle(t, 800);
      check(find.text(nSelected(2)).evaluate().isNotEmpty, 'F12 two photos selected');
      await tapText(tx('PDF report', 'PDF 报告'), last: true);
      check(paywallShown() && find.textContaining(tx('PDF reports is part of Pro', 'PDF 报告 是 Pro 功能')).evaluate().isNotEmpty,
          'F12 PDF on the free plan opens the paywall with the reason');
      await closePaywall();
      check(find.text(nSelected(2)).evaluate().isNotEmpty, 'F12 selection survives the refused PDF gate');
      await tapText(tx('Export CSV', '导出 CSV'), last: true);
      check(paywallShown() && find.textContaining(tx('CSV export is part of Pro', 'CSV 导出 是 Pro 功能')).evaluate().isNotEmpty,
          'F12 CSV on the free plan opens the paywall with the reason');
      await closePaywall();
      check(find.text(nSelected(2)).evaluate().isNotEmpty, 'F12 selection survives the refused CSV gate');
      await tapText(tx('Cancel', '取消'));
      await backTo();
    });

    // -------------------------------------- F12 purchase → new project
    const longName = 'Sacramento River east levee seepage cutoff wall, Reach 3 north abutment inspection programme 2026 phase two';
    await section('F12/F10 new project gate, purchase lands, long name', () async {
      // The header (project name + chevron) opens the project sheet.
      await t.tap(find.text(store.projectName(store.currentProjectId)).first);
      await settle(t);
      await shot('e2e-09-project-sheet-free');
      await tapText(tx('New project', '新项目'), last: true);
      await settle(t, 1000);
      check(paywallShown(), 'F12 New project on the free plan opens the paywall');
      check(store.projects.length == 1, 'F10 free plan still has one project');
      // The purchase lands (simulated, see header): the paywall closes itself
      // and the gated action continues with the name sheet.
      store.unlockPro();
      PurchaseService.instance.unlocked.value++;
      await settle(t, 1800);
      check(!paywallShown(), 'F12 paywall closes itself when Pro lands');
      check(find.text(tx('Project', '项目名称')).evaluate().isNotEmpty, 'F12 the gated "New project" continues to the name sheet');
      await t.enterText(find.byType(TextField).last, longName);
      await settle(t, 400);
      await tapText(tx('Save', '保存'), last: true);
      await settle(t, 1500);
      check(store.projects.length == 2 && store.projectName(store.currentProjectId) == longName, 'F10 Pro creates the project and switches to it');
      await shot('e2e-10-long-project-name');
    });

    StampPhoto? photoD;
    await section('F13 Pro capture: DMS and no tag', () async {
      await t.tap(find.byIcon(Icons.settings_outlined));
      await settle(t);
      await tapText(tx('Coordinate format', '坐标格式'));
      await tapText(tx('Degrees, minutes, seconds', '度分秒'), last: true);
      check(store.coordFormat == CoordFormat.dms, 'F13 Pro: DMS selected without a paywall');
      await backTo();
      final r = StampReading(latitude: lat, longitude: lon, altitude: 1219.2, accuracy: 4, heading: 214, time: captureTime.add(const Duration(minutes: 3)));
      photoD = await t.runAsync<StampPhoto?>(() => shutter(r, srcA));
      final saved = (await t.runAsync(() async => img.decodeJpg(File(store.photoPath(photoD!.fileName)).readAsBytesSync())))!;
      final bandTop = 1600 - (1200 * 0.335).round();
      StampData sd(String? tag) => StampData(
            project: longName,
            accuracy: '±4 m',
            latitude: expectDms(lat, true),
            longitude: expectDms(lon, false),
            altitude: '1219.2 m',
            heading: 214,
            time: expectStamp(r.time, offMin),
            tag: tag,
          );
      final noTag = strongDiff(saved, (await t.runAsync(() => renderBand(srcA, sd(null))))!, bandTop - 4, 1600);
      final withTag = strongDiff(saved, (await t.runAsync(() => renderBand(srcA, sd('SiteStamp'))))!, bandTop - 4, 1600);
      debugPrint('INFO Pro band diff: no tag $noTag, with tag $withTag');
      check(noTag < 400 && withTag > 4 * (noTag < 40 ? 40 : noTag),
          'F13 Pro photo: DMS ${expectDms(lat, true)} ${expectDms(lon, false)}, long project name, no SiteStamp tag');
      await settle(t, 1000);
      await t.tap(find.bySemanticsLabel(tx('Open the latest photo', '查看刚拍的照片')));
      await settle(t, 2000);
      await shot('e2e-11-stamped-photo-pro-dms');
      await backTo();
      // Back to decimal for the exports.
      await t.tap(find.byIcon(Icons.settings_outlined));
      await settle(t);
      await tapText(tx('Coordinate format', '坐标格式'));
      await tapText(tx('Decimal degrees', '十进制度'), last: true);
      check(store.coordFormat == CoordFormat.decimal, 'F11 coordinate format back to decimal');
      await backTo();
    });

    await section('F10 projects: rename, switch, delete with photos', () async {
      await t.tap(find.byIcon(Icons.settings_outlined));
      await settle(t);
      await tapText(tx('Projects', '项目'));
      await shot('e2e-12-projects');
      // Rename the default project to something CSV must quote.
      final defaultId = store.projects.first.id;
      await t.tap(find.text(tx('Rename', '重命名')).first);
      await settle(t);
      await t.enterText(find.byType(TextField).last, 'Levee, Reach 3 "North"');
      await tapText(tx('Save', '保存'), last: true);
      check(store.projectName(defaultId) == 'Levee, Reach 3 "North"', 'F10 rename project');
      // Delete the long-named project and its photo.
      final longId = store.currentProjectId;
      final dFile = File(store.photoPath(photoD!.fileName));
      check(dFile.existsSync(), 'F10 the long project has its photo on disk');
      await t.ensureVisible(find.text(tx('Delete project', '删除项目')).last);
      await settle(t, 400);
      await t.tap(find.text(tx('Delete project', '删除项目')).last);
      await settle(t, 800);
      check(find.textContaining(tx('cannot be undone', '无法恢复')).evaluate().isNotEmpty, 'F10 delete asks for confirmation and says it is permanent');
      await tapText(tx('Delete', '删除'), last: true);
      await settle(t, 1200);
      check(!store.projects.any((p) => p.id == longId), 'F10 project deleted');
      check(!dFile.existsSync() && !store.photos.any((p) => p.id == photoD!.id), 'F10 its photos are deleted from the device');
      check(store.currentProjectId == defaultId, 'F10 current project falls back to the remaining one');
      await backTo();
      check(find.text('Levee, Reach 3 "North"').evaluate().isNotEmpty, 'F10 camera header shows the current project');
    });

    // --------------------------------------------------------------- F20
    await section('F20 background / foreground', () async {
      final s = app.tool.sensors;
      check(s.started, 'F20 sensors running in the foreground');
      // No pumping while paused: the engine schedules no frames then.
      for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        binding.handleAppLifecycleStateChanged(st);
      }
      final stoppedInBackground = !s.started;
      for (final st in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        binding.handleAppLifecycleStateChanged(st);
      }
      check(stoppedInBackground, 'F20 GPS and compass stop in the background');
      await settle(t, 2000);
      check(s.started, 'F20 GPS and compass restart on return');
      check(find.textContaining(tx('Gallery ·', '相册 ·')).evaluate().isNotEmpty, 'F20 home screen intact after the round trip');
    });

    // --------------------------------------------------------------- F19
    await section('F19 persistence after restart', () async {
      await settle(t, 1500); // let the atomic writes land
      final again = FieldStampStore();
      await t.runAsync(() => again.load());
      check(again.pro, 'F19 Pro survives a restart');
      check(again.photos.length == store.photos.length, 'F19 ${store.photos.length} photo records survive');
      check(again.projects.map((p) => p.name).join('|') == store.projects.map((p) => p.name).join('|'), 'F19 projects survive');
      final a = again.photos.firstWhere((p) => p.id == photoA!.id);
      check(a.note == 'Abutment B, north face — no cracks', 'F19 note survives');
      final w = again.photos.firstWhere((p) => p.id == 'img-west');
      check(w.utcOffsetMinutes == -480 && w.stampTime == '2026-07-03 23:30:05 -08:00', 'F19 capture time zone survives');
      check(File(again.photoPath(a.fileName)).existsSync(), 'F19 photo file still on disk');
    });

    // ---------------------------------------------- F15 F16 F17 F18 (share sheets last)
    final pdfAt = DateTime.now();
    await section('F16 PDF report', () async {
      // PDF first: its preview is the last screen shot before a share sheet stays up.
      await backTo();
      await t.tap(find.textContaining(tx('Gallery ·', '相册 ·')));
      await settle(t, 2000);
      await tapText(tx('Select', '选择'));
      await t.tap(find.byType(PhotoTile).at(0));
      await t.tap(find.byType(PhotoTile).at(1));
      await t.tap(find.byType(PhotoTile).at(2));
      await settle(t, 600);
      await tapText(tx('PDF report', 'PDF 报告'), last: true);
      await settle(t, 2500);
      check(find.text(tx('Inspection record', '巡检记录')).evaluate().isNotEmpty, 'F16 report preview opens');
      check(find.text(nPages(3)).evaluate().isNotEmpty, 'F16 preview says 3 pages');
      await shot('e2e-15-pdf-preview');
      await tapText(tx('Share PDF report', '分享 PDF 报告'), last: true);
      File? f;
      for (var i = 0; i < 60 && f == null; i++) {
        await settle(t, 500);
        f = await newestTemp('sitestamp-report', 'pdf', pdfAt);
      }
      check(f != null, 'F16 PDF file written for the share sheet');
      await settle(t, 1500);
      final bytes = f!.readAsBytesSync();
      final head = latin1.decode(bytes.sublist(0, 5));
      check(head == '%PDF-' && latin1.decode(bytes.sublist(bytes.length - 8)).contains('%%EOF'), 'F16 file is a complete PDF (${bytes.length} bytes)');
      final txt = pdfText(bytes);
      final pages = RegExp(r'/Type\s*/Page(?![s\w])').allMatches(txt).length;
      check(pages == 3, 'F16 one page per photo ($pages pages for 3 photos)');
      final images = RegExp(r'/Subtype\s*/Image').allMatches(txt).length;
      check(images >= 3, 'F16 every page embeds its photo ($images images)');
      check(txt.contains('/FontFile2'), 'F16 PDF embeds its font (CJK project names render)');
      await shot('e2e-16-pdf-share-sheet');
    });

    final csvAt = DateTime.now();
    await section('F15 CSV ledger', () async {
      await backTo();
      await t.tap(find.textContaining(tx('Gallery ·', '相册 ·')));
      await settle(t, 2000);
      await tapText(tx('Select', '选择'));
      // Tiles are built lazily: walk the grid in display order, scrolling
      // down for any tile not built yet.
      final ids = store.photosForProject(store.currentProjectId).map((p) => p.id).toList();
      final count = ids.length;
      for (final id in ids) {
        final f = find.byWidgetPredicate((w) => w is PhotoTile && w.photo.id == id);
        for (var k = 0; k < 8 && f.evaluate().isEmpty; k++) {
          await t.drag(find.byType(CustomScrollView), const Offset(0, -250));
          await settle(t, 400);
        }
        await t.ensureVisible(f);
        await settle(t, 300);
        await t.tap(f);
        await settle(t, 300);
      }
      check(find.text(nSelected(count)).evaluate().isNotEmpty, 'F15 all $count photos selected');
      await shot('e2e-13-select-export');
      await tapText(tx('Export CSV', '导出 CSV'), last: true);
      await settle(t, 2500);
      final f = await newestTemp('sitestamp-ledger', 'csv', csvAt);
      check(f != null, 'F15 CSV file written for the share sheet');
      final bytes = f!.readAsBytesSync();
      check(bytes.length > 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF, 'F15 CSV starts with a UTF-8 BOM');
      final rows = parseCsv(utf8.decode(bytes.sublist(3)));
      check(rows.first.join(',') == csvHeader() && rows.first.length == 9, 'F15 CSV header in the app language, nine columns (${rows.first.join(',')})');
      final data = rows.skip(1).where((r) => r.length > 1).toList();
      check(data.length == count, 'F15 one row per selected photo (${data.length}/$count)');
      check(data.every((r) => r.length == 9), 'F15 every row has 9 fields (quoting holds)');
      Map<String, String> rowOf(String file) {
        final r = data.firstWhere((r) => r[0] == file, orElse: () => const []);
        if (r.isEmpty) return const {};
        const keys = ['file', 'project', 'timestamp', 'latitude', 'longitude', 'altitude_m', 'accuracy_m', 'heading_deg', 'note'];
        return {for (var i = 0; i < 9; i++) keys[i]: r[i]};
      }

      final a = rowOf(photoA!.fileName);
      check(a['project'] == 'Levee, Reach 3 "North"', 'F15 project with comma and quotes round-trips (${a['project']})');
      check(a['timestamp'] == expectStamp(captureTime, offMin), 'F15 timestamp with offset (${a['timestamp']})');
      check(a['latitude'] == '37.745600' && a['longitude'] == '-119.593600', 'F15 lat/lon 6 dp');
      check(a['altitude_m'] == '1219.2' && a['accuracy_m'] == '4.0' && a['heading_deg'] == '214', 'F15 altitude, accuracy, heading');
      check(a['note'] == 'Abutment B, north face — no cracks', 'F15 note with comma and dash round-trips');
      final w = rowOf('img-west.jpg');
      check(w['timestamp'] == '2026-07-03 23:30:05 -08:00', 'F14 CSV keeps the −08:00 capture zone (${w['timestamp']})');
      check(w['note'] == "'=SUM(A1:A9)", 'F15 formula-looking note is defused (${w['note']})');
      check(w['heading_deg'] == '0', 'F15 heading 359.6° is written as 0 (${w['heading_deg']})');
      final ind = rowOf('img-india.jpg');
      check(ind['timestamp'] == '2026-07-04 09:00:05 +05:30', 'F14 CSV keeps the +05:30 zone (${ind['timestamp']})');
      check(ind['note'] == 'Crack, 2 mm "hairline"\nsecond line', 'F15 note with comma, quotes and a newline round-trips');
      final b = rowOf(photoB!.fileName);
      check(b['latitude'] == '' && b['longitude'] == '' && b['altitude_m'] == '', 'F15 no-fix photo has empty coordinates');
      await shot('e2e-14-csv-share-sheet');
    });

    await section('F17 delete selected photos', () async {
      await backTo();
      await t.tap(find.textContaining(tx('Gallery ·', '相册 ·')));
      await settle(t, 2000);
      final before = store.photosForProject(store.currentProjectId).length;
      final victim = store.photosForProject(store.currentProjectId).first; // newest = first tile
      final file = File(store.photoPath(victim.fileName));
      await tapText(tx('Select', '选择'));
      await t.tap(find.byType(PhotoTile).at(0));
      await settle(t, 600);
      await tapText(nDelete(1), last: true);
      await settle(t, 800);
      check(find.textContaining(tx('cannot be undone', '无法恢复')).evaluate().isNotEmpty, 'F17 delete confirmation says it is permanent');
      await tapText(tx('Delete', '删除'), last: true);
      await settle(t, 1500);
      check(store.photosForProject(store.currentProjectId).length == before - 1, 'F17 record removed');
      check(!file.existsSync(), 'F17 JPEG removed from the device');
      await shot('e2e-17-after-delete');
    });

    await section('F18 share a photo + restore purchases', () async {
      await t.tap(find.byType(PhotoTile).first);
      await settle(t, 2000);
      await tapText(tx('Share photo', '分享照片'), last: true);
      await settle(t, 2500);
      check(find.textContaining(tx('Share failed', '分享失败')).evaluate().isEmpty, 'F18 Share photo opens the system sheet without an error');
      await shot('e2e-18-share-photo');
      await backTo();
      await t.tap(find.byIcon(Icons.settings_outlined));
      await settle(t);
      await t.ensureVisible(find.text(tx('Restore purchases', '恢复购买')).last);
      await t.tap(find.text(tx('Restore purchases', '恢复购买')).last);
      await settle(t, 1500);
      final notice = find.byType(SnackBar).evaluate().isNotEmpty;
      check(notice, 'F11 Restore purchases answers with a visible message');
      await shot('e2e-19-restore');
    });

    FlutterError.onError = prevOnError;
    for (final e in frameworkErrors) {
      debugPrint('framework error: ${e.split('\n').take(3).join(' | ')}');
    }
    check(frameworkErrors.isEmpty, 'no framework errors (overflow, exceptions) during the run (${frameworkErrors.length})');
    debugPrint('E2E SUMMARY: ${checks - failures.length}/$checks PASS, ${failures.length} FAIL (lang=$lang)');
    for (final f in failures) {
      debugPrint('E2E FAIL: $f');
    }
    expect(failures, isEmpty);
  });
}
