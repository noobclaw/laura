import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/branding.dart';
import 'core/l10n.dart';
import 'core/purchase.dart';
import 'tool/app_theme.dart';
import 'tool/astropile_tool.dart';

/// The one line a generated app changes to plug in its tool. Typed as the
/// concrete tool (not `ToolModule`) so the purchase wiring can reach its store.
final AstropileTool tool = AstropileTool();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Every screen stacks a wide preview over controls; landscape leaves no
  // room for the picture. Portrait only, both platforms (also declared in
  // AndroidManifest / Info.plist).
  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  // Settings > Open-source credits opens the system licence page, which only
  // knows about packages. The projects the algorithms follow go there too.
  LicenseRegistry.addLicense(_referenceCredits);
  // Saved language and the Pro flag must be known before the first frame.
  await AppLanguage.load();
  await tool.store.load();
  // Real IAP: a purchase or restore of the Pro product flips the persisted
  // flag. Safe on devices without a store — the service degrades silently.
  PurchaseService.instance.init(
    onUnlocked: () => tool.store.unlockPro(),
    isPro: () => tool.store.pro,
  );
  runApp(const AstroPileApp());
}

class AstroPileApp extends StatelessWidget {
  const AstroPileApp({super.key});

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
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: AppLanguage.supportedLocales,
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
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

  // HomeScreen brings its own top bar and settings entry.
  @override
  Widget build(BuildContext context) => tool.buildHome(context);
}

/// Attribution for the reference projects (no code of theirs is bundled; the
/// algorithms are re-implemented in Dart — see REFERENCE.md).
Stream<LicenseEntry> _referenceCredits() async* {
  const note = 'AstroPile follows its published method in an independent Dart implementation and copies none of its code.';
  yield const LicenseEntryWithLineBreaks(['astroalign'], 'MIT License. Copyright (c) 2016 Martin Beroiz.\n\nStar-field registration (asterism matching with RANSAC). $note');
  yield const LicenseEntryWithLineBreaks(['OpenSkyStacker'], 'MIT License. Copyright (c) 2017 Benjamin Schubert.\n\nFrame stacking. $note');
  yield const LicenseEntryWithLineBreaks(['astra_lite'], 'MIT License. Copyright (c) 2023 Denis Artyomov.\n\nStar sharpness (FWHM / ovality) check. $note');
  yield const LicenseEntryWithLineBreaks(['DeepSkyStacker'], 'BSD 3-Clause License. Copyright (c) 2006-2019 LucCoiffier; (c) 2018-2025 David C. Partridge and others.\n\nKappa-sigma clipping and dark/flat calibration. $note');
}
