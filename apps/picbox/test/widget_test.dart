import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picbox/core/l10n.dart';
import 'package:picbox/tool/app_theme.dart';
import 'package:picbox/tool/picbox_tool.dart';
import 'package:picbox/tool/pro.dart';
import 'package:picbox/tool/store.dart';
import 'package:picbox/tool/ui/compress_screen.dart';

void main() {
  setUp(() => AppLanguage.override.value = 'en');
  tearDown(() => AppLanguage.override.value = null);

  for (final b in Brightness.values) {
    testWidgets('home shows the six-tool grid ($b)', (tester) async {
      tester.view.physicalSize = const Size(1320, 2868);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final tool = PicboxTool();
      tool.store.loaded = true;
      await tester.pumpWidget(MaterialApp(theme: buildAppTheme(b), home: Builder(builder: tool.buildHome)));
      await tester.pump();
      expect(find.text('What do these photos need?'), findsOneWidget);
      for (final t in ['Compress to size', 'Resize & convert', 'HEIC to JPG', 'Crop & rotate', 'Remove EXIF / GPS', 'Watermark']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('Pick photos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('home shows the last batch from real sizes', (tester) async {
    tester.view.physicalSize = const Size(1320, 2868);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final tool = PicboxTool();
    tool.store
      ..loaded = true
      ..lastBatch.addAll([(8000000, 2000000), (9000000, 2000000)]);
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(Brightness.light), home: Builder(builder: tool.buildHome)));
    await tester.pump();
    expect(find.text('Last batch'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tool screen and the paywall build at 360 px', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = PicboxStore()..loaded = true;
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(Brightness.light), home: CompressScreen(store: store)));
    await tester.pump();
    expect(find.text('Compress to size'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(Brightness.light), home: const PaywallScreen()));
    await tester.pump();
    expect(find.text('Unlock Pro', skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
