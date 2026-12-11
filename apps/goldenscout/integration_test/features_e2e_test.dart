// GoldenScout — G8e feature acceptance on the iOS simulator.
//
// Every user-facing feature, from PLAN.md, store/listing.md, store-aso
// spec.json (com.noobclaw.goldenscout) and the UI itself:
//
//  G1  Today: place, date and time zone, 24-hour light dial, next golden
//      window with countdown, the day's schedule (blue AM, sunrise + bearing,
//      golden AM, solar noon + peak altitude, golden PM, sunset + bearing,
//      blue PM), moon phase line, "offline ephemeris".
//  G2  The times are right: checked against an independent NOAA solar
//      calculation written in this file, for many places.
//  G3  Polar night / midnight sun / edge latitudes (±90°, ±180°): a plain
//      explanation, "—" for events that do not happen, no crash.
//  G4  Far-away spots: zone estimated from longitude, labelled as such;
//      the device zone otherwise (store copy).
//  G5  Spots: use current location; add a spot by name + coordinates with
//      validation (range, NaN, decimal comma); one free saved spot, more is
//      Pro; rename; delete with Undo; select a spot.
//  G6  Plan (Pro): any date (week strip, calendar), the date's dial, the
//      next seven days table; the free plan sees today plus a lock.
//  G7  Sun & moon compass: sun / moon direction and altitude now, sunset
//      bearing, the phone's heading and a "turn N° left/right" instruction;
//      a clear message when there is no compass.
//  G8  Moon details (Pro): phase and % lit, moonrise, moonset, direction.
//  G9  Share the light as a 1080 × 1350 image; exact coordinates hidden
//      unless switched on.
//  G10 Settings: Pro card + price, language switch, privacy policy, rate,
//      restore purchases, about. Paywall on every Pro gate with price,
//      unlock, restore; a purchase landing closes it and the action goes on.
//  G11 Persistence across a restart; compass stops in the background.
//
// SYNTHETIC INPUTS:
//  * Location permission cannot be granted from inside the test, so "Use
//    current location" is only checked up to its prompt; the current place
//    is then set with store.useCurrentLocation() at the workflow's simulator
//    location (Yosemite Valley 37.7456, -119.5936), the call the button makes
//    after a fix.
//  * The simulator has no magnetometer: compass headings are fed through the
//    flutter_compass event channel, i.e. through the plugin's Dart side and
//    SensorHub's own filtering.
//  * A Pro purchase "landing" is store.unlockPro() plus the
//    PurchaseService.unlocked bump the real purchase stream makes.
//  * The share sheet cannot be completed; the PNG is read back from the
//    temp folder where the app writes it before the sheet opens.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:goldenscout/core/branding.dart';
import 'package:goldenscout/core/l10n.dart';
import 'package:goldenscout/core/purchase.dart';
import 'package:goldenscout/main.dart' as app;
import 'package:goldenscout/tool/location_store.dart';
import 'package:goldenscout/tool/models.dart';
import 'package:goldenscout/tool/ui/almanac.dart';
import 'package:goldenscout/tool/ui/dial.dart';
import 'package:goldenscout/tool/ui/home_shell.dart';
import 'package:goldenscout/tool/ui/plan_screen.dart';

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

/// A decimal number as the app shows it (3.5 or 3,5).
double num1(String s) => double.parse(s.replaceAll(',', '.'));

/// "Turn 40° right" in the run language.
String turnLabel(int n, bool right) => switch (lang) {
      'zh' => right ? '向右转 $n°' : '向左转 $n°',
      'zht' => right ? '向右轉 $n°' : '向左轉 $n°',
      'ja' => right ? '右へ $n°' : '左へ $n°',
      'ko' => right ? '오른쪽으로 $n°' : '왼쪽으로 $n°',
      'de' => right ? '$n° nach rechts' : '$n° nach links',
      'fr' => right ? 'Tournez de $n° à droite' : 'Tournez de $n° à gauche',
      'es' => right ? 'Gira $n° a la derecha' : 'Gira $n° a la izquierda',
      'pt' => right ? 'Vire $n° à direita' : 'Vire $n° à esquerda',
      'it' => right ? 'Gira di $n° a destra' : 'Gira di $n° a sinistra',
      _ => right ? 'Turn $n° right' : 'Turn $n° left',
    };

/// "Phone bearing 147°" fragment in the run language.
String phoneBearing(int h) => switch (lang) {
      'zh' => '手机朝向 $h°', 'zht' => '手機朝向 $h°', 'ja' => '端末の向き $h°', 'ko' => '휴대폰 방위 $h°',
      'de' => 'Telefon $h°', 'fr' => 'Téléphone $h°', 'es' => 'Teléfono $h°', 'pt' => 'Celular $h°', 'it' => 'Telefono $h°',
      _ => 'Phone bearing $h°',
    };

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

String two(int n) => n.toString().padLeft(2, '0');
double rad(double d) => d * math.pi / 180;
double deg(double r) => r * 180 / math.pi;
double julian(DateTime utc) => utc.millisecondsSinceEpoch / 86400000.0 + 2440587.5;

// ---------------------------------------------------------------------------
// Independent references (NOAA solar calculator equations; Astronomical
// Almanac low-precision Moon). Nothing here comes from lib/.

class Sun {
  const Sun(this.alt, this.az, this.lambda);
  final double alt, az, lambda;
}

Sun noaaSun(DateTime when, double lat, double lon) {
  final utc = when.toUtc();
  final t = (julian(utc) - 2451545.0) / 36525.0;
  final l0 = (280.46646 + t * (36000.76983 + t * 0.0003032)) % 360;
  final m = 357.52911 + t * (35999.05029 - 0.0001537 * t);
  final e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t);
  final mr = rad(m);
  final c = math.sin(mr) * (1.914602 - t * (0.004817 + 0.000014 * t)) +
      math.sin(2 * mr) * (0.019993 - 0.000101 * t) +
      math.sin(3 * mr) * 0.000289;
  final omega = 125.04 - 1934.136 * t;
  final lambda = l0 + c - 0.00569 - 0.00478 * math.sin(rad(omega));
  final eps0 = 23 + (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60;
  final eps = eps0 + 0.00256 * math.cos(rad(omega));
  final decl = math.asin(math.sin(rad(eps)) * math.sin(rad(lambda)));
  final y = math.pow(math.tan(rad(eps / 2)), 2).toDouble();
  final l0r = rad(l0);
  final eqTime = 4 *
      deg(y * math.sin(2 * l0r) -
          2 * e * math.sin(mr) +
          4 * e * y * math.sin(mr) * math.cos(2 * l0r) -
          0.5 * y * y * math.sin(4 * l0r) -
          1.25 * e * e * math.sin(2 * mr));
  final utcMin = utc.hour * 60 + utc.minute + utc.second / 60 + utc.millisecond / 60000;
  final tst = ((utcMin + eqTime + 4 * lon) % 1440 + 1440) % 1440;
  final ha = rad(tst / 4 - 180);
  final latR = rad(lat);
  final sinAlt = (math.sin(latR) * math.sin(decl) + math.cos(latR) * math.cos(decl) * math.cos(ha)).clamp(-1.0, 1.0);
  final alt = deg(math.asin(sinAlt));
  final az = (deg(math.atan2(math.sin(ha), math.cos(ha) * math.sin(latR) - math.tan(decl) * math.cos(latR))) + 180) % 360;
  return Sun(alt, az, lambda % 360);
}

