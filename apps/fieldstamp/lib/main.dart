import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/branding.dart';
import 'core/l10n.dart';
import 'core/purchase.dart';
import 'tool/app_theme.dart';
import 'tool/fieldstamp_tool.dart';

/// The one line a generated app changes to plug in its tool. Typed as the
/// concrete tool (not `ToolModule`) so the purchase wiring can reach its store.
final FieldStampTool tool = FieldStampTool();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // The camera screen hard-codes a portrait preview and the info band /
  // shutter bar stack; landscape squeezes the viewfinder to nothing.
  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  // Real IAP: a purchase or restore of `pro_unlock` flips the persisted Pro
  // flag. Safe on devices without a store — the service degrades silently.
  unawaited(PurchaseService.instance.init(
    onUnlocked: () => tool.store.unlockPro(),
    isPro: () => tool.store.pro,
  ));
  // The saved language must be known before the first frame.
  await AppLanguage.load();
  runApp(const FieldStampApp());
}

class FieldStampApp extends StatelessWidget {
  const FieldStampApp({super.key});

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
        // System widgets (date/time pickers, tooltips…) follow the device
        // language; our own strings do too via core/l10n.dart `tr()`.
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: AppLanguage.supportedLocales,
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
        // Purchase results surface as snackbars on whatever screen is open.
        builder: (context, child) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          final iconBrightness = dark ? Brightness.light : Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: iconBrightness,
              statusBarBrightness: dark ? Brightness.dark : Brightness.light,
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

  @override
  Widget build(BuildContext context) => tool.buildHome(context);
}
