import 'package:astropile/core/l10n.dart';
import 'package:astropile/tool/app_theme.dart';
import 'package:astropile/tool/store.dart';
import 'package:astropile/tool/ui/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('settings lays out at 360w in Chinese', (tester) async {
    AppLanguage.override.value = 'zh';
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(Brightness.light),
      home: SettingsScreen(store: AstroStore()..loaded = true),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('AstroPile Pro'), findsOneWidget);
    AppLanguage.override.value = null;
  });
}
