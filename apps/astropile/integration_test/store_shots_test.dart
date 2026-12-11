// Store / design-check screenshots (scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml).
//
// Walks the whole flow on the real engine: a synthetic five-frame burst of a
// star field (each frame shifted a few pixels, fresh sensor noise per frame,
// one frame out of focus so the report has a real rejection) is imported the
// same way the in-app burst is, then stacked, and every screen on the way is
// captured — frames, calibration, run, result, report, settings, paywall.
import 'dart:io';
import 'dart:math' as math;

import 'package:astropile/core/l10n.dart';
import 'package:astropile/main.dart' as app;
import 'package:astropile/tool/engine/picker.dart';
import 'package:astropile/tool/pro.dart';
import 'package:astropile/tool/ui/ds_widgets.dart';
import 'package:astropile/tool/ui/frames_screen.dart';
import 'package:astropile/tool/ui/report_screen.dart';
import 'package:astropile/tool/ui/result_screen.dart';
import 'package:astropile/tool/ui/run_screen.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';

import 'expect_l10n.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');
/// Button text in the running language (see expect_l10n.dart).
String l(String en, String zh) =>
    lang == 'en' ? en : lang == 'zh' ? zh : kExpect[en]?[lang] ?? en;

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<bool> waitFor(WidgetTester t, Finder f, {int seconds = 180}) async {
  for (var i = 0; i < seconds * 10; i++) {
    if (f.evaluate().isNotEmpty) return true;
    await t.pump(const Duration(milliseconds: 100));
  }
  return f.evaluate().isNotEmpty;
}

class SkyStar {
  SkyStar(this.x, this.y, this.peak, this.r, this.g, this.b);
  final double x, y, peak, r, g, b;
}

/// One sky, rendered as several exposures. Frame [i] is shifted by a few
/// pixels and gets its own noise; [blur] widens every star (a frame the
/// focus slipped on), which the quality gate rejects.
List<int> renderFrame(List<SkyStar> stars, int w, int h, int i, {bool blur = false, required int seed}) {
  final rnd = math.Random(seed);
  final dx = 3.4 * i, dy = -2.2 * i;
  final sigma = blur ? 4.2 : 1.3;
  final r = List<double>.filled(w * h, 0), g = List<double>.filled(w * h, 0), b = List<double>.filled(w * h, 0);
  // Sky: dark blue-grey with a faint glow towards one corner and a soft band
  // of nebulosity across the middle, so the stretched result has structure.
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final sx = x - dx, sy = y - dy;
      final glow = 6.0 * (sx / w + (h - sy) / h) / 2;
      final band = 7.0 * math.exp(-math.pow((sy - h * 0.5 - (sx - w * 0.5) * 0.35) / (h * 0.12), 2));
      final k = y * w + x;
      r[k] = 14 + glow + band * 1.0;
      g[k] = 15 + glow + band * 0.55;
      b[k] = 20 + glow * 0.8 + band * 0.85;
    }
  }
  final rad = (sigma * 4).ceil();
  for (final s in stars) {
    final cx = s.x + dx, cy = s.y + dy;
    final x0 = math.max(0, cx.floor() - rad), x1 = math.min(w - 1, cx.ceil() + rad);
    final y0 = math.max(0, cy.floor() - rad), y1 = math.min(h - 1, cy.ceil() + rad);
    final peak = blur ? s.peak * (1.3 / sigma) * (1.3 / sigma) * 2.2 : s.peak;
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final d2 = (x - cx) * (x - cx) + (y - cy) * (y - cy);
        final v = peak * math.exp(-d2 / (2 * sigma * sigma));
        final k = y * w + x;
        r[k] += v * s.r;
        g[k] += v * s.g;
        b[k] += v * s.b;
      }
    }
  }
  final im = img.Image(width: w, height: h);
  int px(double v) => v.round().clamp(0, 255);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final k = y * w + x;
      // Sensor noise, independent per frame: this is what stacking removes.
      final n = (rnd.nextDouble() + rnd.nextDouble() + rnd.nextDouble() - 1.5) * 9;
      im.setPixelRgb(x, y, px(r[k] + n), px(g[k] + n * 0.9), px(b[k] + n * 1.1));
    }
  }
  return img.encodeJpg(im, quality: 93);
}

