// Store / design-check screenshots (scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml): home, settings, paywall.
import 'package:astropile/core/l10n.dart';
import 'package:astropile/main.dart' as app;
import 'package:astropile/tool/pro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store shots', (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    await binding.takeScreenshot('01-home');
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await t.tap(find.byIcon(Icons.more_horiz).first);
    await settle(t);
    await binding.takeScreenshot('06-settings');
    nav.push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
    await settle(t);
    await binding.takeScreenshot('07-paywall');
  });
}
