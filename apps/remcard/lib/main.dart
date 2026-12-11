import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/branding.dart';
import 'core/l10n.dart';
import 'core/purchase.dart';
import 'tool/app_theme.dart';
import 'tool/remcard_tool.dart';

/// The one line a generated app changes to plug in its tool.
final RemcardTool tool = RemcardTool();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Every screen is a fixed portrait column (paywall, empty state, session
  // summary); landscape just clips the buttons off the bottom.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  // Real IAP: a purchase or restore of `pro_unlock` flips the persisted Pro
  // flag. Safe on devices without a store — the service degrades silently.
  PurchaseService.instance.init(
    onUnlocked: () => tool.store.unlockPro(),
    isPro: () => tool.store.pro,
  );
  // The saved language must be known before the first frame.
  await AppLanguage.load();
  runApp(const RemcardApp());
}

class RemcardApp extends StatelessWidget {
  const RemcardApp({super.key});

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
        // Follows the in-app choice, else the system language mapped onto
        // one of the ten (zh_TW without a script subtag → zh-Hant).
        localeResolutionCallback: (_, _) => AppLanguage.resolvedLocale,
        theme: buildRemcardTheme(Brightness.light),
        darkTheme: buildRemcardTheme(Brightness.dark),
        // Purchase results surface as snackbars on whatever screen is open.
        builder: (ctx, child) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final overlay = SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
            systemNavigationBarContrastEnforced: false,
          );
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlay,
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

  // The redesigned home is the tool itself: no title bar, no gear.
  @override
  Widget build(BuildContext context) => tool.buildHome(context);
}
