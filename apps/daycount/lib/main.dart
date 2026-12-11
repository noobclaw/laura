import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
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
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final store = tool.store;
  // The saved language must be known before the first frame.
  await AppLanguage.load();
  // Date names and patterns for every language the app speaks.
  await initializeDateFormatting();

  void startPurchases() {
    if (!store.loaded) return;
    store.removeListener(startPurchases);
    PurchaseService.instance.init(
      onUnlocked: () => tool.store.unlockPro(),
      isPro: () => tool.store.pro,
    );
  }

  // Read the saved entitlement before Android's first silent reconciliation.
  store.addListener(startPurchases);
  startPurchases();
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
        supportedLocales: AppLanguage.supportedLocales,
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
        // Purchase results surface as snackbars on whatever screen is open.
        builder: (ctx, child) {
          final brightness = Theme.of(ctx).brightness;
          final icons = brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarBrightness: brightness,
              statusBarIconBrightness: icons,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarIconBrightness: icons,
              systemNavigationBarContrastEnforced: false,
            ),
            child: PurchaseNotices(child: _SaveErrorNotices(child: child)),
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
          zht: '剛才的修改沒能儲存（$err）。請檢查手機剩餘空間後再改一次。',
          ja: '直前の変更を保存できませんでした（$err）。空き容量を確認してから、もう一度変更してください。',
          ko: '방금 변경한 내용을 저장하지 못했습니다($err). 저장 공간을 확인한 뒤 다시 변경해 주세요.',
          de: 'Deine letzte Änderung konnte nicht gespeichert werden ($err). Prüfe den freien Speicher und ändere es erneut.',
          fr: 'Votre dernière modification n’a pas pu être enregistrée ($err). Vérifiez l’espace libre, puis recommencez.',
          es: 'No se pudo guardar tu último cambio ($err). Revisa el espacio libre y vuelve a hacerlo.',
          pt: 'Não foi possível salvar sua última alteração ($err). Verifique o espaço livre e faça de novo.',
          it: 'Impossibile salvare l’ultima modifica ($err). Controlla lo spazio libero e riprova.',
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
