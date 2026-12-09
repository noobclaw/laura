import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/branding.dart';
import 'core/json_file_store.dart';
import 'core/l10n.dart';
import 'core/purchase.dart';
import 'tool/app_theme.dart';
import 'tool/daycount_tool.dart';

/// The one line a generated app changes to plug in its tool. Typed as the
/// concrete tool (not `ToolModule`) so the purchase wiring can reach its store.
final DaycountTool tool = DaycountTool();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Real IAP: a purchase or restore of `pro_unlock` flips the persisted Pro
  // flag. Safe on devices without a store — the service degrades silently.
  PurchaseService.instance.init(onUnlocked: () => tool.store.unlockPro());
  // The saved language must be known before the first frame.
  await AppLanguage.load();
  runApp(const DaycountApp());
}

class DaycountApp extends StatelessWidget {
  const DaycountApp({super.key});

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
        builder: (_, child) => PurchaseNotices(child: _SaveErrorNotices(child: child)),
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

/// Says so when a save did not reach the disk (see JsonFileStore.writeError).
class _SaveErrorNotices extends StatefulWidget {
  const _SaveErrorNotices({this.child});
  final Widget? child;

  @override
  State<_SaveErrorNotices> createState() => _SaveErrorNoticesState();
}

class _SaveErrorNoticesState extends State<_SaveErrorNotices> {
  void _show() {
    final err = JsonFileStore.writeError.value;
    if (err == null || !mounted) return;
    JsonFileStore.writeError.value = null;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 10),
        content: Text(tr(
          zh: '没能保存刚才的改动（$err）。请检查手机剩余空间后再改一次。',
          en: 'Your last change could not be saved ($err). Check free space on the phone, then make the change again.',
        )),
      ));
  }

  @override
  void initState() {
    super.initState();
    JsonFileStore.writeError.addListener(_show);
  }

  @override
  void dispose() {
    JsonFileStore.writeError.removeListener(_show);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child ?? const SizedBox.shrink();
}
