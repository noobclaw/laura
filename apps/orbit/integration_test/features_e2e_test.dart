// Orbit — G8e feature acceptance on the iOS simulator (independent tester).
//
// Every user-facing feature (PLAN.md, store/listing.md, store-aso/spec.json
// and what the UI shows) and how it is checked here:
//
//  F1  First run: empty state that leads to the site screen.
//  F2  Observing site by GPS: denied / denied forever / services off each give
//      a reason plus the matching way out; granted fills the coordinates.
//      SYNTHETIC: the geolocator platform channel is answered by this test —
//      the simulator cannot answer its own permission alert.
//  F3  Observing site by hand: name, latitude, longitude, magnetic
//      declination; bad values get field errors and are not saved.
//  F4  Pass forecast (free: 8 featured targets, 48 h, visible passes, 10°):
//      every pass the app lists is compared with an independent pass search
//      written in this file (own GMST — IAU 2000 ERA form, own geodesy and
//      topocentric frame, own Meeus Sun, own conical Earth shadow, brute-force
//      5 s scan + bisection). The SGP4 propagator itself is shared, and is
//      first re-checked on the device against Vallado's published vectors
//      (tcppver.out, satellite 88888).
//  F5  Home hero: next pass, countdown, bearing line, magnitude estimate,
//      "Coming up" list, element age.
//  F6  Pass detail: rise / peak / set table (times, azimuth, elevation), sky
//      dome, verdict, track samples sheet.
//  F7  Pointing: preview before the pass; live guidance during a pass
//      (left/right/up/down, "Aligned"), magnetic declination applied,
//      finished pass, satellite missing from the catalogue.
//      SYNTHETIC: phone heading/tilt come from a SensorHub subclass (the
//      simulator has no magnetometer or accelerometer) and the in-progress
//      pass is a hand-made SatPass whose live position is computed by the app
//      from the real ISS elements and checked against this file's geometry.
//  F8  Share (home and pass detail): the text handed to the share sheet.
//      SYNTHETIC: the share_plus channel is answered by this test.
//  F9  Targets: 8 featured tracked free, locked rows open the paywall,
//      element age per target; Pro tracks the whole catalogue.
//  F10 Update orbital data (TLE paste): empty, garbage, deep-space only,
//      a set failing its checksum next to a good one, a new object on the
//      free tier (kept, needs Pro), Paste button, too-large text, clear.
//  F11 Paywall: localized price slot, Unlock Pro and Restore both answer
//      visibly, privacy policy and terms pages.
//  F12 Settings: language switch (immediate), privacy policy, passes you
//      can't see (Pro gate), forecast window (Pro gate; 1 day works free),
//      orbital data, rate this app (App Store id), restore, about.
//      SYNTHETIC: the in_app_review channel is answered by this test.
//  F13 Pro (unlocked through OrbitStore.unlockPro, the callback StoreKit's
//      purchase/restore fires — a real purchase cannot run here): full
//      catalogue, 10-day window, dark + 5° passes, imported object enters the
//      forecast (and predicts exactly like the ISS whose elements it copies),
//      capped-list notice.
//  F14 Engine robustness: deep-space rejected, decayed / very old elements,
//      junk text, polar site with no visible passes (quiet state).
//  F15 Persistence across a restart (a second store reading the same file),
//      and recomputing a stale forecast when the app returns to the
//      foreground.
//
// Not testable here (reported, not faked): the real StoreKit purchase, the
// real permission alerts, the real compass/accelerometer, the system share
// sheet and App Store page, and dark-mode rendering.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:orbit/core/l10n.dart';
import 'package:orbit/main.dart' as app;
import 'package:orbit/tool/catalog.dart';
import 'package:orbit/tool/models.dart';
import 'package:orbit/tool/passes.dart';
import 'package:orbit/tool/sensors.dart';
import 'package:orbit/tool/sgp4.dart';
import 'package:orbit/tool/store.dart';
import 'package:orbit/tool/ui/align_screen.dart';
import 'package:orbit/tool/ui/ds_widgets.dart';
import 'package:orbit/tool/ui/import_screen.dart';
import 'package:orbit/tool/ui/pass_screen.dart';
import 'package:orbit/tool/ui/passes_screen.dart';
import 'package:orbit/tool/ui/paywall_screen.dart';
import 'package:orbit/tool/ui/settings_screen.dart';
import 'package:orbit/tool/ui/site_screen.dart';
import 'package:orbit/tool/ui/targets_screen.dart';
import 'package:orbit/tool/ui_common.dart';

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
// Independent geometry (nothing below calls the app's astro.dart / passes.dart)
// ---------------------------------------------------------------------------

const double _d2r = math.pi / 180.0;
const double _wgsA = 6378.137;
const double _wgsF = 1.0 / 298.257223563;

double jdOf(DateTime t) => t.toUtc().millisecondsSinceEpoch / 86400000.0 + 2440587.5;
DateTime dtOf(double jd) => DateTime.fromMillisecondsSinceEpoch(((jd - 2440587.5) * 86400000.0).round(), isUtc: true);

/// GMST from the Earth rotation angle plus the IAU 2006 polynomial — a
/// different formulation from the app's IAU-82 series.
double gmstRef(double jd) {
  final du = jd - 2451545.0;
  var frac = (0.7790572732640 + 1.00273781191135448 * du) % 1.0;
  if (frac < 0) frac += 1.0;
  final t = du / 36525.0;
  final arcsec = 0.014506 + 4612.156534 * t + 1.3915817 * t * t - 0.00000044 * t * t * t;
  var g = 2 * math.pi * frac + arcsec / 3600.0 * _d2r;
  g %= 2 * math.pi;
  return g < 0 ? g + 2 * math.pi : g;
}

List<double> rotZ(List<double> v, double th) {
  final c = math.cos(th), s = math.sin(th);
  return [v[0] * c + v[1] * s, -v[0] * s + v[1] * c, v[2]];
}

class Site {
  Site(this.lat, this.lon, this.altKm) {
    final p = lat * _d2r, la = lon * _d2r;
    final e2 = _wgsF * (2 - _wgsF);
    final n = _wgsA / math.sqrt(1 - e2 * math.sin(p) * math.sin(p));
    ecef = [(n + altKm) * math.cos(p) * math.cos(la), (n + altKm) * math.cos(p) * math.sin(la), (n * (1 - e2) + altKm) * math.sin(p)];
    east = [-math.sin(la), math.cos(la), 0];
    north = [-math.sin(p) * math.cos(la), -math.sin(p) * math.sin(la), math.cos(p)];
    up = [math.cos(p) * math.cos(la), math.cos(p) * math.sin(la), math.sin(p)];
  }
  final double lat, lon, altKm;
  late final List<double> ecef, east, north, up;

  ({double az, double el, double range}) look(List<double> target) {
    final d = [target[0] - ecef[0], target[1] - ecef[1], target[2] - ecef[2]];
    double dot(List<double> a) => a[0] * d[0] + a[1] * d[1] + a[2] * d[2];
    final r = math.sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
    final el = math.asin(dot(up) / r) / _d2r;
    var az = math.atan2(dot(east), dot(north)) / _d2r;
    if (az < 0) az += 360;
    return (az: az, el: el, range: r);
  }
}

