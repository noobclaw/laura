import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/branding.dart';
import 'core/json_file_store.dart';
import 'core/l10n.dart';
import 'core/purchase.dart';
import 'tool/app_theme.dart';
import 'tool/autosnore_tool.dart';

/// The one line a generated app changes to plug in its tool.
final AutoSnoreTool tool = AutoSnoreTool();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The bundled Lexend face is SIL OFL 1.1: list it with the other licences.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Lexend (font)'], await rootBundle.loadString('fonts/OFL.txt'));
  });
  // Recording / report screens are fixed portrait columns with Spacers;
  // landscape overflows them.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  // Real IAP: a purchase or restore of `pro_unlock` flips the persisted Pro
  // flag. Safe on devices without a store — the service degrades silently.
  PurchaseService.instance.init(onUnlocked: () => tool.store.unlockPro());
  // The saved language must be known before the first frame.
  await AppLanguage.load();
  runApp(const AutoSnoreApp());
}

class AutoSnoreApp extends StatelessWidget {
  const AutoSnoreApp({super.key});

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
        supportedLocales: const [Locale('en'), Locale('zh')],
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
        // Purchase results surface as snackbars on whatever screen is open.
        // So do failed saves (disk full): never silent.
        builder: (_, child) => PurchaseNotices(child: SaveFailureNotices(child: child)),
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

/// Tells the user when a save did not reach the disk (storage full, file
/// locked). Mounted once above every route, like [PurchaseNotices].
class SaveFailureNotices extends StatefulWidget {
  const SaveFailureNotices({super.key, this.child});
  final Widget? child;

  @override
  State<SaveFailureNotices> createState() => _SaveFailureNoticesState();
}

class _SaveFailureNoticesState extends State<SaveFailureNotices> {
  void _show() {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 10),
        content: Text(tr(
          zh: '无法保存到这台手机(存储空间可能已满)。请清理一些空间,否则新的记录可能会丢失。',
          en: 'Could not save to this phone (storage may be full). Free up some space, or new nights may be lost.',
        )),
      ));
  }

  @override
  void initState() {
    super.initState();
    JsonFileStore.writeFailures.addListener(_show);
  }

  @override
  void dispose() {
    JsonFileStore.writeFailures.removeListener(_show);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child ?? const SizedBox.shrink();
}