/// Geocentric Moon altitude/azimuth and ecliptic longitude.
Sun lowPrecisionMoon(DateTime when, double lat, double lon) {
  final utc = when.toUtc();
  final jd = julian(utc);
  final t = (jd - 2451545.0) / 36525.0;
  double s(double d) => math.sin(rad(d));
  final lam = 218.32 + 481267.881 * t + 6.29 * s(135.0 + 477198.87 * t) - 1.27 * s(259.3 - 413335.36 * t) +
      0.66 * s(235.7 + 890534.22 * t) + 0.21 * s(269.9 + 954397.74 * t) - 0.19 * s(357.5 + 35999.05 * t) -
      0.11 * s(186.5 + 966404.03 * t);
  final beta = 5.13 * s(93.3 + 483202.02 * t) + 0.28 * s(228.2 + 960400.89 * t) - 0.28 * s(318.3 + 6003.15 * t) -
      0.17 * s(217.6 - 407332.21 * t);
  final e = rad(23.439 - 0.0000004 * (jd - 2451545.0));
  final l = rad(lam), b = rad(beta);
  final ra = math.atan2(math.sin(l) * math.cos(e) - math.tan(b) * math.sin(e), math.cos(l));
  final dec = math.asin(math.sin(b) * math.cos(e) + math.cos(b) * math.sin(e) * math.sin(l));
  final gmst = (280.46061837 + 360.98564736629 * (jd - 2451545.0)) % 360;
  final ha = rad(gmst + lon) - ra;
  final latR = rad(lat);
  final alt = deg(math.asin((math.sin(latR) * math.sin(dec) + math.cos(latR) * math.cos(dec) * math.cos(ha)).clamp(-1.0, 1.0)));
  final az = (deg(math.atan2(math.sin(ha), math.cos(ha) * math.sin(latR) - math.tan(dec) * math.cos(latR))) + 180) % 360;
  return Sun(alt, az, (lam % 360 + 360) % 360);
}