/// Meeus, Astronomical Algorithms ch. 25 (apparent Sun, low accuracy).
List<double> sunDirEcef(double jd) {
  final t = (jd - 2451545.0) / 36525.0;
  final l0 = 280.46646 + 36000.76983 * t + 0.0003032 * t * t;
  final m = (357.52911 + 35999.05029 * t - 0.0001537 * t * t) * _d2r;
  final c = (1.914602 - 0.004817 * t - 0.000014 * t * t) * math.sin(m) + (0.019993 - 0.000101 * t) * math.sin(2 * m) + 0.000289 * math.sin(3 * m);
  final om = (125.04 - 1934.136 * t) * _d2r;
  final lam = (l0 + c - 0.00569 - 0.00478 * math.sin(om)) * _d2r;
  final eps0 = 23 + (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60;
  final eps = (eps0 + 0.00256 * math.cos(om)) * _d2r;
  final eci = [math.cos(lam), math.cos(eps) * math.sin(lam), math.sin(eps) * math.sin(lam)];
  return rotZ(eci, gmstRef(jd));
}

/// Satellite position (Earth-fixed, km) from the shared SGP4 propagator.
List<double>? satEcef(Sgp4Satellite s, double jd) {
  final st = s.propagate((jd - s.tle.epochJd) * 1440.0);
  if (st == null) return null;
  return rotZ([st.x, st.y, st.z], gmstRef(jd));
}

/// Sunlit test with the Earth's conical umbra / penumbra (point-to-disc
/// geometry), returned as (surely lit, possibly lit) with a 10 km margin.
({bool strict, bool loose}) litOf(List<double> r, List<double> s) {
  final proj = r[0] * s[0] + r[1] * s[1] + r[2] * s[2];
  if (proj > 0) return (strict: true, loose: true);
  final x = -proj;
  final px = r[0] - proj * s[0], py = r[1] - proj * s[1], pz = r[2] - proj * s[2];
  final perp = math.sqrt(px * px + py * py + pz * pz);
  final pen = _wgsA + x * 0.00466, umb = _wgsA - x * 0.00461;
  return (strict: perp > pen + 10, loose: perp > umb - 10);
}

class RefPass {
  RefPass(this.id, this.riseJd, this.setJd, this.peakJd, this.maxEl);
  final String id;
  final double riseJd, setJd, peakJd, maxEl;
  DateTime get rise => dtOf(riseJd);
  DateTime get peak => dtOf(peakJd);
}

class Vis {
  Vis(this.mustVisible, this.mustNotVisible, this.surelyLitRun, this.neverLit);
  final bool mustVisible, mustNotVisible, surelyLitRun, neverLit;
}

/// Brute-force pass search: elevation sampled every 5 s, boundaries bisected
/// to 0.05 s, culmination by golden section.
List<RefPass> refPasses(Sgp4Satellite sat, String id, Site site, double fromJd, double toJd, double minEl) {
  double el(double jd) {
    final r = satEcef(sat, jd);
    return r == null ? -90 : site.look(r).el;
  }

  double bisect(double a, double b, bool riseEdge) {
    for (var i = 0; i < 30; i++) {
      final m = (a + b) / 2;
      final above = el(m) >= minEl;
      if (above == riseEdge) {
        b = m;
      } else {
        a = m;
      }
    }
    return (a + b) / 2;
  }

  const step = 5 / 86400.0;
  final out = <RefPass>[];
  var prev = el(fromJd);
  double? rise = prev >= minEl ? fromJd : null;
  for (var jd = fromJd + step; jd <= toJd; jd += step) {
    final e = el(jd);
    if (prev < minEl && e >= minEl) rise = bisect(jd - step, jd, true);
    if (prev >= minEl && e < minEl && rise != null) {
      final set = bisect(jd - step, jd, false);
      var a = rise, b = set;
      const g = 0.6180339887498949;
      for (var i = 0; i < 60; i++) {
        final c = b - (b - a) * g, d = a + (b - a) * g;
        if (el(c) > el(d)) {
          b = d;
        } else {
          a = c;
        }
      }
      final pk = (a + b) / 2;
      out.add(RefPass(id, rise, set, pk, el(pk)));
      rise = null;
    }
    prev = e;
  }
  return out;
}

/// Naked-eye visibility of one pass over [fromJd, toJd], with margins so that
/// only cases no reasonable model could disagree on are asserted.
Vis visOf(Sgp4Satellite sat, Site site, double fromJd, double toJd) {
  final n = ((toJd - fromJd) * 86400).floor();
  final spacing = (toJd - fromJd) * 86400 / 23.0; // the app samples 24 points
  var run = 0, best = 0, litRun = 0, bestLit = 0;
  var anyLoose = false, anyLitLoose = false;
  for (var i = 0; i <= n; i++) {
    final jd = fromJd + i / 86400.0;
    final r = satEcef(sat, jd);
    if (r == null) continue;
    final s = sunDirEcef(jd);
    final lit = litOf(r, s);
    final sunEl = site.look([s[0] * 1.496e8, s[1] * 1.496e8, s[2] * 1.496e8]).el;
    final strict = lit.strict && sunEl < -6.3;
    if (lit.loose && sunEl < -5.7) anyLoose = true;
    if (lit.loose) anyLitLoose = true;
    run = strict ? run + 1 : 0;
    best = math.max(best, run);
    litRun = lit.strict ? litRun + 1 : 0;
    bestLit = math.max(bestLit, litRun);
  }
  return Vis(best >= spacing + 3, !anyLoose, bestLit >= spacing + 3, !anyLitLoose);
}

/// TLE modulo-10 checksum, written here to build test element sets.
String withChecksum(String first68) {
  var s = 0;
  for (final ch in first68.substring(0, 68).split('')) {
    if (RegExp(r'\d').hasMatch(ch)) s += int.parse(ch);
    if (ch == '-') s += 1;
  }
  return '${first68.substring(0, 68)}${s % 10}';
}

class FakeSensors extends SensorHub {
  double? heading, pitch;
  @override
  double? get headingDeg => heading;
  @override
  double? get pitchDeg => pitch;
  @override
  void acquire() {}
  @override
  void release() {}
  void feed(double? h, double? p) {
    heading = h;
    pitch = p;
    notifyListeners();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Orbit features end to end', timeout: const Timeout(Duration(minutes: 45)), (t) async {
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
    var geoMode = 'deniedForever';
    final geoCalls = <String>[];
    mm.setMockMethodCallHandler(const MethodChannel('flutter.baseflow.com/geolocator_apple'), (call) async {
      geoCalls.add(call.method);
      switch (call.method) {
        case 'checkPermission':
          return geoMode == 'deniedForever' ? 1 : (geoMode == 'denied' ? 0 : 2);
        case 'requestPermission':
          return geoMode == 'deniedForever' ? 1 : (geoMode == 'denied' ? 0 : 2);
        case 'isLocationServiceEnabled':
          return geoMode != 'serviceOff';
        case 'getCurrentPosition':
        case 'getLastKnownPosition':
          return <String, dynamic>{
            'latitude': 37.7456,
            'longitude': -119.5936,
            'altitude': 1200.0,
            'accuracy': 5.0,
            'heading': 0.0,
            'speed': 0.0,
            'speed_accuracy': 0.0,
            'altitude_accuracy': 3.0,
            'heading_accuracy': 0.0,
            'timestamp': DateTime.now().millisecondsSinceEpoch.toDouble(),
            'is_mocked': false,
          };
        case 'openAppSettings':
        case 'openLocationSettings':
          return true;
      }
      return null;
    });
    final shares = <Map<Object?, Object?>>[];
    mm.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'), (call) async {
      shares.add(Map<Object?, Object?>.from(call.arguments as Map));
      return 'dev.fluttercommunity.plus/share/unavailable';
    });
    final reviewCalls = <String>[];
    mm.setMockMethodCallHandler(const MethodChannel('dev.britannio.in_app_review'), (call) async {
      reviewCalls.add('${call.method}:${call.arguments}');
      return call.method == 'isAvailable' ? false : null;
    });

    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    await waitFor(t, () => store.loaded, seconds: 30);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);

    Finder pageScroll() => find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;
    void toTop() => t.state<ScrollableState>(pageScroll()).position.jumpTo(0);
    Future<void> reveal(Finder f, {int maxScrolls = 80}) async {
      for (final dir in [250.0, -250.0]) {
        if (f.evaluate().isNotEmpty) break;
        try {
          await t.scrollUntilVisible(f, dir, scrollable: pageScroll(), maxScrolls: maxScrolls);
        } catch (_) {}
      }
      if (f.evaluate().isNotEmpty) {
        await t.ensureVisible(f.first);
        await settle(t, 400);
      }
    }

    Future<bool> tapOn(Finder f, [int wait = 1200]) async {
      await reveal(f);
      if (f.evaluate().isEmpty) return false;
      await t.tap(f.first, warnIfMissed: false);
      await settle(t, wait);
      return true;
    }

    Finder snack(String part) => find.descendant(of: find.byType(SnackBar), matching: find.textContaining(part));
    void hideSnack() => t.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first).hideCurrentSnackBar();
    Finder field(String label) => find.descendant(of: find.ancestor(of: find.text(label), matching: find.byType(DsField)), matching: find.byType(TextField));

    // ===== SGP4 on the device vs published reference vectors =====
    {
      final tle = Tle.parse('TEST 88888', '1 88888U          80275.98708465  .00073094  13844-3  66816-4 0    87',
          '2 88888  72.8435 115.9689 0086731  52.6988 110.5714 16.05824518  1058');
      final s = tle == null ? null : Sgp4Satellite(tle);
      final a = s?.propagate(0), b = s?.propagate(360);
      double err(StateVector? v, List<double> r) => v == null ? 1e9 : math.sqrt(math.pow(v.x - r[0], 2) + math.pow(v.y - r[1], 2) + math.pow(v.z - r[2], 2));
      final e0 = err(a, [2328.96975262, -5995.22051338, 1719.97297192]);
      final e1 = err(b, [2456.10706533, -6071.93855503, 1222.89768554]);
      check(e0 < 1e-3 && e1 < 1e-3, 'F4 SGP4 on device matches Vallado tcppver.out for 88888 (t=0: ${(e0 * 1000).toStringAsFixed(3)} m, t=360: ${(e1 * 1000).toStringAsFixed(3)} m)');
    }

    // ===== F1 first run =====
    check(store.loadError == null && store.catalog.length >= 150, 'F1 bundled catalogue loads (${store.catalog.length} near-Earth objects, error ${store.loadError})');
    check(SatelliteCatalog.freeTier(store.catalog).length == 8, 'F9 free tier is the 8 featured targets (${SatelliteCatalog.freeTier(store.catalog).length})');
    final ageDays = store.catalogAgeDays;
    check(ageDays < 30, 'F5 bundled elements are fresh enough to predict (median age ${ageDays.toStringAsFixed(1)} d)');
    check(find.text(l('Set where you watch from', '先设定观测点')).evaluate().isNotEmpty, 'F1 first run shows the set-your-site state');
    await shot('first-run');
    await tapOn(find.text(l('Set observing site', '设定观测点')));
    check(find.byType(SiteScreen).evaluate().isNotEmpty, 'F1 the empty-state button opens the site screen');

    // ===== F2 GPS =====
    final gpsLabel = l('Use GPS location', '使用 GPS 位置');
    Future<void> gpsCase(String mode, String msgPart, String actionLabel, String? expectCall, String shotName) async {
      geoMode = mode;
      geoCalls.clear();
      await tapOn(find.text(gpsLabel), 2000);
      final shown = snack(msgPart).evaluate().isNotEmpty;
      final action = find.descendant(of: find.byType(SnackBar), matching: find.text(actionLabel));
      check(shown && action.evaluate().isNotEmpty, 'F2 GPS $mode: reason "$msgPart" with "$actionLabel"');
      await shot(shotName);
      if (action.evaluate().isNotEmpty) {
        await t.tap(action.first, warnIfMissed: false);
        await settle(t, 800);
        if (expectCall != null) check(geoCalls.contains(expectCall), 'F2 GPS $mode: "$actionLabel" calls $expectCall');
        if (mode == 'denied') check(geoCalls.where((c) => c == 'requestPermission').length >= 2, 'F2 GPS denied: "Ask again" asks again');
      }
      hideSnack();
      await settle(t, 600);
      check(store.site == null, 'F2 GPS $mode leaves no site behind');
    }

    await gpsCase('deniedForever', l('permanently denied', '永久拒绝', zht: '永久拒絕', ja: '完全に拒否', de: 'dauerhaft abgelehnt'), l('Settings', '去设置'), 'openAppSettings', 'gps-denied-forever');
    await gpsCase('denied', l('Location permission denied', '定位权限被拒绝', zht: '定位權限被拒絕', ja: '位置情報の許可が拒否されました', de: 'Standortzugriff abgelehnt'), l('Ask again', '重新申请'), null, 'gps-denied');
    await gpsCase('serviceOff', l('Location services are off', '定位服务未开启', zht: '定位服務未開啟', ja: '位置情報サービスがオフです', de: 'Ortungsdienste sind aus'), l('Location settings', '定位设置'), 'openLocationSettings', 'gps-service-off');
    geoMode = 'granted';
    await tapOn(find.text(gpsLabel), 2500);
    final gs = store.site;
    check(gs != null && (gs.latitude - 37.7456).abs() < 1e-6 && (gs.longitude + 119.5936).abs() < 1e-6 && (gs.altitudeKm - 1.2).abs() < 1e-6,
        'F2 GPS granted saves the fix (${gs?.latitude}, ${gs?.longitude}, ${gs?.altitudeKm} km)');
    check(gs?.name == l('Current location', '当前位置'), 'F2 GPS fix is named "${gs?.name}"');
    check(find.text('37.7456').evaluate().isNotEmpty && find.text('-119.5936').evaluate().isNotEmpty, 'F2 GPS fills the latitude/longitude fields');
    check(snack(l('Observing site updated', '观测点已更新')).evaluate().isNotEmpty, 'F2 GPS confirms with a toast');
    await shot('gps-granted');
    hideSnack();

    // ===== F3 manual site with validation =====
    await t.enterText(field(l('Site name', '观测点名称')), l('Lisbon', '里斯本', zht: '里斯本', ja: 'リスボン', de: 'Lissabon'));
    await t.enterText(field(l('Latitude', '纬度')), '95');
    await t.enterText(field(l('Longitude', '经度')), '200');
    await t.enterText(field(l('Magnetic declination (optional)', '磁偏角（可选）')), 'abc');
    await settle(t, 400);
    await tapOn(find.text(l('Use this observing site', '使用这个观测点')));
    check(find.text(l('Latitude must be between −90 and 90.', '纬度要在 −90 到 90 之间。')).evaluate().isNotEmpty, 'F3 latitude 95 is refused with a field error');
    check(find.text(l('Longitude must be between −180 and 180.', '经度要在 −180 到 180 之间。')).evaluate().isNotEmpty, 'F3 longitude 200 is refused with a field error');
    check(find.text(l('Use a number from −90 to 90, east positive, or leave it blank.', '填 −90 到 90 之间的数，东偏为正；不知道就留空。')).evaluate().isNotEmpty,
        'F3 declination "abc" is refused with a field error');
    check(store.site?.latitude == 37.7456, 'F3 refused values are not saved');
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t, 600);
    await shot('site-errors');
    await t.enterText(field(l('Latitude', '纬度')), '38.7223');
    await t.enterText(field(l('Longitude', '经度')), '−9.1393'); // typographic minus, as copied from a web page
    await t.enterText(field(l('Magnetic declination (optional)', '磁偏角（可选）')), '-1.5');
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t, 400);
    final savedAt = DateTime.now();
    await tapOn(find.text(l('Use this observing site', '使用这个观测点')), 1500);
    final ms = store.site;
    check(ms != null && ms.latitude == 38.7223 && ms.longitude == -9.1393 && ms.magneticDeclinationDeg == -1.5 && ms.name == l('Lisbon', '里斯本', zht: '里斯本', ja: 'リスボン', de: 'Lissabon'),
        'F3 manual site saved: ${ms?.latitude}, ${ms?.longitude}, decl ${ms?.magneticDeclinationDeg}, "${ms?.name}"');
    check(find.byType(SiteScreen).evaluate().isEmpty, 'F3 saving returns to the forecast');
    await waitFor(t, () => !store.searching && store.lastSearchAt != null && store.lastSearchAt!.isAfter(savedAt), seconds: 90);
    await settle(t, 1500);

    // Stop after reproducing the forecast gesture in a clean viewport.
    final traceList = find.descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byType(Scrollable),
    ).first;
    final tracePosition = t.state<ScrollableState>(traceList).position;
    final traceRect = t.getRect(traceList);
    final traceStart = Offset(traceRect.center.dx, traceRect.top + 110);
    note('REFRESH TRACE viewport=$traceRect start=$traceStart position=$tracePosition');
    await t.dragFrom(traceStart, const Offset(0, -350));
    await settle(t, 700);
    note('REFRESH TRACE scroll-up pixels=${tracePosition.pixels}');
    tracePosition.jumpTo(tracePosition.minScrollExtent);
    await settle(t, 600);
    note('REFRESH TRACE start pixels=${tracePosition.pixels} extentBefore=${tracePosition.extentBefore}');
    final traceGesture = await t.startGesture(traceStart);
    for (var tick = 0; tick < 16; tick++) {
      await traceGesture.moveBy(Offset(0, traceRect.height / 26));
      await t.pump(const Duration(milliseconds: 40));
    }
    note('REFRESH TRACE spinner=${find.byType(RefreshProgressIndicator).evaluate().isNotEmpty}');
    await traceGesture.up();
    await settle(t, 400);
    note('REFRESH TRACE search=${store.searching} updated=${store.lastSearchAt}');
    await binding.takeScreenshot('refresh-diagnostic');
    if (const bool.fromEnvironment('ORBIT_REFRESH_TRACE', defaultValue: true)) return;

    // ===== F4 forecast vs independent search =====
    final site = Site(38.7223, -9.1393, 0.0);
    final searchedAt = store.lastSearchAt!;
    final winStart = jdOf(searchedAt) - 60 / 86400.0;
    final winEnd = winStart + OrbitStore.freeWindowDays;
    final free = SatelliteCatalog.freeTier(store.catalog);
    final sats = {for (final e in free) e.id: Sgp4Satellite(e.tle)};
    final ref = <RefPass>[];
    final sw = Stopwatch()..start();
    for (final e in free) {
      ref.addAll(refPasses(sats[e.id]!, e.id, site, winStart - 0.02, winEnd + 0.02, 10.0));
    }
    note('independent search: ${ref.length} passes ≥10° for 8 targets in ${sw.elapsedMilliseconds} ms');
    final passes = store.passes;
    check(passes.isNotEmpty, 'F4 free forecast lists passes for Lisbon (${passes.length})');

    var worstRiseEl = 0.0, worstPeak = 0.0, worstAz = 0.0;
    var matched = 0;
    void comparePass(SatPass p, List<RefPass> pool, Map<String, Sgp4Satellite> satMap, String tag, {required double winS, required double winE}) {
      final cand = pool.where((r) => r.id == p.satId && (r.peak.difference(p.peak.toUtc()).inSeconds).abs() < 180).toList();
      if (cand.isEmpty) {
        check(false, '$tag ${p.satName} ${p.start.toUtc().toIso8601String()} has no counterpart in the independent search');
        return;
      }
      matched++;
      final r = cand.first;
      final s = satMap[p.satId]!;
      final riseLook = site.look(satEcef(s, jdOf(p.start))!);
      final setLook = site.look(satEcef(s, jdOf(p.end))!);
      final peakLook = site.look(satEcef(s, jdOf(p.peak))!);
      const minEl = 10.0;
      // A pass already under way when the search window opens (or still up
      // when it closes) is clipped at the window edge by design.
      // Rise/set are followed past the window edges, so only an end sitting
      // exactly on an edge would be a clipped one.
      final riseEdge = (jdOf(p.start) - winS).abs() < 2 / 86400.0, setEdge = (jdOf(p.end) - winE).abs() < 2 / 86400.0;
      final dRise = riseEdge ? 0.0 : (riseLook.el - minEl).abs(), dSet = setEdge ? 0.0 : (setLook.el - minEl).abs();
      worstRiseEl = math.max(worstRiseEl, math.max(dRise, dSet));
      final ok1 = dRise < 1.0 && dSet < 1.0;
      final dPeakEl = riseEdge || setEdge ? 0.0 : (p.peakElevation - r.maxEl).abs();
      final dPeakT = riseEdge || setEdge ? 0.0 : (p.peak.toUtc().difference(r.peak).inMilliseconds / 1000).abs();
      worstPeak = math.max(worstPeak, dPeakEl);
      final ok2 = dPeakEl < 0.05 && (dPeakT < 10 || dPeakEl < 0.01);
      double dAz(double a, double b) => ((a - b + 540) % 360 - 180).abs();
      final az = [dAz(riseLook.az, p.startAzimuth), dAz(setLook.az, p.endAzimuth), dAz(peakLook.az, p.peakAzimuth)];
      final azErr = az.reduce(math.max);
      worstAz = math.max(worstAz, azErr);
      final ok3 = azErr < 0.05 && (peakLook.el - p.peakElevation).abs() < 0.02;
      if (!(ok1 && ok2 && ok3)) {
        check(false,
            '$tag ${p.satName} ${p.start.toUtc().toIso8601String()}: rise el ${riseLook.el.toStringAsFixed(2)}° set el ${setLook.el.toStringAsFixed(2)}° (want $minEl), peak ${p.peakElevation.toStringAsFixed(3)}° vs ${r.maxEl.toStringAsFixed(3)}° Δt ${dPeakT.toStringAsFixed(1)} s, az err ${azErr.toStringAsFixed(3)}°');
      }
      final v = visOf(s, site, jdOf(p.start), jdOf(p.end));
      if (v.mustVisible && !p.visible) check(false, '$tag ${p.satName} ${p.start.toUtc()} is plainly visible but the app says ${p.visibility.name}');
      if (v.mustNotVisible && p.visible) check(false, '$tag ${p.satName} ${p.start.toUtc()} cannot be seen but the app says visible');
      if (!p.visible && v.surelyLitRun && p.visibility == PassVisibility.eclipsed) check(false, '$tag ${p.satName} ${p.start.toUtc()} is sunlit but called eclipsed');
      if (!p.visible && v.neverLit && p.visibility == PassVisibility.daylight) check(false, '$tag ${p.satName} ${p.start.toUtc()} is in shadow throughout but called daylight');
    }

    final failBefore = failures.length;
    for (final p in passes) {
      comparePass(p, ref, sats, 'F4', winS: winStart, winE: winEnd);
      check(jdOf(p.start) <= winEnd + 2 / 1440.0, 'F4 ${p.satName} ${p.start.toUtc()} lies inside the 48 h window');
    }
    // Completeness: plainly visible passes the app must have listed.
    var missing = 0, expected = 0;
    for (final r in ref) {
      if (r.maxEl < 11 || r.riseJd < winStart + 20 / 1440.0 || r.setJd > winEnd - 20 / 1440.0) continue;
      final v = visOf(sats[r.id]!, site, r.riseJd, r.setJd);
      if (!v.mustVisible) continue;
      expected++;
      final hit = passes.any((p) => p.satId == r.id && (p.peak.toUtc().difference(r.peak).inSeconds).abs() < 180);
      if (!hit) {
        missing++;
        check(false, 'F4 independent search finds a visible pass the app does not list: ${r.id} ${r.rise.toIso8601String()} peak ${r.maxEl.toStringAsFixed(1)}°');
      }
    }
    check(failures.length == failBefore,
        'F4 ${passes.length} app passes vs independent search: $matched matched, $expected plainly visible expected, $missing missing; worst |el at rise/set − 10°| ${worstRiseEl.toStringAsFixed(2)}°, worst peak Δel ${worstPeak.toStringAsFixed(3)}°, worst az Δ ${worstAz.toStringAsFixed(3)}°');
    final sorted = [for (var i = 1; i < passes.length; i++) !passes[i].start.isBefore(passes[i - 1].start)].every((x) => x);
    check(sorted, 'F4 passes are listed in time order');
    check(passes.every((p) => p.visible && SatelliteCatalog.freeTier(store.catalog).any((e) => e.id == p.satId)), 'F4 free list holds only visible passes of the 8 featured targets');

    // ===== F5 home hero =====
    final next = store.nextPass;
    if (next == null) {
      check(find.text(l('A quiet few nights overhead', '这几天头顶很安静')).evaluate().isNotEmpty, 'F5 no pass: quiet state shown');
    } else {
      check(find.text(next.displayName).evaluate().isNotEmpty, 'F5 hero names the next pass (${next.displayName})');
      final bearing = '${compassPointOf(next.startAzimuth)} → ${compassPointOf(next.endAzimuth)} · ${next.peakElevation.round()}°';
      check(find.text(bearing).evaluate().isNotEmpty, 'F5 hero bearing line "$bearing"');
      check(find.textContaining(formatClock(next.start)).evaluate().isNotEmpty, 'F5 hero shows the rise time ${formatClock(next.start)}');
      if (next.satId == '25544' && next.brightestMagnitude != null) {
        check(next.brightestMagnitude! > -4.5 && next.brightestMagnitude! < 2.5, 'F5 ISS magnitude estimate is plausible (${next.brightestMagnitude!.toStringAsFixed(1)})');
      }
      final noMag = next.brightestMagnitude == null && curatedSatellites[next.satId]?.mag == null;
      check(noMag || next.brightestMagnitude != null, 'F5 magnitude shown only where a standard magnitude is known');
      check(find.textContaining(l('Epoch', '轨道', zht: '軌道', ja: '軌道', de: 'Epoche')).evaluate().isNotEmpty, 'F5 hero shows the element age');
    }
    await shot('home-forecast');
    if (passes.length > 1) {
      final second = passes.firstWhere((p) => p != next, orElse: () => passes.first);
      await reveal(find.textContaining(second.displayName, findRichText: true));
      check(find.textContaining(formatClock(second.start), findRichText: true).evaluate().isNotEmpty, 'F5 "Coming up" lists ${second.displayName} at ${formatClock(second.start)}');
      await shot('home-coming-up');
      toTop();
      await settle(t, 600);
    }

    // ===== F8 share from home =====
    shares.clear();
    await tapOn(find.byTooltip(l('Share', '分享')));
    final homeShare = shares.isEmpty ? '' : '${shares.last['text']}';
    check(next == null ? homeShare.isNotEmpty : (homeShare.contains(next.displayName) && homeShare.contains(formatClock(next.start)) && homeShare.contains(compassPointOf(next.startAzimuth))),
        'F8 home share text describes the next pass: "$homeShare"');

    // ===== F6 pass detail =====
    if (next != null) {
      await tapOn(find.text(l('Open pass & pointing', '打开过境与指向')), 2000);
      check(find.byType(PassScreen).evaluate().isNotEmpty, 'F6 hero button opens the pass');
      for (final (label, time, az) in [
        (l('Rise', '升起'), next.start, next.startAzimuth),
        (l('Peak', '最高'), next.peak, next.peakAzimuth),
        (l('Set', '落下'), next.end, next.endAzimuth),
      ]) {
        final row = find.ancestor(of: find.text(label), matching: find.byType(Row)).first;
        final txt = row.evaluate().isEmpty ? <String>[] : find.descendant(of: row, matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').toList();
        check(txt.contains(formatClock(time, seconds: true)) && txt.contains('${az.round()}°'), 'F6 $label row shows ${formatClock(time, seconds: true)} at ${az.round()}° (row: $txt)');
      }
      final riseRow = find.descendant(of: find.ancestor(of: find.text(l('Rise', '升起')), matching: find.byType(Row)).first, matching: find.byType(Text));
      final riseEl = riseRow.evaluate().map((e) => (e.widget as Text).data ?? '').lastOrNull ?? '';
      check(riseEl == '10°', 'F6 Rise row elevation reads "$riseEl" (passes start at the 10° threshold)');
      check(find.text(verdict(next)).evaluate().isNotEmpty, 'F6 verdict note shown');
      await shot('pass-detail');
      shares.clear();
      await tapOn(find.byTooltip(l('Share', '分享')));
      final ps = shares.isEmpty ? '' : '${shares.last['text']}';
      check(ps.contains(next.displayName) && ps.contains('${next.peakElevation.round()}°'), 'F8 pass share text: "$ps"');
      await tapOn(find.text(l('View samples', '查看逐点数据')), 1500);
      final firstSample = next.track.firstWhere((s) => s.elevationDeg >= 0);
      check(find.text(formatClock(firstSample.time.toLocal(), seconds: true)).evaluate().isNotEmpty, 'F6 track samples sheet lists ${formatClock(firstSample.time.toLocal(), seconds: true)}');
      await shot('pass-samples');
      await tapOn(find.byIcon(Icons.close).last, 800);

      // ===== F7 pointing, preview =====
      await tapOn(find.text(l('Point me to the pass', '带我对准它')), 2000);
      final inProgress = DateTime.now().isAfter(next.start);
      check(find.byType(AlignScreen).evaluate().isNotEmpty, 'F7 pointing screen opens');
      if (!inProgress) {
        check(find.text(l('Preview: rise point at ${formatClock(next.start)}', '预览：升起点 ${formatClock(next.start)}', zht: '預覽：升起點 ${formatClock(next.start)}', ja: 'プレビュー:出現 ${formatClock(next.start)}', de: 'Vorschau: Aufgang ${formatClock(next.start)}')).evaluate().isNotEmpty, 'F7 before the pass the screen is labelled a preview');
        check(find.text(l('Target bearing ${next.startAzimuth.round()}° · elevation 0°', '目标方位 ${next.startAzimuth.round()}° · 仰角 0°', zht: '目標方位 ${next.startAzimuth.round()}° · 仰角 0°', ja: '目標の方位 ${next.startAzimuth.round()}° · 高度 0°', de: 'Ziel: Azimut ${next.startAzimuth.round()}° · Höhe 0°')).evaluate().isNotEmpty,
            'F7 preview points at the rise bearing ${next.startAzimuth.round()}°');
      }
      await shot('align-preview');
      await tapOn(find.text(l('Return to pass', '回到过境')));
      nav.popUntil((r) => r.isFirst);
      await settle(t);
    }

    // ===== F7 pointing, live (synthetic sensors) =====
    {
      final fake = FakeSensors();
      final now = DateTime.now();
      final iss = store.catalog.firstWhere((e) => e.id == '25544');
      PassSample smp(DateTime at, double az, double el) => PassSample(time: at, azimuthDeg: az, elevationDeg: el, rangeKm: 800, sunlit: true, magnitude: null);
      SatPass synth(String id, DateTime s, DateTime e) => SatPass(
            satId: id, satName: 'ISS (ZARYA)', satNameZh: '国际空间站', start: s, peak: s.add(const Duration(minutes: 3)), end: e,
            startAzimuth: 300, peakAzimuth: 200, endAzimuth: 120, peakElevation: 40, peakRangeKm: 600,
            visibility: PassVisibility.visible, brightestMagnitude: null, track: [smp(s, 300, 10), smp(e, 120, 10)]);
      nav.push(MaterialPageRoute(builder: (_) => AlignScreen(pass: synth('25544', now.subtract(const Duration(minutes: 2)), now.add(const Duration(minutes: 8))), store: store, sensors: fake)));
      await settle(t, 1500);
      final issSat = Sgp4Satellite(iss.tle);
      final at = site.look(satEcef(issSat, jdOf(DateTime.now()))!);
      check(find.text(l('Live guidance', '实时引导')).evaluate().isNotEmpty, 'F7 during a pass the screen says live guidance');
      final targetLine = find.textContaining(l('Target bearing ', '目标方位 ', zht: '目標方位 ', ja: '目標の方位 ', de: 'Ziel: Azimut '));
      final tl = targetLine.evaluate().isEmpty ? '' : (targetLine.evaluate().first.widget as Text).data ?? '';
      final m = RegExp(r'(-?\d+)°.*?(-?\d+)°').firstMatch(tl);
      final shownAz = m == null ? -999 : int.parse(m.group(1)!), shownEl = m == null ? -999 : int.parse(m.group(2)!);
      double dA(num a, num b) => ((a - b + 540) % 360 - 180).abs().toDouble();
      check(dA(shownAz, at.az) <= 1.5 && (shownEl - at.el).abs() <= 1.5, 'F7 live target ($tl) matches the ISS now: az ${at.az.toStringAsFixed(1)}°, el ${at.el.toStringAsFixed(1)}°');
      // The phone reads magnetic north; the site's declination is −1.5°.
      fake.feed((at.az + 1.5 - 40) % 360, at.el - 25);
      await settle(t, 800);
      final right = l('40° right', '右 40°', zht: '右 40°', ja: '右へ 40°', de: '40° rechts'), up = l('25° up', '上 25°', zht: '上 25°', ja: '上へ 25°', de: '25° hoch');
      final head = find.textContaining(l('° right', '右 ', zht: '右 ', ja: '右へ ', de: '° rechts'));
      final ht = head.evaluate().isEmpty ? '' : (head.evaluate().first.widget as Text).data ?? '';
      check(ht.contains(RegExp(l(r'(39|40|41)° right', r'右 (39|40|41)°'))) && ht.contains(RegExp(l(r'(24|25|26)° up', r'上 (24|25|26)°'))),
          'F7 off-target instruction reads "$ht" (want about "$right · $up", declination applied)');
      check(find.textContaining(l('No magnetic declination set', '观测点还没填磁偏角', zht: '觀測點還沒填磁偏角', ja: '磁気偏角が未設定', de: 'keine Missweisung eingetragen')).evaluate().isEmpty, 'F7 with a declination set, the magnetic-north warning is gone');
      await shot('align-live-off-target');
      final now2 = site.look(satEcef(issSat, jdOf(DateTime.now()))!);
      fake.feed((now2.az + 1.5) % 360, now2.el);
      await settle(t, 800);
      check(find.text(l('Aligned', '对准了')).evaluate().isNotEmpty, 'F7 pointing at the satellite says "Aligned"');
      await shot('align-live-on-target');
      nav.pop();
      await settle(t);
      nav.push(MaterialPageRoute(builder: (_) => AlignScreen(pass: synth('25544', now.subtract(const Duration(minutes: 30)), now.subtract(const Duration(minutes: 20))), store: store, sensors: fake)));
      await settle(t, 1200);
      check(find.text(l('This pass is over', '这次过境已经结束')).evaluate().isNotEmpty, 'F7 a finished pass says it is over');
      nav.pop();
      await settle(t);
      nav.push(MaterialPageRoute(builder: (_) => AlignScreen(pass: synth('00001', now.subtract(const Duration(minutes: 1)), now.add(const Duration(minutes: 5))), store: store, sensors: fake)));
      await settle(t, 1200);
      check(find.text(l('This satellite is no longer in the catalogue', '这颗卫星已不在目录里')).evaluate().isNotEmpty, 'F7 a satellite missing from the catalogue is explained');
      await shot('align-missing-satellite');
      nav.pop();
      await settle(t);
    }

    // ===== F9 targets (free) + F11 paywall =====
    await tapOn(find.text(l('Targets', '目标')));
    check(find.byType(TargetsScreen).evaluate().isNotEmpty, 'F9 Targets opens');
    check(find.text(l('8 featured targets free · full catalogue with Pro', '免费追踪 8 个精选目标 · Pro 追踪完整目录', zht: '免費追蹤 8 個精選目標 · Pro 追蹤完整目錄', ja: '無料で注目の 8 対象 · Pro で全カタログ', de: '8 Top-Ziele kostenlos · ganzer Katalog mit Pro')).evaluate().isNotEmpty, 'F9 says 8 free, full catalogue with Pro');
    check(find.text(l('Tracked', '追踪中')).evaluate().length == 8, 'F9 eight rows are tracked on the free tier (${find.text(l('Tracked', '追踪中')).evaluate().length})');
    final issAge = store.catalog.firstWhere((e) => e.id == '25544').tle.ageInDays(DateTime.now());
    check(find.textContaining('#25544 · ${epochAge(issAge)}').evaluate().isNotEmpty, 'F9 ISS row shows its element age (${epochAge(issAge)})');
    await shot('targets-free');
    final lockedEntry = store.catalog.firstWhere((e) => !e.featured);
    await tapOn(find.text(lockedEntry.displayName), 1500);
    check(find.byType(PaywallScreen).evaluate().isNotEmpty, 'F9 tapping a locked target (${lockedEntry.displayName}) opens the paywall');
    check(find.text(l('Unlock Pro', '解锁 Pro')).evaluate().isNotEmpty && find.text(l('Restore purchases', '恢复购买')).evaluate().isNotEmpty, 'F11 paywall has Unlock Pro and Restore purchases');
    await shot('paywall');
    await tapOn(find.text(l('Unlock Pro', '解锁 Pro')), 500);
    // Every snackbar text seen while waiting (purchase answers arrive as a
    // "looking…" notice first, then the outcome).
    final notices = <String>[];
    Future<bool> waitNotice(bool Function() done, {int seconds = 40}) => waitFor(t, () {
          for (final e in find.descendant(of: find.byType(SnackBar), matching: find.byType(Text)).evaluate()) {
            final s = (e.widget as Text).data ?? '';
            if (s.isNotEmpty && !notices.contains(s)) notices.add(s);
          }
          return done();
        }, seconds: seconds);
    final buyAnswered = await waitFor(t, () => find.byType(SnackBar).evaluate().isNotEmpty, seconds: 25);
    final buyText = buyAnswered ? find.descendant(of: find.byType(SnackBar), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data).join(' ') : '';
    check(buyAnswered, 'F11 Unlock Pro answers visibly on the simulator: "$buyText"');
    await shot('paywall-buy-answer');
    hideSnack();
    await settle(t, 600);
    notices.clear();
    await tapOn(find.text(l('Restore purchases', '恢复购买')), 500);
    final restoreAnswered = await waitNotice(() => notices.any((n) => !n.contains(l('Looking for', '正在查找', zht: '正在尋找', ja: '過去の購入を確認', de: 'Suche nach'))));
    check(restoreAnswered, 'F11 Restore purchases ends with a visible answer: $notices');
    hideSnack();
    await tapOn(find.text(l('Terms of use', '使用条款')));
    check(find.textContaining('stdeula').evaluate().isNotEmpty, 'F11 terms page links Apple\'s EULA');
    nav.pop();
    await settle(t, 800);
    await tapOn(find.text(l('Privacy policy', '隐私政策')));
    check(find.textContaining('lineascription@gmail.com').evaluate().isNotEmpty
        && find.byIcon(Icons.open_in_new).evaluate().isNotEmpty, 'F11 privacy policy page opens from the paywall');
    nav.pop();
    await settle(t, 800);
    await tapOn(find.byIcon(Icons.close).last);
    check(find.byType(PaywallScreen).evaluate().isEmpty && !store.pro, 'F11 closing the paywall changes nothing');

    // ===== F10 TLE import =====
    toTop();
    await settle(t, 500);
    await tapOn(find.text(l('Update data', '更新数据')));
    check(find.byType(ImportScreen).evaluate().isNotEmpty, 'F10 Update data opens the import screen');
    final importBtn = find.text(l('Check and import', '检查并导入'));
    final box = find.byType(TextField);
    // Text goes in the way most users bring it: copied elsewhere, then the
    // Paste button (typing a TLE by hand is not a real use).
    Future<String> runImport(String? text) async {
      if (text != null) {
        await Clipboard.setData(ClipboardData(text: text));
        await tapOn(find.text(l('Paste', '粘贴')), 800);
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 300);
      await tapOn(importBtn, 900);
      final card = find.descendant(of: find.byType(ImportScreen), matching: find.byIcon(Icons.error_outline)).evaluate().isNotEmpty ||
          find.descendant(of: find.byType(ImportScreen), matching: find.byIcon(Icons.check)).evaluate().isNotEmpty;
      if (!card) return '';
      final texts = find.descendant(of: find.byType(ImportScreen), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').toList();
      return texts.join(' | ');
    }

    final issText = store.catalog.firstWhere((e) => e.id == '25544').tle;
    final issBlock = '${issText.name}\n${issText.line1}\n${issText.line2}';
    var r = await runImport(null);
    check(r.contains(l('Paste some element-set text first.', '先粘贴一段轨道根数文本。')), 'F10 empty import explains what to paste');
    r = await runImport('hello world\nthis is not a TLE\n1 2 3');
    check(r.contains(l('No element sets recognised.', '没认出任何轨道根数。', zht: '沒有認出任何軌道根數。', ja: '軌道要素が見つかりません。', de: 'Keine Bahnelemente erkannt.')), 'F10 garbage text: "no element sets recognised"');
    await shot('import-garbage');
    final g1 = withChecksum('1 24876U 97035A   26340.50000000  .00000000  00000+0  00000+0 0  9990');
    final g2 = withChecksum('2 24876  55.5000 100.0000 0050000 100.0000 260.0000  2.00560000200000');
    r = await runImport('NAVSTAR 43 (USA 132)\n$g1\n$g2');
    check(r.contains(l('All 1 sets are deep-space objects', '这 1 组都是高轨目标', zht: '這 1 組都是高軌目標', ja: '1 件すべてが深宇宙の天体', de: 'Alle 1 Sätze sind Objekte im tiefen Raum')), 'F10 deep-space only set is refused with the reason');
    await shot('import-deep-space');
    final bad2 = '${issText.line2.substring(0, 68)}${(int.parse(issText.line2[68]) + 1) % 10}';
    r = await runImport('$issBlock\nISS CORRUPTED\n${issText.line1}\n$bad2');
    check(r.contains(l('1 updated · 1 failed the check', '1 个已更新 · 1 组校验失败', zht: '1 個已更新 · 1 組驗證失敗', ja: '1 件を更新 · 1 件がチェックに失敗', de: '1 aktualisiert · 1 ohne gültige Prüfsumme')), 'F10 good + bad-checksum sets: "1 updated · 1 failed the check" ($r)');
    await shot('import-checksum');
    final c1 = withChecksum(issText.line1.replaceFirst('25544U', '99999U'));
    final c2 = withChecksum(issText.line2.replaceFirst('2 25544', '2 99999'));
    await Clipboard.setData(ClipboardData(text: '  TEST TWIN\n  $c1\n\t$c2\n'));
    await tapOn(find.text(l('Paste', '粘贴')), 800);
    check(find.text('  TEST TWIN\n  $c1\n\t$c2\n').evaluate().isNotEmpty || (t.widget<TextField>(box).controller?.text.contains('99999') ?? false), 'F10 Paste fills the box from the clipboard');
    r = await runImport(null);
    check(r.contains(l('1 need Pro to enter the forecast (kept)', '1 个需要 Pro 才进入预报（已保存）', zht: '1 個需要 Pro 才會加入預報（已儲存）', ja: '1 件は Pro で予報に加わります(保存済み)', de: '1 brauchen Pro für die Vorhersage (gespeichert)')) && r.contains(l('1 new', '其中新增 1', zht: '其中新增 1', ja: 'うち新規 1', de: 'davon 1 neu')),
        'F10 free tier: new object kept, needs Pro ($r)');
    await shot('import-needs-pro');
    check(store.importedTleText.contains('99999') && store.importedTleText.contains('25544'), 'F10 imported sets are stored (ISS update + TEST TWIN)');
    check(store.catalog.any((e) => e.id == '99999'), 'F10 imported object is in the catalogue');
    await waitFor(t, () => !store.searching, seconds: 60);
    check(store.passes.every((p) => p.satId != '99999'), 'F10 free forecast does not track the imported object');
    final big = store.importTle('x' * (OrbitStore.maxImportBytes + 10));
    check(big.error != null && big.error!.contains(l('too large', '太大', zht: '太大', ja: '大きすぎます', de: 'zu groß')), 'F10 over-1 MB text is refused with a reason (store call; a 1 MB TextField is impractical to type)');
    nav.popUntil((r) => r.isFirst);
    await settle(t);

    // ===== F14 quiet state + robustness =====
    {
      final junk = Tle.parseAll('1 25544U 98067A   26342\n2 25544\n\n${'9' * 300}\n1 \n2 ');
      check(junk.isEmpty, 'F14 truncated / junk lines parse to nothing without throwing');
      final decayed = Tle.parse('DECAY', withChecksum('1 90001U 24001A   26300.00000000  .05000000  00000+0  50000-1 0  9990'),
          withChecksum('2 90001  51.6000 100.0000 0005000  90.0000 270.0000 16.30000000 10000'));
      var threw = false;
      try {
        if (decayed != null) {
          searchPasses([SatEntry(tle: decayed)], PassQuery(site: const ObserverSite(latitude: 38.7, longitude: -9.1), startUtc: DateTime.now().toUtc(), window: const Duration(days: 3), visibleOnly: false));
        }
        final oldIss = Tle.parse('OLD', withChecksum(issText.line1.replaceRange(18, 32, '25001.50000000')), issText.line2);
        if (oldIss != null) {
          searchPasses([SatEntry(tle: oldIss)], PassQuery(site: const ObserverSite(latitude: 38.7, longitude: -9.1), startUtc: DateTime.now().toUtc(), window: const Duration(days: 2), visibleOnly: false));
          check(freshnessOf(oldIss.ageInDays(DateTime.now())) == ElementFreshness.stale, 'F14 a year-old element set is labelled stale');
        }
        final equator = searchPasses(SatelliteCatalog.freeTier(store.catalog), PassQuery(site: const ObserverSite(latitude: 0, longitude: 0), startUtc: DateTime.now().toUtc(), window: const Duration(days: 1), visibleOnly: false));
        note('equator site: ${equator.length} passes in a day');
      } catch (e) {
        threw = true;
        note('engine threw: $e');
      }
      check(decayed != null && !threw, 'F14 decayed, year-old elements and an equatorial site search without throwing');
      final keep = store.site!;
      await store.setSite(const ObserverSite(latitude: -89.9, longitude: 0, name: 'South Pole'));
      await settle(t, 500);
      await waitFor(t, () => !store.searching, seconds: 60);
      await settle(t, 800);
      check(store.passes.isEmpty && find.text(l('A quiet few nights overhead', '这几天头顶很安静')).evaluate().isNotEmpty,
          'F14 midsummer at the South Pole (no darkness): quiet state, no crash (${store.passes.length} passes)');
      await shot('quiet-state');
      await store.setSite(keep);
      await waitFor(t, () => !store.searching, seconds: 60);
      await settle(t);
    }

    // ===== F12 settings (free) =====
    await tapOn(find.byIcon(Icons.settings_outlined));
    check(find.byType(SettingsScreen).evaluate().isNotEmpty, 'F12 settings opens from the home screen');
    await shot('settings-free');
    await tapOn(find.byType(Switch));
    check(find.byType(PaywallScreen).evaluate().isNotEmpty, 'F12 "passes you can\'t see" opens the paywall on the free tier');
    await tapOn(find.byIcon(Icons.close).last);
    check(!store.includeDarkPasses, 'F12 dark passes stay off without Pro');
    await tapOn(find.text(l('Forecast window', '预报范围')));
    await tapOn(find.text(l('7 days', '7 天', zht: '7 天', ja: '7 日', de: '7 Tage')), 1500);
    check(find.text(l('Forecasts longer than 2 days are part of Pro.', '超过 2 天的预报是 Pro 功能。', zht: '超過 2 天的預報是 Pro 功能。', ja: '2 日を超える予報は Pro の機能です。', de: 'Vorhersagen über 2 Tage gehören zu Pro.')).evaluate().isNotEmpty, 'F12 a 7-day window opens the paywall with the reason');
    await shot('paywall-window');
    await tapOn(find.byIcon(Icons.close).last);
    check(store.windowDays == 2, 'F12 window stays at 2 days without Pro');
    await tapOn(find.text(l('Forecast window', '预报范围')));
    await tapOn(find.text(l('1 day', '1 天', zht: '1 天', ja: '1 日', de: '1 Tag')), 1500);
    await waitFor(t, () => !store.searching, seconds: 60);
    final oneDayEnd = DateTime.now().add(const Duration(days: 1, minutes: 2));
    check(store.windowDays == 1 && store.passes.every((p) => p.start.isBefore(oneDayEnd)), 'F12 a 1-day window is free and the forecast shrinks to it (${store.passes.length} passes)');
    await tapOn(find.text(l('Forecast window', '预报范围')));
    await tapOn(find.text(l('2 days', '2 天', zht: '2 天', ja: '2 日', de: '2 Tage')), 1500);
    await waitFor(t, () => !store.searching, seconds: 60);
    reviewCalls.clear();
    await tapOn(find.text(l('Rate this app', '给我们评分')));
    check(reviewCalls.any((c) => c.startsWith('openStoreListing') && c.contains('6806894318')), 'F12 Rate this app opens the App Store page for id 6806894318 ($reviewCalls)');
    notices.clear();
    await tapOn(find.text(l('Restore purchases', '恢复购买')), 500);
    check(await waitNotice(() => notices.any((n) => !n.contains(l('Looking for', '正在查找', zht: '正在尋找', ja: '過去の購入を確認', de: 'Suche nach')))), 'F12 Restore purchases in settings ends with a visible answer: $notices');
    hideSnack();
    await tapOn(find.text(l('About', '关于')));
    check(find.textContaining(l('Orbit tells you when', 'Orbit 告诉你', zht: 'Orbit 告訴你', ja: 'Orbit は、頭上を通る', de: 'Orbit sagt dir')).evaluate().isNotEmpty, 'F12 About page opens');
    nav.pop();
    await settle(t, 800);
    await tapOn(find.text(l('Privacy policy', '隐私政策')));
    check(find.textContaining('lineascription@gmail.com').evaluate().isNotEmpty
        && find.byIcon(Icons.open_in_new).evaluate().isNotEmpty, 'F12 privacy policy page opens');
    nav.pop();
    await settle(t, 800);
    await tapOn(find.text(l('Orbital data', '轨道数据')));
    check(find.byType(ImportScreen).evaluate().isNotEmpty, 'F12 Orbital data row opens the import screen');
    nav.pop();
    await settle(t, 800);

    // Language: switch to the other language and back.
    await tapOn(find.text(l('Language', '语言')));
    await tapOn(find.text(AppLanguage.label(otherLang)), 2500);
    final otherHome = lo('Coming up', '接下来');
    final switched = find.text(otherHome).evaluate().isNotEmpty || find.text(lo('Settings', '设置')).evaluate().isNotEmpty;
    check(switched, 'F12 language switch applies at once (now showing "$otherHome" or the settings title)');
    await shot('language-switched');
    note('after the language switch the app shows ${find.byType(SettingsScreen).evaluate().isEmpty ? 'the home screen (the navigation stack resets)' : 'settings'}');
    if (find.byType(SettingsScreen).evaluate().isEmpty) await tapOn(find.byIcon(Icons.settings_outlined).first);
    await tapOn(find.text(lo('Language', '语言')));
    await tapOn(find.text(AppLanguage.label(lang)), 2500);
    check(AppLanguage.override.value == lang, 'F12 language switched back to $lang');
    final nav2 = t.state<NavigatorState>(find.byType(Navigator).first);
    nav2.popUntil((r) => r.isFirst);
    await settle(t);

    // ===== F13 Pro =====
    await store.unlockPro(); // what PurchaseService's onUnlocked does after a StoreKit purchase or restore
    await waitFor(t, () => !store.searching, seconds: 90);
    await settle(t);
    check(store.passes.any((p) => p.satId == '99999'), 'F13 with Pro the imported TEST TWIN enters the forecast');
    final twins = store.passes.where((p) => p.satId == '99999').toList();
    var twinOk = twins.isNotEmpty;
    for (final p in twins) {
      final iss = store.passes.where((q) => q.satId == '25544' && (q.start.difference(p.start).inMilliseconds).abs() < 1000);
      if (iss.isEmpty) twinOk = false;
    }
    check(twinOk, 'F13 TEST TWIN (ISS elements, new number) predicts exactly the ISS passes (${twins.length})');
    await tapOn(find.text(l('Targets', '目标')));
    final restCount = store.catalog.where((e) => !e.featured).length;
    check(find.text(l('$restCount bright objects, all tracked', '$restCount 个亮目标，全部在追踪', zht: '$restCount 個亮目標，全部追蹤中', ja: '明るい $restCount 対象をすべて追跡中', de: '$restCount helle Objekte, alle verfolgt')).evaluate().isNotEmpty, 'F9/F13 Pro tracks the full catalogue ($restCount more)');
    await shot('targets-pro');
    nav2.popUntil((r) => r.isFirst);
    await settle(t);
    // The Pro list is long and the header is built only near the top.
    toTop();
    await settle(t);
    final settingsButton = find.byIcon(Icons.settings_outlined).hitTestable();
    expect(settingsButton, findsOneWidget);
    await t.tap(settingsButton);
    await settle(t);
    expect(find.byType(SettingsScreen), findsOneWidget);
    check(find.text(l('Unlocked', '已解锁')).evaluate().isNotEmpty, 'F13 settings shows Pro unlocked');
    await tapOn(find.text(l('Forecast window', '预报范围')));
    await tapOn(find.text(l('10 days', '10 天', zht: '10 天', ja: '10 日', de: '10 Tage')), 1500);
    check(store.windowDays == 10, 'F13 Pro can pick a 10-day window');
    await tapOn(find.byType(Switch), 1000);
    check(store.includeDarkPasses, 'F13 Pro can include passes you can\'t see');
    await shot('settings-pro');
    nav2.popUntil((r) => r.isFirst);
    await waitFor(t, () => !store.searching, seconds: 240);
    await settle(t, 1500);
    final pp = store.passes;
    check(pp.any((p) => !p.visible), 'F13 dark/daylight passes are listed (${pp.where((p) => !p.visible).length} of ${pp.length})');
    check(pp.any((p) => p.peakElevation < 10), 'F13 passes down to 5° are listed (${pp.where((p) => p.peakElevation < 10).length} below 10°)');
    final farthest = pp.isEmpty ? DateTime.now() : pp.last.start;
    check(store.passesTruncated || farthest.isAfter(DateTime.now().add(const Duration(days: 5))), 'F13 the 10-day window reaches ${farthest.toUtc()}${store.passesTruncated ? ' (list capped)' : ''}');
    if (store.passesTruncated) {
      final capped = find.textContaining(l('The list is capped at ${pp.length} entries', '列表已满 ${pp.length} 条', zht: '清單已滿 ${pp.length} 筆', ja: '一覧は ${pp.length} 件まで', de: 'Die Liste ist auf ${pp.length} Einträge begrenzt'));
      await reveal(capped, maxScrolls: 260);
      check(capped.evaluate().isNotEmpty, 'F13 a capped list says where it stops');
      await shot('pro-capped-list');
      toTop();
      await settle(t, 600);
    }
    await shot('home-pro');

    // Deterministic engine comparison, all passes (lit or not), fixed window.
    {
      final ids = ['25544', '48274', '20580'];
      final entries = store.catalog.where((e) => ids.contains(e.id)).toList();
      final satMap = {for (final e in entries) e.id: Sgp4Satellite(e.tle)};
      final start = DateTime.utc(2026, 12, 9);
      final appP = searchPasses(entries, PassQuery(site: const ObserverSite(latitude: 38.7223, longitude: -9.1393, altitudeKm: 0), startUtc: start, window: const Duration(days: 3), minElevationDeg: 10, visibleOnly: false, maxResults: 500));
      final s0 = jdOf(start), s1 = s0 + 3;
      final refAll = <RefPass>[];
      for (final e in entries) {
        refAll.addAll(refPasses(satMap[e.id]!, e.id, site, s0 - 0.02, s1 + 0.02, 10));
      }
      final before = failures.length;
      matched = 0;
      worstRiseEl = 0;
      worstPeak = 0;
      worstAz = 0;
      for (final p in appP) {
        comparePass(p, refAll, satMap, 'F4-fixed', winS: s0, winE: s1);
      }
      var miss = 0, exp = 0;
      for (final rp in refAll) {
        if (rp.maxEl < 11 || rp.riseJd < s0 + 0.01 || rp.setJd > s1 - 0.01) continue;
        exp++;
        if (!appP.any((p) => p.satId == rp.id && (p.peak.toUtc().difference(rp.peak).inSeconds).abs() < 180)) {
          miss++;
          check(false, 'F4-fixed pass missing from the app: ${rp.id} ${rp.rise.toIso8601String()} peak ${rp.maxEl.toStringAsFixed(1)}°');
        }
      }
      final spurious = appP.where((p) => !refAll.any((rp) => rp.id == p.satId && rp.maxEl >= 9.0 && (p.peak.toUtc().difference(rp.peak).inSeconds).abs() < 180)).length;
      check(failures.length == before && spurious == 0,
          'F4-fixed ISS/CSS/HST from 2026-12-09, 3 days, all passes ≥10°: app ${appP.length}, independent ${refAll.length}, $matched matched, $exp expected, $miss missing, $spurious spurious; worst rise/set el ${worstRiseEl.toStringAsFixed(2)}°, peak ${worstPeak.toStringAsFixed(3)}°, az ${worstAz.toStringAsFixed(3)}°');
      final issPasses = appP.where((p) => p.satId == '25544').take(6).map((p) => '${p.start.toUtc().toIso8601String().substring(5, 19)} ${p.peakElevation.toStringAsFixed(1)}° ${p.visibility.name}').join('; ');
      note('ISS from Lisbon (app): $issPasses');
    }

    // ===== F10 clear imported data =====
    await tapOn(find.text(l('Targets', '目标')));
    await tapOn(find.text(l('Update data', '更新数据')));
    await tapOn(find.text(l('Clear imported data and use the bundled snapshot', '清除导入的数据，回到内置快照')));
    await tapOn(find.text(l('Clear', '清除')), 2000);
    check(store.importedTleText.isEmpty && !store.catalog.any((e) => e.id == '99999'), 'F10 clearing imported data returns to the bundled snapshot');
    check(find.text(l('Imported data cleared.', '已清除导入的数据。')).evaluate().isNotEmpty, 'F10 clearing says so');
    await shot('import-cleared');
    nav2.popUntil((r) => r.isFirst);
    await waitFor(t, () => !store.searching, seconds: 240);
    await settle(t);

    // ===== F5 user-driven refresh before the synthetic lifecycle =====
    final pulledBefore = store.lastSearchAt!;
    toTop();
    await settle(t, 300);
    final forecast = find.descendant(
      of: find.byType(RefreshIndicator),
      matching: find.byType(Scrollable),
    ).first;
    final forecastList = t.getRect(forecast);
    final drag = await t.startGesture(Offset(forecastList.center.dx, forecastList.top + 110));
    for (var tick = 0; tick < 16; tick++) {
      await drag.moveBy(Offset(0, forecastList.height / 26));
      await t.pump(const Duration(milliseconds: 40));
    }
    final showsPullIndicator = find.byType(RefreshProgressIndicator).evaluate().isNotEmpty;
    await drag.up();
    check(showsPullIndicator, 'F5 dragging the forecast shows the refresh indicator');
    await settle(t, 800);
    await waitFor(t, () => store.lastSearchAt!.isAfter(pulledBefore) && !store.searching, seconds: 240);
    check(store.lastSearchAt!.isAfter(pulledBefore), 'F5 pull to refresh recomputes the forecast');

    // ===== F15 persistence + foreground refresh =====
    await settle(t, 1500);
    final again = OrbitStore();
    await again.load();
    final s2 = again.site;
    check(again.pro && s2 != null && s2.latitude == 38.7223 && s2.longitude == -9.1393 && s2.magneticDeclinationDeg == -1.5 && again.windowDays == 10 && again.includeDarkPasses && again.importedTleText.isEmpty,
        'F15 a fresh start reads back Pro, the site, the window, dark passes and the cleared import');
    store.lastSearchAt = DateTime.now().subtract(const Duration(hours: 2));
    final staleMark = store.lastSearchAt!;
    for (final s in ['AppLifecycleState.inactive', 'AppLifecycleState.hidden', 'AppLifecycleState.paused', 'AppLifecycleState.hidden', 'AppLifecycleState.inactive', 'AppLifecycleState.resumed']) {
      // No pump in between: frames are disabled while paused.
      await mm.handlePlatformMessage('flutter/lifecycle', const StringCodec().encodeMessage(s), (_) {});
    }
    await waitFor(t, () => store.lastSearchAt != null && store.lastSearchAt!.isAfter(staleMark.add(const Duration(minutes: 30))) && !store.searching, seconds: 240);
    check(store.lastSearchAt!.isAfter(staleMark.add(const Duration(minutes: 30))), 'F15 returning to the foreground recomputes a stale forecast');
    await settle(t, 1000);
    await shot('final-home');

    debugPrint('E2E SUMMARY: ${failures.isEmpty ? 'ALL PASS' : '${failures.length} FAIL'} (lang $lang)');
    for (final f in failures) {
      debugPrint('E2E FAIL: $f');
    }
    expect(failures, isEmpty);
  });
}
