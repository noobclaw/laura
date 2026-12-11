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
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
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
  PurchaseService.instance.init(
    onUnlocked: () => tool.store.unlockPro(),
    isPro: () => tool.store.pro,
  );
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
        supportedLocales: AppLanguage.supportedLocales,
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
        // Purchase results surface as snackbars on whatever screen is open.
        // So do failed saves (disk full): never silent.
        builder: (context, child) {
          final brightness = Theme.of(context).brightness;
          final icons = brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarBrightness: brightness,
              statusBarIconBrightness: icons,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarContrastEnforced: false,
              systemNavigationBarIconBrightness: icons,
            ),
            child: PurchaseNotices(child: SaveFailureNotices(child: child)),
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
          zht: '無法儲存到這支手機（儲存空間可能已滿）。請清出一些空間，否則新的記錄可能會遺失。',
          ja: 'この端末に保存できませんでした（空き容量が不足している可能性があります）。空き容量を確保しないと、新しい記録が失われることがあります。',
          ko: '이 휴대폰에 저장하지 못했습니다(저장 공간이 부족할 수 있습니다). 공간을 확보하지 않으면 새 기록이 사라질 수 있습니다.',
          de: 'Konnte nicht auf diesem Telefon speichern (Speicher evtl. voll). Gib Speicher frei, sonst können neue Nächte verloren gehen.',
          fr: 'Impossible d’enregistrer sur ce téléphone (stockage peut-être plein). Libérez de l’espace, sinon les nouvelles nuits risquent d’être perdues.',
          es: 'No se pudo guardar en este teléfono (puede que el almacenamiento esté lleno). Libera espacio o podrías perder las próximas noches.',
          pt: 'Não foi possível salvar neste celular (o armazenamento pode estar cheio). Libere espaço ou as próximas noites podem se perder.',
          it: 'Impossibile salvare su questo telefono (la memoria potrebbe essere piena). Libera spazio o le prossime notti potrebbero andare perse.',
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
