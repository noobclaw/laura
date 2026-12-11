// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Seeds illustrative nights from
// design/ui/assets/night-demo.json (not a real recording).
import 'package:autosnore/core/l10n.dart';
import 'package:autosnore/main.dart' as app;
import 'package:autosnore/tool/app_theme.dart';
import 'package:autosnore/tool/models.dart';
import 'package:autosnore/tool/recording_screen.dart';
import 'package:autosnore/tool/ui/ds_tokens.dart';
import 'package:autosnore/tool/ui/history_screen.dart';
import 'package:autosnore/tool/ui/paywall_screen.dart';
import 'package:autosnore/tool/ui/settings_screen.dart';
import 'package:autosnore/tool/ui/trends_screen.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

/// [seconds from start, length s, peak dBFS] — the demo night.
const demo = [
  [400, 49, -40],
  [1020, 49, -37.8],
  [1640, 49, -35.6],
  [2260, 49, -33.4],
  [2880, 49, -31.2],
  [3500, 49, -29],
  [4120, 49, -26.8],
  [4740, 49, -40],
  [5360, 49, -37.8],
  [5980, 49, -35.6],
  [6600, 49, -33.4],
  [7220, 49, -31.2],
  [7840, 49, -29],
  [8460, 49, -26.8],
  [9080, 49, -40],
  [9700, 49, -37.8],
  [10320, 49, -35.6],
  [10940, 49, -33.4],
  [11560, 48, -31.2],
  [12180, 48, -29],
  [12800, 48, -26.8],
  [13420, 48, -40],
  [14040, 39, -28.4],
  [14660, 48, -35.6],
  [15280, 48, -33.4],
  [15900, 48, -31.2],
  [16520, 48, -29],
  [17140, 48, -26.8],
  [17760, 48, -40],
  [18380, 48, -37.8],
  [19000, 48, -35.6],
  [19800, 43, -25.8],
  [20240, 48, -31.2],
  [20860, 48, -29],
  [21480, 48, -26.8],
  [21840, 68, -18.2],
  [22720, 48, -37.8],
  [23340, 48, -35.6],
  [23960, 48, -33.4],
  [24580, 48, -31.2],
  [25200, 48, -29],
  [25820, 48, -26.8]
];

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

SleepSession night(int daysAgo, {int keep = 42, double sens = 0.5}) {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day - daysAgo - 1, 23, 8).millisecondsSinceEpoch;
  final events = <SnoreEvent>[];
  for (var i = 0; i < demo.length && events.length < keep; i++) {
    final e = demo[i];
    events.add(SnoreEvent(
      startMs: start + (e[0] as int) * 1000,
      durationMs: (e[1] as int) * 1000,
      peakDb: e[2].toDouble(),
      avgDb: e[2].toDouble() - 4,
    ));
  }
  return SleepSession(id: 'demo-$daysAgo', startMs: start, endMs: start + 26640 * 1000, events: events, sensitivity: sens);
}

class _Live extends ChangeNotifier implements LiveRecordingSource {
  @override
  double level = 0.35;
  @override
  bool stalled = false;
  @override
  int elapsedMs = (2 * 3600 + 14 * 60 + 32) * 1000;
  @override
  int eventCount = 11;
  @override
  double currentDb = -44;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store shots', (t) async {
    await AppLanguage.set(lang);
    final screen = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: screen, child: const app.AutoSnoreApp()));
    final screenshots = <Map<String, Object?>>[];
    binding.reportData = {'screenshots': screenshots};
    Future<void> capture(String name) async {
      await t.pump();
      final context = screen.currentContext!;
      if (!context.mounted) {
        throw StateError('Screenshot target was unmounted before capturing $name');
      }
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
    final store = app.tool.store;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    store.markBriefingSeen();
    // Seven nights, oldest first; the newest is the 42-event demo night.
    const counts = [50, 60, 44, 55, 41, 42];
    for (var i = 0; i < counts.length; i++) {
      store.addSession(night(6 - i, keep: counts[i]));
    }
    store.addSession(night(0));
    await settle(t, 2000);
    await capture('01-home');

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute(
      builder: (_) => Theme(
        data: buildAppTheme(Brightness.dark),
        child: Builder(
          builder: (ctx) => Scaffold(
            backgroundColor: DsColors.of(ctx).bg,
            body: SafeArea(child: RecordingView(source: _Live(), onStop: () {})),
          ),
        ),
      ),
    ));
    await settle(t, 2500);
    await capture('02-recording');
    nav.pop();
    await settle(t);

    await t.tap(find.text(tr(zh: '打开报告', en: 'Open report', zht: '打開報告', ja: 'レポートを開く', ko: '리포트 열기', de: 'Bericht öffnen', fr: 'Ouvrir le rapport', es: 'Abrir informe', pt: 'Abrir relatório', it: 'Apri report')));
    await settle(t, 2000);
    await capture('03-report');
    nav.pop();
    await settle(t);

    store.unlockPro();
    await settle(t, 500);
    nav.push(MaterialPageRoute(builder: (_) => TrendsScreen(store: store)));
    await settle(t, 2000);
    await capture('04-trends');
    nav.pop();
    await settle(t);

    nav.push(MaterialPageRoute(builder: (_) => HistoryScreen(store: store)));
    await settle(t, 2000);
    await capture('05-history');
    nav.pop();
    await settle(t);

    store.pro = false;
    nav.push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
    await settle(t, 2000);
    await capture('06-settings');
    nav.push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => PaywallScreen(store: store)));
    await settle(t, 2000);
    await capture('07-paywall');
    nav.pop();
    await settle(t);
    nav.pop();
    await settle(t);
  });
}
