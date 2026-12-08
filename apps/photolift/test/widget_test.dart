import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photolift/core/l10n.dart';
import 'package:photolift/main.dart';
import 'package:photolift/tool/app_theme.dart';
import 'package:photolift/tool/home_screen.dart';
import 'package:photolift/tool/job_runner.dart';
import 'package:photolift/tool/lift_screen.dart';
import 'package:photolift/tool/media.dart';
import 'package:photolift/tool/pro.dart';
import 'package:photolift/tool/store.dart';
import 'package:photolift/tool/ui/settings_screen.dart';

void main() {
  void english(WidgetTester t) {
    final prev = AppLanguage.override.value;
    AppLanguage.override.value = 'en';
    addTearDown(() => AppLanguage.override.value = prev);
  }

  testWidgets('shell boots and shows the home with its one action', (tester) async {
    english(tester);
    // A path_provider mock that throws makes load() fail fast inside the fake
    // zone, so `loaded` flips and the home renders.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => throw PlatformException(code: 'unavailable_in_test'),
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), null));

    await tester.pumpWidget(const ShellApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Restore a photo.'), findsOneWidget);
    expect(find.text('Choose a photo'), findsOneWidget);
    expect(find.text('Nothing restored yet'), findsOneWidget);
  });

  testWidgets('leaving the configure page without starting disposes cleanly', (tester) async {
    english(tester);
    final store = PhotoLiftStore();
    final runner = LiftJobRunner(store);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(Brightness.light),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => LiftScreen(
                photo: const PickedPhoto(path: 'missing.jpg', width: 800, height: 600),
                store: store,
                runner: runner,
              ),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(LiftScreen), findsOneWidget);
    expect(find.text('Restore photo'), findsOneWidget);
    expect(find.text('2× · 1600 × 1200', skipOffstage: false), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.byType(LiftScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final b in Brightness.values) {
    testWidgets('home lays out at 360x640 with 1.3x text ($b)', (tester) async {
      english(tester);
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = PhotoLiftStore()..loaded = true;
      final runner = LiftJobRunner(store);
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(b),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 640), textScaler: TextScaler.linear(1.3)),
          child: HomeScreen(store: store, runner: runner),
        ),
      ));
      await tester.pump();
      expect(find.text('Choose a photo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('settings and paywall build', (tester) async {
    english(tester);
    tester.view.physicalSize = const Size(1320, 2868);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final store = PhotoLiftStore()..loaded = true;
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(Brightness.light), home: SettingsScreen(store: store)));
    await tester.pump();
    expect(find.text('PixelLift Pro'), findsOneWidget);
    expect(find.text('Default denoise'), findsOneWidget);
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(Brightness.light), home: PaywallScreen(store: store)));
    await tester.pump();
    expect(find.text('Unlock Pro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
