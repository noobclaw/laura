import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autosnore/tool/app_theme.dart';
import 'package:autosnore/tool/models.dart';
import 'package:autosnore/tool/store.dart';
import 'package:autosnore/tool/ui/home_screen.dart';
import 'package:autosnore/tool/ui/report_screen.dart';
import 'package:autosnore/tool/ui/settings_screen.dart';
import 'package:autosnore/tool/ui/trends_screen.dart';

/// Renders the redesigned screens with a store already "loaded" (no plugin
/// round-trip) on a phone-size view, light and dark.
void main() {
  SleepSession night(int day, {int events = 40}) {
    final start = DateTime(2026, 12, day, 23, 8).millisecondsSinceEpoch;
    return SleepSession(
      id: 'night-$day',
      startMs: start,
      endMs: start + (7 * 60 + 24) * 60000,
      events: [
        for (int i = 0; i < events; i++)
          SnoreEvent(startMs: start + i * 600000, durationMs: 40000, peakDb: -40 + (i % 7) * 3.0, avgDb: -44),
      ],
    );
  }

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(1320, 2868);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Widget app(Widget home, {Brightness b = Brightness.light}) => MaterialApp(theme: buildAppTheme(b), home: home);

  for (final b in Brightness.values) {
    testWidgets('home shows last night and recent nights ($b)', (tester) async {
      phone(tester);
      final store = AutoSnoreStore()..loaded = true;
      store.sessions.addAll([night(7), night(6), night(5)]);
      await tester.pumpWidget(app(HomeScreen(store: store), b: b));
      await tester.pump();
      expect(find.text('Last night’s pattern.'), findsOneWidget);
      expect(find.text('Start night recording'), findsOneWidget);
      expect(find.text('7–8 December'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('first-run home has no report card', (tester) async {
    phone(tester);
    final store = AutoSnoreStore()..loaded = true;
    await tester.pumpWidget(app(HomeScreen(store: store)));
    await tester.pump();
    expect(find.text('Your first night starts here.'), findsOneWidget);
    expect(find.text('Open report'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('report states score, events and loudest moment', (tester) async {
    phone(tester);
    final store = AutoSnoreStore()..loaded = true;
    final s = night(7);
    store.sessions.add(s);
    await tester.pumpWidget(app(ReportScreen(session: s, store: store)));
    await tester.pump();
    expect(find.text('Morning report'), findsOneWidget);
    expect(find.text('Snore events / index'), findsOneWidget);
    expect(find.text('${s.score}'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trends and settings build', (tester) async {
    phone(tester);
    final store = AutoSnoreStore()..loaded = true..pro = true;
    store.sessions.addAll([night(7), night(6), night(5), night(4)]);
    await tester.pumpWidget(app(TrendsScreen(store: store, now: DateTime(2026, 12, 8, 9))));
    await tester.pump();
    expect(find.text('Your week'), findsOneWidget);
    expect(find.text('Nights recorded'), findsOneWidget);
    await tester.pumpWidget(app(SettingsScreen(store: store)));
    await tester.pump();
    expect(find.text('Sensitivity'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
