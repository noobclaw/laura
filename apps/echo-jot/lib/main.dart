import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/branding.dart';
import 'core/l10n.dart';
import 'core/purchase.dart';
import 'tool/app_theme.dart';
import 'tool/dictation_engine.dart';
import 'tool/dictation_language.dart';
import 'tool/echo_jot_tool.dart';

/// The one line a generated app changes to plug in its tool.
final EchoJotTool tool = EchoJotTool();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // The dictation panel is a tall fixed stack; portrait is also how anyone
  // actually talks to their phone. Locking it avoids a cramped landscape layout.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  // Notes (and the persisted Pro flag) are loaded before the first frame so the
  // home screen never flashes an empty timeline. A failure here must never mean
  // a blank app: open() falls back to a volatile store and reports the problem.
  await tool.open();
  // Load the saved language before any purchase notices can arrive.
  await AppLanguage.load();
  unawaited(PurchaseService.instance.init(
    onUnlocked: () => tool.storeOrNull?.unlockPro(),
    isPro: () => tool.storeOrNull?.pro ?? false,
  ));
  // Date names and patterns for every language the app speaks.
  await initializeDateFormatting();
  await DictationLanguage.load();
  await DictationEnginePref.load();
  runApp(const EchoJotApp());
}

class EchoJotApp extends StatelessWidget {
  const EchoJotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: AppLanguage.override,
      // A new key per language rebuilds the whole tree so every tr()
      // string and Material widget switches at once.
      builder: (context, code, _) => MaterialApp(
        key: ValueKey('lang-$code'),
        locale: AppLanguage.locale,
        title: Branding.appName,
        debugShowCheckedModeBanner: false,
        // System widgets (pickers, tooltips…) follow the device language; our own
        // strings do too via core/l10n.dart `tr()`. Only zh/en are declared —
        // every string in this app exists in exactly those two.
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: AppLanguage.supportedLocales,
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
        // Purchase results surface as snackbars on whatever screen is open.
        builder: (context, child) {
          final brightness = Theme.of(context).brightness;
          final iconBrightness = brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarBrightness: brightness,
              statusBarIconBrightness: iconBrightness,
              systemStatusBarContrastEnforced: false,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarIconBrightness: iconBrightness,
              systemNavigationBarContrastEnforced: false,
            ),
            child: PurchaseNotices(child: child),
          );
        },
        home: const _HomeScaffold(),
      ),
    );
  }
}

class _HomeScaffold extends StatelessWidget {
  const _HomeScaffold();

  // Purchase results ("Pro unlocked", "store unavailable") surface app-wide
  // through MaterialApp.builder's PurchaseNotices.
  @override
  Widget build(BuildContext context) => tool.buildHome(context);
}