/// First crossing of [thr] in [from, to], rising or falling, to ~1 s.
DateTime? crossing(DateTime from, DateTime to, double thr, bool rising, double Function(DateTime) alt) {
  var a = from;
  var fa = alt(a) - thr;
  while (a.isBefore(to)) {
    var b = a.add(const Duration(minutes: 5));
    if (b.isAfter(to)) b = to;
    final fb = alt(b) - thr;
    if (rising ? (fa < 0 && fb >= 0) : (fa >= 0 && fb < 0)) {
      var lo = a, hi = b;
      for (var i = 0; i < 20; i++) {
        final mid = lo.add(Duration(milliseconds: hi.difference(lo).inMilliseconds ~/ 2));
        final fm = alt(mid) - thr;
        if (rising ? fm < 0 : fm >= 0) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      return lo;
    }
    if (b == to) break;
    a = b;
    fa = fb;
  }
  return null;
}

class RefDay {
  RefDay(this.date, this.lat, this.lon, {required this.forceDevice}) {
    // The display clock the store copy promises: the device zone, or for
    // spots far away a zone estimated from longitude (no DST).
    final device = date.timeZoneOffset;
    final solar = Duration(minutes: (lon / 15 * 60).round());
    estimated = !forceDevice && (device - solar).abs() > const Duration(minutes: 150);
    zone = estimated ? Duration(hours: (lon / 15).round()) : device;
    final noon = DateTime.utc(date.year, date.month, date.day, 12).subtract(Duration(minutes: (lon / 15 * 60).round()));
    start = noon.subtract(const Duration(hours: 12));
    end = noon.add(const Duration(hours: 12));
    double alt(DateTime x) => noaaSun(x, lat, lon).alt;
    var best = start;
    var bestAlt = -999.0;
    minAlt = 999;
    for (var m = 0; m <= 1440; m++) {
      final x = start.add(Duration(minutes: m));
      final a = alt(x);
      if (a > bestAlt) {
        bestAlt = a;
        best = x;
      }
      if (a < minAlt) minAlt = a;
    }
    noonAt = best;
    noonAlt = bestAlt;
    DateTime? r(double th) => crossing(start, best, th, true, alt);
    DateTime? f(double th) => crossing(best, end, th, false, alt);
    dawn6 = r(-6);
    am4 = r(-4);
    rise = r(-0.833);
    am6 = r(6);
    pm6 = f(6);
    set = f(-0.833);
    pm4 = f(-4);
    dusk6 = f(-6);
    // Golden windows as the store copy promises them (-4°…+6°). When the
    // sun peaks inside that band (high-latitude winter) the day is one
    // window split at noon; when it never sinks below it (high-latitude
    // summer) the windows run to the solar midnights.
    gAmStart = am4;
    gAmEnd = am6;
    gPmStart = pm6;
    gPmEnd = pm4;
    if (gAmEnd == null && gPmStart == null && noonAlt >= -4 && noonAlt < 6) {
      gAmEnd = noonAt;
      gPmStart = noonAt;
    }
    if (gAmStart == null && gPmEnd == null && minAlt >= -4 && minAlt < 6) {
      if (gAmEnd != null) gAmStart = start;
      if (gPmStart != null) gPmEnd = end;
    }
  }

  DateTime? gAmStart, gAmEnd, gPmStart, gPmEnd;

  final DateTime date;
  final double lat, lon;
  final bool forceDevice;
  late final bool estimated;
  late final Duration zone;
  late final DateTime start, end, noonAt;
  late final double noonAlt;
  late double minAlt;
  late final DateTime? dawn6, am4, rise, am6, pm6, set, pm4, dusk6;

  bool get polarDay => minAlt > -0.833;
  bool get polarNight => noonAlt < -0.833;

  /// Wall clock of an instant in the display zone, as a UTC-fielded value.
  DateTime wall(DateTime utc) {
    if (estimated) return utc.toUtc().add(zone);
    final l = utc.toLocal();
    return DateTime.utc(l.year, l.month, l.day, l.hour, l.minute, l.second);
  }

  String zoneText() {
    final z = zone;
    final sign = z.isNegative ? '−' : '+';
    return 'UTC$sign${two(z.inHours.abs())}:${two(z.inMinutes.abs() % 60)}';
  }
}

/// "06:12", "00:03 +1" → wall clocks on [date].
List<DateTime> parseClocks(String v, DateTime date) => [
      for (final m in RegExp(r'(\d\d):(\d\d)(?: ([+−])(\d))?').allMatches(v))
        DateTime.utc(date.year, date.month,
            date.day + (m.group(3) == null ? 0 : (m.group(3) == '+' ? 1 : -1) * int.parse(m.group(4)!)),
            int.parse(m.group(1)!), int.parse(m.group(2)!)),
    ];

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

  testWidgets('GoldenScout features end to end', timeout: const Timeout(Duration(minutes: 40)), (t) async {
    // Compass events arrive through the plugin's own channel (synthetic, see
    // the header).
    MockStreamHandlerEventSink? compassSink;
    var compassListens = 0;
    binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('hemanthraj/flutter_compass'),
      MockStreamHandler.inline(
        onListen: (args, sink) {
          compassSink = sink;
          compassListens++;
        },
        onCancel: (args) => compassSink = null,
      ),
    );

    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final LocationStore store = app.tool.store;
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
    Future<void> backToRoot() async {
      for (var i = 0; i < 6 && navNow().canPop(); i++) {
        navNow().pop();
        await settle(t, 600);
      }
    }

    /// Scrolls the visible list to the top, then down until [f] is built.
    Future<void> scrollTo(Finder f) async {
      final list = find.byType(Scrollable).first;
      await t.drag(list, const Offset(0, 4000));
      await settle(t, 500);
      if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 150, scrollable: list);
      await t.ensureVisible(f.first);
      await settle(t, 300);
    }

    Future<void> tapText(String s, {bool last = false}) async {
      if (find.text(s).evaluate().isEmpty) await scrollTo(find.text(s));
      final f = last ? find.text(s).last : find.text(s).first;
      await t.ensureVisible(f);
      await settle(t, 300);
      await t.tap(f);
      await settle(t, 1200);
    }

    Future<void> tab(String en, String zhText) async {
      await t.tap(find.text(tx(en, zhText)).last);
      await settle(t, 1200);
    }

    bool paywallShown() => find.text('GoldenScout Pro').evaluate().isNotEmpty && find.text(tx('Unlock Pro', '解锁 Pro')).evaluate().isNotEmpty;
    Future<void> closePaywall() async {
      await t.tap(find.byIcon(Icons.close).last);
      await settle(t, 1200);
    }

    Future<void> purchaseLands() async {
      store.unlockPro();
      PurchaseService.instance.unlocked.value++;
      await settle(t, 1800);
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    debugPrint('INFO device UTC offset ${now.timeZoneOffset.inMinutes} min, today $today');

    Future<void> typeSpot(String name, String lat, String lon) async {
      // The add form sits below the saved spots; bring it into the tree.
      await scrollTo(find.textContaining(tx('Enter coordinates or use', '输入坐标，或用')));
      // One field at a time, keyboard away in between: the number pad
      // shrinks the list and the fields below the focused one unbuild.
      final values = [name, lat, lon];
      for (var i = 0; i < 3; i++) {
        FocusManager.instance.primaryFocus?.unfocus();
        await settle(t, 500);
        if (find.byType(TextField).evaluate().length < 3) {
          await scrollTo(find.textContaining(tx('Enter coordinates or use', '输入坐标，或用')));
        }
        await t.enterText(find.byType(TextField).at(i), values[i]);
        await settle(t, 200);
      }
      // Put the number pad away (it hides the button), as a user drags it off.
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 800);
      final save = find.text(store.atSavedLimit ? tx('Save spot with Pro', '用 Pro 保存机位') : tx('Save spot', '保存机位'));
      if (save.evaluate().isEmpty) await t.scrollUntilVisible(save, 150, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(save.last);
      await settle(t, 300);
      await t.tap(save.last);
      await settle(t, 1500);
    }

    /// Reads Today and checks every row against the NOAA reference.
    Future<void> verifyToday(String name, double lat, double lon, {bool here = false, String? shotName}) async {
      final ref = RefDay(today, lat, lon, forceDevice: here);
      final shownName = here ? tx('Current location', '当前位置') : name;
      check(find.text(shownName).evaluate().isNotEmpty, '[$name] Today shows the place name');
      final zoneLine = find.textContaining(ref.zoneText());
      check(zoneLine.evaluate().isNotEmpty, '[$name] zone shown as ${ref.zoneText()}');
      final estLabel = find.textContaining(tx('estimated, no DST', '按经度估算'));
      check(estLabel.evaluate().isNotEmpty == ref.estimated,
          '[$name] "${ref.estimated ? 'estimated, no DST' : 'device zone'}" label ${ref.estimated ? 'shown' : 'absent'}');
      final rows = t.widgetList<ScheduleRow>(find.byType(ScheduleRow)).toList();
      check(rows.length == 7, '[$name] seven schedule rows (${rows.length})');
      if (rows.length != 7) return;
      void cmp(int i, String what, List<DateTime?> expected) {
        final got = parseClocks(rows[i].value, today);
        if (expected.any((e) => e == null)) {
          check(rows[i].value == '—', '[$name] $what: no such event → "—" (got "${rows[i].value}")');
          return;
        }
        final exp = expected.map((e) => ref.wall(e!)).toList();
        var ok = got.length == exp.length;
        final diffs = <String>[];
        for (var k = 0; ok && k < exp.length; k++) {
          final d = got[k].difference(exp[k]).inSeconds / 60.0;
          diffs.add(d.toStringAsFixed(1));
          // The app truncates to the minute: allow −2.5 … +1.5 min.
          if (d < -2.5 || d > 1.5) ok = false;
        }
        final expS = exp.map((e) => '${two(e.hour)}:${two(e.minute)}').join('–');
        check(ok, '[$name] $what "${rows[i].value}" vs NOAA $expS (Δmin ${diffs.join(',')})');
      }

      cmp(0, 'blue hour AM', [ref.dawn6, ref.am4]);
      cmp(1, 'sunrise', [ref.rise]);
      cmp(2, 'golden hour AM', [ref.gAmStart, ref.gAmEnd]);
      cmp(4, 'golden hour PM', [ref.gPmStart, ref.gPmEnd]);
      cmp(5, 'sunset', [ref.set]);
      cmp(6, 'blue hour PM', [ref.pm4, ref.dusk6]);
      // Bearings at sunrise / sunset.
      for (final (i, at, what) in [(1, ref.rise, 'sunrise'), (5, ref.set, 'sunset')]) {
        if (at == null) continue;
        final m = RegExp(r'(\d+)°').firstMatch(rows[i].label);
        final exp = noaaSun(at, lat, lon).az;
        check(m != null && (int.parse(m.group(1)!) - exp).abs() <= 1.5,
            '[$name] $what bearing "${rows[i].label}" vs NOAA ${exp.toStringAsFixed(1)}°');
      }
      // Solar noon and peak altitude.
      final noon = parseClocks(rows[3].value, today);
      final peak = RegExp(r'(-?\d+[.,]\d)°').firstMatch(rows[3].label);
      final dn = noon.isEmpty ? 99.0 : noon.first.difference(ref.wall(ref.noonAt)).inSeconds / 60.0;
      check(dn >= -2.5 && dn <= 1.5, '[$name] solar noon "${rows[3].value}" vs NOAA (Δ ${dn.toStringAsFixed(1)} min)');
      check(peak != null && (num1(peak.group(1)!) - ref.noonAlt).abs() <= 0.15,
          '[$name] peak altitude "${rows[3].label}" vs NOAA ${ref.noonAlt.toStringAsFixed(2)}°');
      // Polar explanations.
      final nightNote = find.textContaining(tx('Polar night', '极夜'));
      final dayNote = find.textContaining(tx('Midnight sun', '极昼'));
      check(nightNote.evaluate().isNotEmpty == ref.polarNight, '[$name] polar-night note ${ref.polarNight ? 'shown' : 'absent'}');
      check(dayNote.evaluate().isNotEmpty == ref.polarDay, '[$name] midnight-sun note ${ref.polarDay ? 'shown' : 'absent'}');
      // The hero repeats the next golden window's own clock.
      {
        final nowUtc = DateTime.now().toUtc();
        final amOk = ref.gAmStart != null && ref.gAmEnd != null;
        final pmOk = ref.gPmStart != null && ref.gPmEnd != null;
        int? row;
        if (amOk && ref.gAmEnd!.isAfter(nowUtc)) {
          row = 2;
        } else if (pmOk && ref.gPmEnd!.isAfter(nowUtc)) {
          row = 4;
        }
        if (row != null) {
          final parts = rows[row].value.split('–');
          final heroHas = find.textContaining('· ${parts.first}').evaluate().isNotEmpty ||
              find.textContaining('· ${parts.last}').evaluate().isNotEmpty;
          check(heroHas, '[$name] hero points at the next golden window (${rows[row].value})');
        } else if ((amOk || pmOk) && (ref.polarNight || ref.polarDay)) {
          check(find.textContaining(tx(ref.polarNight ? 'Polar night' : 'Midnight sun', ref.polarNight ? '极夜' : '极昼')).evaluate().length >= 2,
              '[$name] after today\'s golden light the hero explains the polar day/night');
        } else if (amOk || pmOk) {
          check(find.textContaining(tx('golden hours have passed', '黄金时段已经过去')).evaluate().isNotEmpty,
              '[$name] hero says today\'s golden hours have passed');
        } else {
          check(find.textContaining(tx('Check other days in Plan', '去「规划」看看其他日子')).evaluate().isNotEmpty,
              '[$name] no golden window today → hero points to Plan');
        }
      }
      if (shotName != null) {
        await t.drag(find.byType(ListView).first, const Offset(0, -300));
        await settle(t, 600);
        await shot(shotName);
        await t.drag(find.byType(ListView).first, const Offset(0, 600));
        await settle(t, 400);
      }
    }

    // --------------------------------------------------------- empty state
    await section('G1 first launch', () async {
      check(!store.hasActive, 'G1 fresh install has no place yet');
      check(find.text(tx('Pick a place first', '先选一个地方')).evaluate().isNotEmpty, 'G1 empty Today explains what to do');
      await shot('e2e-01-first-launch');
      await tapText(tx('Choose a place', '选择地点'));
      check(find.text(tx('Shooting spots', '拍摄机位')).evaluate().isNotEmpty, 'G1 "Choose a place" opens Spots');
    });

    // ---------------------------------------------------- spot validation
    await section('G5 add-spot validation', () async {
      await typeSpot('', '95', '200');
      check(find.textContaining(tx('Add a name', '给机位起个名字')).evaluate().isNotEmpty, 'G5 empty name is refused with a hint');
      check(find.textContaining(tx('Latitude must be between', '纬度要在')).evaluate().isNotEmpty, 'G5 latitude 95 refused');
      check(find.textContaining(tx('Longitude must be between', '经度要在')).evaluate().isNotEmpty, 'G5 longitude 200 refused');
      await typeSpot('Bad', 'NaN', 'Infinity');
      check(find.textContaining(tx('Latitude must be between', '纬度要在')).evaluate().isNotEmpty &&
              find.textContaining(tx('Longitude must be between', '经度要在')).evaluate().isNotEmpty,
          'G5 "NaN" / "Infinity" are not accepted as coordinates');
      check(store.saved.isEmpty, 'G5 nothing saved from invalid input');
      await shot('e2e-02-spot-validation');
    });

    // ------------------------------------------------- first spot (free)
    await section('G5/G2 Lisbon (free spot, decimal comma)', () async {
      await typeSpot('Lisbon · Miradouro', '38,7116', '-9,1300');
      check(store.saved.length == 1 && (store.saved.first.lat - 38.7116).abs() < 1e-9 && (store.saved.first.lon + 9.13).abs() < 1e-9,
          'G5 decimal comma accepted (38,7116 → 38.7116)');
      check(find.text(tx('Shooting spots', '拍摄机位')).evaluate().isEmpty, 'G5 saving a spot returns to Today');
      await verifyToday('Lisbon · Miradouro', 38.7116, -9.13, shotName: 'e2e-03-today-lisbon');
    });

    // ------------------------------------------------------- free gates
    await section('G10 free gates', () async {
      await tab('Spots', '机位');
      check(find.text(tx('Save spot with Pro', '用 Pro 保存机位')).evaluate().isNotEmpty, 'G5 free plan: second spot is marked Pro');
      await tab('Plan', '规划');
      check(find.textContaining(tx('The other six days come with Pro', '其余六天随 Pro 解锁')).evaluate().isNotEmpty, 'G6 free Plan shows the lock');
      await shot('e2e-04-plan-free');
      final tomorrow = today.add(const Duration(days: 1));
      await t.tap(find.text('${tomorrow.day}').first);
      await settle(t, 1500);
      check(paywallShown(), 'G10 another date on the free plan opens the paywall');
      check(find.textContaining(tx('Planning dates other than today is part of Pro', '规划今天以外的日期是 Pro 功能')).evaluate().isNotEmpty,
          'G10 paywall says why (dates)');
      check(find.textContaining(RegExp(r'[\$€£¥]\s?\d')).evaluate().isNotEmpty, 'G10 paywall shows a price');
      check(find.text(tx('Restore purchases', '恢复购买')).evaluate().isNotEmpty, 'G10 paywall has Restore purchases');
      await shot('e2e-05-paywall-date');
      await closePaywall();
      check(find.text(monthYear(today)).evaluate().isNotEmpty, 'G6 refused gate keeps today selected');
      await tab('Today', '今日');
      await tapText(tx('Moon details', '月亮详情'));
      check(paywallShown() && find.textContaining(tx('Moonrise, moonset', '月升、月落')).evaluate().isNotEmpty, 'G10 Moon details on the free plan opens the paywall');
      await closePaywall();
    });

    // --------------------------------- second spot: gate → purchase lands
    await section('G5/G10 second spot: paywall, purchase, save continues', () async {
      await tab('Spots', '机位');
      await typeSpot('New York · Brooklyn Bridge', '40.7061', '-73.9969');
      check(paywallShown(), 'G10 second saved spot on the free plan opens the paywall');
      await purchaseLands();
      check(!paywallShown(), 'G10 paywall closes itself when Pro lands');
      check(store.pro && store.saved.length == 2, 'G5 the typed spot is saved once Pro lands (no retyping)');
      await verifyToday('New York · Brooklyn Bridge', 40.7061, -73.9969, shotName: 'e2e-06-today-new-york');
    });

    // ----------------------------------------------------- more places
    final places = <(String, double, double, String)>[
      ('Sydney Opera House', -33.8568, 151.2153, '-33.8568'),
      ('Beijing · Jingshan', 39.9250, 116.3961, '39.9250'),
      ('Reykjavík · Hallgrímskirkja', 64.1417, -21.9266, '64.1417'),
      ('Quito', -0.1807, -78.4678, '-0.1807'),
      ('Tromsø', 69.6492, 18.9553, '69.6492'),
      ('Longyearbyen', 78.2232, 15.6267, '78.2232'),
      ('McMurdo Station', -77.8463, 166.6683, '-77.8463'),
      ('Palmer Station', -64.7742, -64.0527, '-64.7742'),
      ('South Pole', -90, 0, '-90'),
      ('North Pole', 90, 0, '90'),
      ('Date line east', 10, 180, '10'),
      ('Date line west', 10, -180, '10'),
    ];
    for (final (name, lat, lon, latS) in places) {
      await section('G2/G3/G4 $name', () async {
        await tab('Spots', '机位');
        await typeSpot(name, latS, '$lon');
        final polar = name.contains('Pole') || name.contains('Station') || name == 'Longyearbyen' || name == 'Tromsø';
        final shotName = switch (name) {
          'Sydney Opera House' => 'e2e-07-today-sydney-estimated-zone',
          'Tromsø' => 'e2e-08-today-tromso-polar-night',
          'Reykjavík · Hallgrímskirkja' => 'e2e-08b-today-reykjavik-short-day',
          'Palmer Station' => 'e2e-09b-today-palmer-night-long-golden',
          'McMurdo Station' => 'e2e-09-today-mcmurdo-midnight-sun',
          'South Pole' => 'e2e-10-today-south-pole',
          _ => null,
        };
        await verifyToday(name, lat, lon, shotName: shotName);
        if (polar) debugPrint('INFO $name is a polar case');
      });
    }

    // ------------------------------------------------------ long name
    const longName = 'Pfeiffer Beach keyhole arch, Big Sur coast, the south parking pull-out past the second gate';
    await section('G5 long spot name', () async {
      await tab('Spots', '机位');
      await typeSpot(longName, '36.2381', '-121.8163');
      check(find.text(longName).evaluate().isNotEmpty, 'G5 long spot name shown (ellipsised in the header)');
      await shot('e2e-11-long-name');
    });

    // -------------------------------------------------- current location
    await section('G5 current location', () async {
      await tab('Spots', '机位');
      await tapText(tx('Use current location', '使用当前位置'));
      await settle(t, 1500);
      final locating = find.text(tx('Locating…', '定位中…')).evaluate().isNotEmpty;
      final answered = find.byType(SnackBar).evaluate().isNotEmpty;
      check(locating || answered, 'G5 "Use current location" asks for a fix (shows Locating… or a reason)');
      debugPrint('INFO current-location answer: ${locating ? 'waiting on the permission prompt' : 'snackbar'}');
      await shot('e2e-12-use-current-location');
      // The fix the button would deliver (synthetic, see header).
      store.useCurrentLocation(37.7456, -119.5936);
      await tab('Today', '今日');
      await verifyToday('Yosemite (current location)', 37.7456, -119.5936, here: true, shotName: 'e2e-13-today-current-location');
    });

    // ------------------------------------------------------------- Plan
    await section('G6 Plan with Pro', () async {
      final lisbon = store.saved.firstWhere((s) => s.name.startsWith('Lisbon'));
      store.selectSaved(lisbon);
      await settle(t, 800);
      await tab('Plan', '规划');
      final pick = today.add(const Duration(days: 3));
      final plan = find.byType(PlanScreen);
      final dayLabel = find.descendant(of: plan, matching: find.text('${pick.day}'));
      final dayChip = find.ancestor(
        of: dayLabel.hitTestable(),
        matching: find.byWidgetPredicate((widget) =>
          widget is Semantics && widget.properties.label == weekdayDay(pick)),
      );
      check(dayChip.evaluate().length == 1, 'G6 chosen date is visible on the week strip');
      await t.tap(dayChip);
      await settle(t, 1500);
      check(!paywallShown(), 'G6 Pro: any date without a paywall');
      check(find.textContaining(tx('The other six days', '其余六天')).evaluate().isEmpty, 'G6 Pro: all seven days listed');
      final planScroll = find.descendant(of: plan, matching: find.byType(Scrollable));
      final weekHeader = find.descendant(of: plan, matching: find.text(tx('Next seven days', '接下来七天')));
      await t.scrollUntilVisible(weekHeader, 140, scrollable: planScroll);
      Finder weekRow(DateTime date) => find.descendant(
        of: plan,
        matching: find.byWidgetPredicate((widget) {
          if (widget is! Row || widget.children.length != 3) return false;
          final dateCell = widget.children.first;
          return dateCell is Expanded &&
              dateCell.child is Text &&
              (dateCell.child as Text).data == shortDay(date);
        }),
      );
      for (var i = 0; i < 7; i++) {
        final d = pick.add(Duration(days: i));
        final ref = RefDay(d, lisbon.lat, lisbon.lon, forceDevice: false);
        final row = weekRow(d);
        if (row.hitTestable().evaluate().isEmpty) {
          await t.scrollUntilVisible(row, 120, scrollable: planScroll);
        }
        if (row.evaluate().length != 1) {
          check(false, 'G6 exactly one week row for ${shortDay(d)}');
          continue;
        }
        final texts = t.widgetList<Text>(find.descendant(of: row, matching: find.byType(Text))).map((x) => x.data ?? '').toList();
        final golden = parseClocks(texts[1], d), sunset = parseClocks(texts[2], d);
        final exp = [ref.gPmStart, ref.gPmEnd, ref.set].map((e) => e == null ? null : ref.wall(e)).toList();
        var ok = golden.length == 2 && sunset.length == 1 && exp.every((e) => e != null);
        if (ok) {
          final ds = [golden[0].difference(exp[0]!), golden[1].difference(exp[1]!), sunset[0].difference(exp[2]!)]
              .map((x) => x.inSeconds / 60.0);
          ok = ds.every((x) => x >= -2.5 && x <= 1.5);
        }
        check(ok, 'G6 ${shortDay(d)}: golden PM ${texts[1]}, sunset ${texts[2]} match NOAA');
      }
      await shot('e2e-14-plan-pro');
      // Calendar: the 28th of the shown month.
      await t.scrollUntilVisible(find.text(tx('Calendar', '日历')), -160, scrollable: planScroll);
      await tapText(tx('Calendar', '日历'));
      await t.tap(find.text('28').last);
      await settle(t, 500);
      final ok = MaterialLocalizations.of(t.element(find.byType(Dialog).first)).okButtonLabel;
      await tapText(ok, last: true);
      final d28 = DateTime(pick.year, pick.month, 28);
      final calendarRow = weekRow(d28);
      await t.scrollUntilVisible(calendarRow, 160, scrollable: planScroll);
      check(calendarRow.evaluate().length == 1, 'G6 calendar picks ${shortDay(d28)}; the table starts there');
      await shot('e2e-15-plan-calendar');
      // A polar place in Plan.
      store.selectSaved(store.saved.firstWhere((s) => s.name == 'Longyearbyen'));
      await settle(t, 1000);
      check(find.text(tx('No sunset', '无日落')).evaluate().length >= 7, 'G3 Plan for Longyearbyen lists "No sunset" for each day');
      await shot('e2e-16-plan-polar');
      store.selectSaved(lisbon);
      await settle(t, 800);
      await tab('Today', '今日');
    });

    // ---------------------------------------------------------- Moon
    await section('G8 moon details', () async {
      await tab('Today', '今日');
      await tapText(tx('Moon details', '月亮详情'));
      check(!paywallShown(), 'G8 Pro: moon details open without the paywall');
      final rows = {for (final r in t.widgetList<ScheduleRow>(find.byType(ScheduleRow))) r.label: r.value};
      final lisbon = store.saved.firstWhere((s) => s.name.startsWith('Lisbon'));
      final nowI = DateTime.now();
      final moon = lowPrecisionMoon(nowI, lisbon.lat, lisbon.lon);
      final sun = noaaSun(nowI, lisbon.lat, lisbon.lon);
      final elong = ((moon.lambda - sun.lambda) % 360 + 360) % 360;
      final illum = (1 - math.cos(rad(elong))) / 2 * 100;
      final phase = rows[tx('Phase', '月相')] ?? '';
      final pct = RegExp(r'(\d+)%').firstMatch(phase);
      final lit = phase.contains('<1%') ? 0 : (pct == null ? -100 : int.parse(pct.group(1)!));
      check((lit - illum).abs() <= 2, 'G8 "$phase" vs reference ${illum.toStringAsFixed(1)}% lit');
      const names = ['New Moon', 'Waxing Crescent', 'First Quarter', 'Waxing Gibbous', 'Full Moon', 'Waning Gibbous', 'Last Quarter', 'Waning Crescent'];
      const phaseBoundaries = [11.25, 78.75, 101.25, 168.75, 191.25, 258.75, 281.25, 348.75];
      final phaseIndex = phaseBoundaries.indexWhere((boundary) => elong < boundary);
      final nearBoundary = phaseBoundaries.any((boundary) => (elong - boundary).abs() < 2);
      final expName = phaseLabel(names[phaseIndex < 0 ? 0 : phaseIndex]);
      check(nearBoundary || phase.startsWith(expName), 'G8 phase name "$phase" (elongation ${elong.toStringAsFixed(1)}°, expected $expName)');
      final dir = rows[tx('Direction now', '现在的方向')] ?? '';
      final m = RegExp(r'(\d+)° · (-?\d+[.,]\d)°').firstMatch(dir);
      final daz = m == null ? 999.0 : ((int.parse(m.group(1)!) - moon.az + 540) % 360 - 180).abs();
      check(m != null && daz <= 2 && (num1(m.group(2)!) - moon.alt).abs() <= 1.0,
          'G8 moon direction "$dir" vs reference ${moon.az.toStringAsFixed(1)}° · ${moon.alt.toStringAsFixed(1)}°');
      final ref = RefDay(today, lisbon.lat, lisbon.lon, forceDevice: false);
      double mAlt(DateTime x) => lowPrecisionMoon(x, lisbon.lat, lisbon.lon).alt;
      final rise = crossing(ref.start, ref.end, 0.125, true, mAlt);
      final set = crossing(ref.start, ref.end, 0.125, false, mAlt);
      for (final (label, exp) in [(tx('Moonrise', '月升'), rise), (tx('Moonset', '月落'), set)]) {
        final v = rows[label] ?? '?';
        if (exp == null) {
          check(v == '—', 'G8 $label: none in the window → "—" (got $v)');
          continue;
        }
        final got = parseClocks(v, today);
        final dmin = got.isEmpty ? 999.0 : got.first.difference(ref.wall(exp)).inSeconds / 60.0;
        check(dmin.abs() <= 10, 'G8 $label "$v" vs reference ${two(ref.wall(exp).hour)}:${two(ref.wall(exp).minute)} (Δ ${dmin.toStringAsFixed(1)} min)');
      }
      await shot('e2e-17-moon-details');
      navNow().pop();
      await settle(t, 800);
    });

    // -------------------------------------------------------- Compass
    await section('G7 compass', () async {
      await tab('Today', '今日');
      await t.tap(find.byType(LightDial).first);
      await settle(t, 2000);
      check(find.text(tx('Sun & moon direction', '太阳和月亮的方向')).evaluate().isNotEmpty, 'G7 tapping the dial opens the compass');
      check(compassListens >= 1, 'G7 compass stream started by the page');
      check(find.textContaining(tx('No compass reading yet', '暂无指南针读数')).evaluate().isNotEmpty, 'G7 without a heading the page says so');
      await shot('e2e-18-compass-no-heading');
      final lisbon = store.saved.firstWhere((s) => s.name.startsWith('Lisbon'));
      List<String> rowTexts(String title) {
        final f = find.text(title);
        if (f.evaluate().isEmpty) return const [];
        final row = find.ancestor(of: f.first, matching: find.byType(Row)).first;
        return t.widgetList<Text>(find.descendant(of: row, matching: find.byType(Text))).map((x) => x.data ?? '').toList();
      }

      final sunRow = rowTexts(tx('Sun now', '太阳现在'));
      final ref = noaaSun(DateTime.now(), lisbon.lat, lisbon.lon);
      final az = sunRow.length == 3 ? int.tryParse(sunRow[2].replaceAll('°', '')) : null;
      final altM = sunRow.length == 3 ? RegExp(r'(-?\d+[.,]\d)°').firstMatch(sunRow[1]) : null;
      check(az != null && ((az - ref.az + 540) % 360 - 180).abs() <= 1.5, 'G7 sun azimuth now ${sunRow.join(' | ')} vs NOAA ${ref.az.toStringAsFixed(1)}°');
      check(altM != null && (num1(altM.group(1)!) - ref.alt).abs() <= 0.5, 'G7 sun altitude now vs NOAA ${ref.alt.toStringAsFixed(2)}°');
      final moonRow = rowTexts(tx('Moon now', '月亮现在'));
      final mref = lowPrecisionMoon(DateTime.now(), lisbon.lat, lisbon.lon);
      final maz = moonRow.length == 3 ? int.tryParse(moonRow[2].replaceAll('°', '')) : null;
      check(maz != null && ((maz - mref.az + 540) % 360 - 180).abs() <= 2, 'G7 moon azimuth now ${moonRow.join(' | ')} vs reference ${mref.az.toStringAsFixed(1)}°');
      check((moonRow.length == 3 && moonRow[1].contains(tx('below horizon', '在地平线下'))) == (mref.alt < 0) || mref.alt.abs() < 0.5,
          'G7 moon "below horizon" note matches the reference altitude ${mref.alt.toStringAsFixed(1)}°');
      final setRow = rowTexts(tx('Sun at sunset', '日落时的太阳'));
      final day = RefDay(today, lisbon.lat, lisbon.lon, forceDevice: false);
      final setAz = day.set == null ? null : noaaSun(day.set!, lisbon.lat, lisbon.lon).az;
      final sAz = setRow.length == 3 ? int.tryParse(setRow[2].replaceAll('°', '')) : null;
      check(setAz != null && sAz != null && (sAz - setAz).abs() <= 1.5, 'G7 sunset bearing ${setRow.join(' | ')} vs NOAA ${setAz?.toStringAsFixed(1)}°');

      // Phone heading 40° left of the sun → "Turn 40° right".
      final heading = (ref.az.round() - 40 + 360) % 360;
      compassSink?.success(<double>[heading.toDouble(), heading.toDouble(), 5.0]);
      await settle(t, 1200);
      final sunAzNow = noaaSun(DateTime.now(), lisbon.lat, lisbon.lon).az;
      final expDiff = ((sunAzNow - heading + 540) % 360) - 180;
      // The app rounds its own sun azimuth; allow one degree either way.
      final n0 = expDiff.abs().round();
      final shown = [for (final n in [n0 - 1, n0, n0 + 1]) turnLabel(n, expDiff > 0)]
          .where((x) => find.text(x).evaluate().isNotEmpty)
          .toList();
      check(shown.isNotEmpty, 'G7 heading $heading° → "${shown.firstOrNull ?? '?'}" (NOAA says ${expDiff.toStringAsFixed(1)}°, expected ${turnLabel(n0, expDiff > 0)})');
      check(find.textContaining(phoneBearing(heading)).evaluate().isNotEmpty, 'G7 the phone bearing is shown');
      await shot('e2e-19-compass-turn');
      // Facing the sun.
      final facing = sunAzNow.round() % 360;
      compassSink?.success(<double>[facing.toDouble(), facing.toDouble(), 5.0]);
      await settle(t, 600);
      compassSink?.success(<double>[facing.toDouble(), facing.toDouble(), 5.0]);
      for (var i = 0; i < 10; i++) {
        compassSink?.success(<double>[facing.toDouble(), facing.toDouble(), 5.0]);
        await settle(t, 200);
      }
      check(find.text(tx('Facing the sun', '正对太阳')).evaluate().isNotEmpty, 'G7 pointing at the sun says "Facing the sun"');
      // An unusable reading (iOS −1) clears the bearing instead of showing 359°.
      compassSink?.success(<double>[-1.0, -1.0, -1.0]);
      await settle(t, 800);
      check(find.textContaining(tx('No compass reading yet', '暂无指南针读数')).evaluate().isNotEmpty, 'G7 heading −1 is treated as "no reading"');
      // Background: the compass stops, and comes back on return.
      final before = compassListens;
      // No pumping while paused: the engine schedules no frames then.
      for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        binding.handleAppLifecycleStateChanged(st);
      }
      final stopped = !app.tool.sensors.running && app.tool.sensors.heading == null;
      for (final st in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        binding.handleAppLifecycleStateChanged(st);
      }
      check(stopped, 'G11 compass stream stops in the background (no stale bearing)');
      await settle(t, 1500);
      check(app.tool.sensors.running && compassListens == before + 1, 'G11 compass stream restarts on return');
      navNow().pop();
      await settle(t, 800);
      check(!app.tool.sensors.running, 'G7 leaving the compass page stops the magnetometer');
    });

    // ----------------------------------------------- Spots: rename, delete
    await section('G5 rename, delete + undo, select', () async {
      await tab('Spots', '机位');
      final target = store.saved.firstWhere((s) => s.name == 'Quito');
      final idx = store.saved.indexOf(target);
      await scrollTo(find.text('Quito'));
      // The spot's outer column (name block, then Rename / Delete).
      final row = find.ancestor(of: find.text('Quito'), matching: find.byType(Column)).at(1);
      await t.tap(find.descendant(of: row, matching: find.text(tx('Rename', '重命名'))));
      await settle(t, 1000);
      await t.enterText(find.byType(TextField).last, 'Quito · Panecillo');
      await tapText(tx('Save', '保存'), last: true);
      check(store.saved[idx].name == 'Quito · Panecillo', 'G5 rename a spot');
      await scrollTo(find.text('Quito · Panecillo'));
      final row2 = find.ancestor(of: find.text('Quito · Panecillo'), matching: find.byType(Column)).at(1);
      await t.tap(find.descendant(of: row2, matching: find.text(tx('Delete', '删除'))));
      await settle(t, 1000);
      await tapText(tx('Delete', '删除'), last: true);
      check(!store.saved.any((s) => s.name == 'Quito · Panecillo'), 'G5 delete a spot');
      check(find.text(tx('Undo', '撤销')).evaluate().isNotEmpty, 'G5 delete offers Undo');
      await shot('e2e-20-delete-undo');
      await t.tap(find.text(tx('Undo', '撤销')));
      await settle(t, 1000);
      check(store.saved.indexWhere((s) => s.name == 'Quito · Panecillo') == idx, 'G5 Undo puts the spot back in place');
      await scrollTo(find.text('Quito · Panecillo'));
      await t.tap(find.text('Quito · Panecillo'));
      await settle(t, 1200);
      check(store.activeName == 'Quito · Panecillo' && find.text(tx('Shooting spots', '拍摄机位')).evaluate().isEmpty, 'G5 tapping a spot selects it and returns to Today');
    });

    // --------------------------------------------------------- Settings
    await section('G10 settings', () async {
      await tab('Today', '今日');
      await t.tap(find.byIcon(Icons.settings_outlined).first);
      await settle(t);
      check(find.text(tx('Unlocked', '已解锁')).evaluate().isNotEmpty, 'G10 Pro card says Unlocked');
      for (final r in [tx('Language', '语言'), tx('Privacy policy', '隐私政策'), tx('Rate this app', '给我们评分'), tx('Restore purchases', '恢复购买'), tx('About', '关于')]) {
        check(find.text(r).evaluate().isNotEmpty, 'G10 settings has "$r"');
      }
      final proY = t.getTopLeft(find.text('GoldenScout Pro').first).dy;
      final langY = t.getTopLeft(find.text(tx('Language', '语言')).first).dy;
      final privY = t.getTopLeft(find.text(tx('Privacy policy', '隐私政策')).first).dy;
      check(proY < langY && langY < privY, 'G10 order: Pro card, Language, Privacy policy');
      await shot('e2e-21-settings');
      await tapText(tx('Privacy policy', '隐私政策'));
      check(find.textContaining(tx('location', '位置')).evaluate().isNotEmpty, 'G10 privacy policy opens');
      check(find.byIcon(Icons.open_in_new).evaluate().length == 1, 'G10 official privacy link is available');
      check(
        Branding.privacyPolicyUri.host == '256btc.com' &&
            Branding.privacyPolicyUri.path == '/privacy/goldenscout/' &&
            Branding.privacyPolicyUri.queryParameters['lang'] == (zh ? 'zh-Hans' : 'en'),
        'G10 official policy uses the current language',
      );
      navNow().pop();
      await settle(t);
      await tapText(tx('About', '关于'));
      check(find.textContaining('GoldenScout').evaluate().isNotEmpty, 'G10 About opens');
      navNow().pop();
      await settle(t);
      await tapText(tx('Language', '语言'));
      await tapText(AppLanguage.label(zh ? 'en' : 'zh'), last: true);
      await settle(t, 2000);
      check(AppLanguage.effectiveCode == (zh ? 'en' : 'zh'), 'G10 language switches in the app');
      check(find.text(zh ? 'Today' : '今日').evaluate().isNotEmpty, 'G10 the app redraws in the new language at once');
      await shot('e2e-22-language-switched');
      await t.tap(find.byIcon(Icons.settings_outlined).first);
      await settle(t);
      await tapText(zh ? 'Language' : '语言');
      await tapText(AppLanguage.label(lang), last: true);
      await settle(t, 2000);
      check(AppLanguage.effectiveCode == lang, 'G10 language back to $lang');
    });

    // ------------------------------------------------------ persistence
    await section('G11 persistence', () async {
      await settle(t, 1500);
      final again = LocationStore();
      await t.runAsync(() => again.load());
      check(again.pro, 'G11 Pro survives a restart');
      check(again.saved.map((s) => '${s.name}@${s.lat},${s.lon}').join('|') == store.saved.map((s) => '${s.name}@${s.lat},${s.lon}').join('|'),
          'G11 ${store.saved.length} saved spots survive in order');
      check(again.activeName == store.activeName && again.activeLat == store.activeLat, 'G11 the selected place survives');
    });

    // ------------------------------------------- Share (sheet stays: last)
    await section('G9 share image', () async {
      await tab('Today', '今日');
      final lisbon = store.saved.firstWhere((s) => s.name.startsWith('Lisbon'));
      store.selectSaved(lisbon);
      await settle(t, 800);
      await t.tap(find.byIcon(Icons.ios_share).first);
      await settle(t, 2000);
      check(find.text(tx('Share the light', '分享这段光线')).evaluate().isNotEmpty, 'G9 share screen opens');
      check(find.text('1080 × 1350').evaluate().isNotEmpty, 'G9 says 1080 × 1350');
      final coords = coordPair(38.7116, -9.13);
      check(find.text(coords).evaluate().isEmpty, 'G9 exact coordinates hidden by default');
      await shot('e2e-23-share-preview');
      await t.tap(find.byType(CupertinoSwitch));
      await settle(t, 800);
      check(find.text(coords).evaluate().isNotEmpty, 'G9 switch on → coordinates on the card');
      final at = DateTime.now();
      await t.tap(find.text(tx('Share image', '分享图片')).last);
      File? f;
      for (var i = 0; i < 30 && f == null; i++) {
        await settle(t, 500);
        f = await newestTemp('goldenscout-', 'png', at);
      }
      check(f != null, 'G9 PNG written for the share sheet');
      if (f != null) {
        final bytes = f.readAsBytesSync();
        final codec = await t.runAsync(() => ui.instantiateImageCodec(bytes));
        final frame = await t.runAsync(() => codec!.getNextFrame());
        final im = frame!.image;
        check(im.width == 1080 && im.height == 1350, 'G9 shared image is ${im.width} × ${im.height}');
      }
      check(find.textContaining(tx('could not be made', '没能生成')).evaluate().isEmpty, 'G9 no error while sharing');
      await shot('e2e-24-share-sheet');
      await backToRoot();
      await t.tap(find.byIcon(Icons.settings_outlined).first);
      await settle(t);
      await tapText(tx('Restore purchases', '恢复购买'));
      check(find.byType(SnackBar).evaluate().isNotEmpty, 'G10 Restore purchases answers with a visible message');
      await shot('e2e-25-restore');
    });

    FlutterError.onError = prevOnError;
    binding.defaultBinaryMessenger.setMockStreamHandler(const EventChannel('hemanthraj/flutter_compass'), null);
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