Future<List<String>> writeBurst(Directory dir) async {
  const w = 1200, h = 900;
  final rnd = math.Random(7);
  final stars = <SkyStar>[];
  const tints = [
    (1.0, 1.0, 1.0),
    (0.82, 0.9, 1.0),
    (1.0, 0.86, 0.68),
    (1.0, 0.95, 0.85),
  ];
  while (stars.length < 260) {
    final x = 40 + rnd.nextDouble() * (w - 80), y = 40 + rnd.nextDouble() * (h - 80);
    if (stars.any((s) => (s.x - x).abs() < 12 && (s.y - y).abs() < 12)) continue;
    // Mostly faint stars, a few bright ones — the shape of a real field.
    final peak = 25 + 210 * math.pow(rnd.nextDouble(), 4);
    final t = tints[rnd.nextInt(tints.length)];
    stars.add(SkyStar(x, y, peak.toDouble(), t.$1, t.$2, t.$3));
  }
  final paths = <String>[];
  for (var i = 0; i < 5; i++) {
    final f = File('${dir.path}/IMG_${4810 + i}.jpg');
    await f.writeAsBytes(renderFrame(stars, w, h, i, blur: i == 3, seed: 100 + i));
    paths.add(f.path);
  }
  return paths;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store shots', (t) async {
    await AppLanguage.set(lang);
    await app.tool.store.load();
    final screen = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: screen, child: const app.AstroPileApp()));
    final screenshots = <Map<String, Object?>>[];
    binding.reportData = {'screenshots': screenshots};
    Future<void> capture(String name) async {
      await t.pump();
      final context = screen.currentContext!;
      if (!context.mounted) return;
      final boundary = context.findRenderObject()! as RenderRepaintBoundary;
      final ratio = View.of(context).devicePixelRatio;
      final bytes = await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: ratio);
        try {
          return (await image.toByteData(format: ui.ImageByteFormat.png))!
              .buffer.asUint8List();
        } finally {
          image.dispose();
        }
      });
      expect(bytes, isNotNull, reason: 'Failed to capture $name');
      screenshots.add({'screenshotName': name, 'bytes': bytes});
    }
    await settle(t, 3000);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);

    // Same import path as the in-app burst.
    final dir = await Directory.systemTemp.createTemp('shots');
    final paths = await t.runAsync(() => writeBurst(dir));
    final imported = await t.runAsync(() => FrameImporter.fromPaths(paths!));
    expect(imported!.frames.length, 5, reason: imported.skipped.join('\n'));
    nav.push(MaterialPageRoute(
      builder: (_) => FramesScreen(
        store: app.tool.store,
        frames: imported.frames,
        scratchDir: imported.scratchDir,
      ),
    ));
    await settle(t, 2500);
    await capture('02-frames');

    await t.tap(find.text(l('Calibration · optional', '校准 · 可选')));
    await settle(t);
    await capture('03-calibration');
    nav.pop();
    await settle(t);

    await t.tap(find.descendant(of: find.byType(FramesScreen), matching: find.byType(DsButton)).last);
    expect(await waitFor(t, find.byType(RunScreen), seconds: 20), isTrue);
    // A moment into the run: the progress, the current frame and the first
    // residuals are on screen.
    await waitFor(t, find.textContaining(l('Frame 3 of', '第 3 / ')), seconds: 60);
    await settle(t, 400);
    await capture('04-run');

    expect(await waitFor(t, find.byType(ResultScreen), seconds: 240), isTrue);
    await settle(t, 2500);
    await capture('05-result');

    await t.tap(find.text(l('View report', '查看报告')));
    expect(await waitFor(t, find.byType(ReportScreen), seconds: 10), isTrue);
    await settle(t);
    await capture('06-report');

    nav.popUntil((r) => r.isFirst);
    // Home now shows the stack that was just made, with its residual strip.
    await settle(t, 2500);
    await capture('01-home');
    await t.tap(find.byIcon(Icons.settings_outlined).first);
    await settle(t);
    await capture('07-settings');
    nav.push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
    await settle(t);
    await capture('08-paywall');
  });
}
