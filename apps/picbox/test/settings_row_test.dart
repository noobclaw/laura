import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picbox/core/l10n.dart';
import 'package:picbox/tool/app_theme.dart';
import 'package:picbox/tool/store.dart';
import 'package:picbox/tool/ui/settings_screen.dart';

void main() {
  testWidgets('settings lays out at 360w in Chinese', (tester) async {
    AppLanguage.override.value = 'zh';
    addTearDown(() => AppLanguage.override.value = null);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final store = PicboxStore()..loaded = true;
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(Brightness.light), home: SettingsScreen(store: store)));
    await tester.pump();
    expect(find.text('PicWorks Pro'), findsOneWidget);
    expect(find.text('清理临时文件'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
