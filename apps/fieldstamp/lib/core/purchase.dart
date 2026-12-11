import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'l10n.dart';

const String kProProductId = 'com.noobclaw.fieldstamp.pro_unlock';

abstract interface class PurchaseBackend {
  Stream<List<PurchaseDetails>> get purchaseStream;
  Future<bool> isAvailable();
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers);
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam});
  Future<void> restorePurchases();
  Future<void> completePurchase(PurchaseDetails purchase);
}

class _StorePurchaseBackend implements PurchaseBackend {
  InAppPurchase get _store => InAppPurchase.instance;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _store.purchaseStream;

  @override
  Future<bool> isAvailable() => _store.isAvailable();

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) =>
      _store.queryProductDetails(identifiers);

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) =>
      _store.buyNonConsumable(purchaseParam: purchaseParam);

  @override
  Future<void> restorePurchases() => _store.restorePurchases();

  @override
  Future<void> completePurchase(PurchaseDetails purchase) =>
      _store.completePurchase(purchase);
}

class PurchaseService with WidgetsBindingObserver {
  PurchaseService._();
  static final PurchaseService instance = PurchaseService._();

  final notice = ValueNotifier<String?>(null);
  final price = ValueNotifier<String?>(null);
  final unlocked = ValueNotifier<int>(0);
  final buying = ValueNotifier<bool>(false);
  final restoring = ValueNotifier<bool>(false);

  static const _defaultRetryDelays = [2, 5, 10];
  static const _defaultSettleDelay = Duration(seconds: 5);
  static const _defaultRestoreTimeout = Duration(seconds: 20);
  static const _syncInterval = Duration(seconds: 10);

  final _defaultBackend = _StorePurchaseBackend();
  @visibleForTesting
  PurchaseBackend? backendOverride;
  @visibleForTesting
  List<int> retryDelaysSeconds = _defaultRetryDelays;
  @visibleForTesting
  Duration restoreSettleDelay = _defaultSettleDelay;
  @visibleForTesting
  Duration restoreTimeout = _defaultRestoreTimeout;

  PurchaseBackend get _backend => backendOverride ?? _defaultBackend;
  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;
  bool get _isApple =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  bool get _restoring => restoring.value;

  VoidCallback? _onUnlocked;
  bool Function()? _isPro;
  WidgetsBinding? _binding;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  Future<bool>? _availabilityCheck;
  Timer? _priceRetry;
  DateTime? _lastPriceAttempt;
  DateTime? _lastSilentSync;
  Future<void>? _silentSync;
  bool get _silentSyncing => _silentSync != null;
  bool _available = false;
  bool _inited = false;
  bool _priceLoading = false;
  bool _hasPendingPurchase = false;
  bool _restoreDelivered = false;
  bool _restoreSawPending = false;
  int _generation = 0;
  int _purchaseUpdates = 0;

  String get _unavailableMsg => _isApple
      ? tr(
          zh: '应用商店不可用(请确认已登录 App Store)',
          en: 'Store unavailable (make sure you are signed in to the App Store)',
          zht: 'App Store 無法使用（請確認已登入 App Store）',
          ja: 'ストアを利用できません（App Store にサインインしているか確認してください）',
          ko: '스토어를 사용할 수 없습니다(App Store에 로그인했는지 확인하세요)',
          de: 'Store nicht verfügbar (bitte im App Store anmelden)',
          fr: 'Store indisponible (connectez-vous à l’App Store)',
          es: 'Tienda no disponible (inicia sesión en el App Store)',
          pt: 'Loja indisponível (entre na App Store)',
          it: 'Store non disponibile (accedi all’App Store)',
        )
      : tr(
          zh: '应用商店不可用(需要从 Google Play 安装并登录)',
          en: 'Store unavailable (install via Google Play and sign in)',
          zht: '商店無法使用（需要從 Google Play 安裝並登入）',
          ja: 'ストアを利用できません（Google Play からインストールしてサインインしてください）',
          ko: '스토어를 사용할 수 없습니다(Google Play에서 설치하고 로그인하세요)',
          de: 'Store nicht verfügbar (über Google Play installieren und anmelden)',
          fr: 'Store indisponible (installez via Google Play et connectez-vous)',
          es: 'Tienda no disponible (instala desde Google Play e inicia sesión)',
          pt: 'Loja indisponível (instale pelo Google Play e entre)',
          it: 'Store non disponibile (installa da Google Play e accedi)',
        );

  Future<void> init({
    required VoidCallback onUnlocked,
    bool Function()? isPro,
  }) async {
    _onUnlocked = onUnlocked;
    _isPro = isPro;
    if (_inited) return;
    _inited = true;
    final generation = _generation;
    _binding = WidgetsBinding.instance..addObserver(this);
    try {
      _subscription = _backend.purchaseStream.listen(
        (purchases) => _handlePurchases(purchases, generation),
        onError: (Object error) => debugPrint('Purchase stream error: $error'),
      );
      if (await _checkAvailability() && generation == _generation) {
        if (_isAndroid) unawaited(_syncAndroidPurchasesSilently());
        await _loadPrice();
      }
    } catch (error) {
      debugPrint('Purchase initialization failed: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_inited &&
        state == AppLifecycleState.resumed &&
        _isAndroid &&
        (!(_isPro?.call() ?? false) || _hasPendingPurchase)) {
      unawaited(_syncAndroidPurchasesSilently());
    }
  }

  Future<void> _syncAndroidPurchasesSilently() async {
    if (_silentSyncing || buying.value || _restoring) return;
    final lastSync = _lastSilentSync;
    if (lastSync != null &&
        DateTime.now().difference(lastSync) < _syncInterval) {
      return;
    }
    _lastSilentSync = DateTime.now();
    final generation = _generation;
    final sync = _runSilentRestore(generation);
    _silentSync = sync;
    try {
      await sync;
    } finally {
      if (generation == _generation) _silentSync = null;
    }
  }

  Future<void> _runSilentRestore(int generation) async {
    try {
      if (await _checkAvailability() && generation == _generation) {
        await _backend.restorePurchases().timeout(restoreTimeout);
      }
    } catch (error) {
      debugPrint('Android purchase sync failed: $error');
    }
  }

  Future<void> _settleRestore() => restoreSettleDelay == Duration.zero
      ? Future<void>.value()
      : Future<void>.delayed(restoreSettleDelay);

  Future<bool> _checkAvailability() async {
    if (_available) return true;
    final generation = _generation;
    final check = _availabilityCheck ??= Future<bool>.sync(_backend.isAvailable);
    try {
      final available = await check;
      if (generation != _generation) return false;
      return _available = available;
    } catch (error) {
      debugPrint('Store availability check failed: $error');
      return false;
    } finally {
      if (generation == _generation && identical(_availabilityCheck, check)) {
        _availabilityCheck = null;
      }
    }
  }

  Future<ProductDetails?> _queryPro() async {
    final response = await _backend.queryProductDetails({kProProductId});
    for (final product in response.productDetails) {
      if (product.id == kProProductId) return product;
    }
    return null;
  }

  Future<void> _loadPrice([int retry = 0]) async {
    if (_priceLoading || price.value != null) return;
    _priceLoading = true;
    _lastPriceAttempt = DateTime.now();
    final generation = _generation;
    try {
      final product = await _queryPro();
      if (generation == _generation && product != null) {
        price.value = product.price;
      }
    } catch (error) {
      debugPrint('Price lookup failed: $error');
    } finally {
      if (generation == _generation) {
        _priceLoading = false;
        // The initial lookup can return while the remaining retries are scheduled.
        if (price.value == null && retry < retryDelaysSeconds.length) {
          _priceRetry = Timer(Duration(seconds: retryDelaysSeconds[retry]), () {
            _priceRetry = null;
            unawaited(_loadPrice(retry + 1));
          });
        }
      }
    }
  }

  Future<void> ensurePrice() async {
    if (price.value != null || _priceLoading || _priceRetry != null) return;
    final last = _lastPriceAttempt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 20)) {
      return;
    }
    final generation = _generation;
    if (await _checkAvailability() && generation == _generation) {
      await _loadPrice();
    }
  }

  void _handlePurchases(List<PurchaseDetails> purchases, int generation) {
    for (final p in purchases) {
      if (generation != _generation) return;
      if (p.productID == kProProductId) {
        _purchaseUpdates++;
        final silent = _silentSyncing && !_restoring && !buying.value;
        switch (p.status) {
          case PurchaseStatus.purchased:
          case PurchaseStatus.restored:
            final alreadyPro = _isPro?.call() ?? false;
            final restored = p.status == PurchaseStatus.restored;
            _hasPendingPurchase = false;
            if (restored || _restoring) _restoreDelivered = true;
            _onUnlocked?.call();
            unlocked.value++;
            if (!_silentSyncing || !alreadyPro || _restoring) {
              notice.value = restored ? _restoredMessage : _unlockedMessage;
            }
          case PurchaseStatus.canceled:
            _cancelPurchase(silent: silent);
          case PurchaseStatus.pending:
            _hasPendingPurchase = true;
            if (_restoring) _restoreSawPending = true;
            if (!silent) notice.value = _pendingMessage;
          case PurchaseStatus.error:
            _handleError(p.error?.code, p.error?.message,
                details: p.error?.details, silent: silent);
        }
      }
      if (p.pendingCompletePurchase && p.status != PurchaseStatus.pending) {
        unawaited(_completePurchase(p));
      }
    }
  }

  Future<void> _completePurchase(PurchaseDetails purchase) async {
    try {
      await _backend.completePurchase(purchase);
    } catch (error) {
      debugPrint('Purchase completion failed: $error');
    }
  }

  void _cancelPurchase({required bool silent}) {
    _hasPendingPurchase = false;
    if (!silent) notice.value = _canceledMessage;
  }

  void _handleError(
    String? code,
    String? message, {
    Object? details,
    bool silent = false,
  }) {
    final billingCode = details is Map ? details['responseCode'] : details;
    final values = [
      code,
      message,
      billingCode?.toString(),
    ].whereType<String>().map((value) => value.trim().toLowerCase());
    const canceled = {
      'usercanceled', 'user_canceled', 'user_cancelled', 'payment_cancelled',
      'purchase_cancelled', 'billingresponse.usercanceled',
    };
    const owned = {
      'itemalreadyowned', 'item_already_owned', 'billingresponse.itemalreadyowned',
    };
    if (values.any(canceled.contains)) {
      _cancelPurchase(silent: silent);
      return;
    }
    if (values.any((value) => value == '7' || owned.contains(value))) {
      if (!silent) unawaited(_restore(afterAlreadyOwned: true));
      return;
    }
    if (silent) return;
    final text = message?.trim() ?? '';
    notice.value = text.isEmpty ||
            text.startsWith('BillingResponse.') ||
            text.startsWith('storekit_')
        ? _errorMessage
        : text;
  }

  Future<void> buyPro() async {
    if (buying.value || _restoring) return;
    final generation = _generation;
    buying.value = true;
    try {
      final available = await _checkAvailability();
      if (generation != _generation) return;
      if (!available) {
        notice.value = _unavailableMsg;
        return;
      }
      final product = await _queryPro();
      if (generation != _generation) return;
      if (product == null) {
        notice.value = _productUnavailableMessage;
        return;
      }
      price.value = product.price;
      final updatesBeforeBuy = _purchaseUpdates;
      final started = await _backend.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
      if (generation == _generation &&
          !started &&
          _purchaseUpdates == updatesBeforeBuy) {
        notice.value = _errorMessage;
      }
    } on PlatformException catch (error) {
      if (generation == _generation) {
        _handleError(error.code, error.message, details: error.details);
      }
    } catch (error) {
      debugPrint('Purchase launch failed: $error');
      if (generation == _generation) notice.value = _errorMessage;
    } finally {
      if (generation == _generation) buying.value = false;
    }
  }

  Future<void> restore() => _restore();

  Future<void> _restore({bool afterAlreadyOwned = false}) async {
    if (_restoring || (buying.value && !afterAlreadyOwned)) return;
    final generation = _generation;
    _restoreDelivered = false;
    _restoreSawPending = false;
    restoring.value = true;
    try {
      final available = await _checkAvailability().timeout(restoreTimeout);
      if (generation != _generation) return;
      if (!available) {
        notice.value = _unavailableMsg;
        return;
      }
      if (_restoreDelivered || _restoreSawPending) return;
      notice.value = _lookingMessage;
      final sync = _silentSync;
      if (sync != null) await sync;
      if (generation != _generation || _restoreDelivered || _restoreSawPending) {
        return;
      }
      await _backend.restorePurchases().timeout(restoreTimeout);
      if (generation != _generation) return;
      if (!_restoreDelivered && !_restoreSawPending) await _settleRestore();
      if (generation == _generation && !_restoreDelivered && !_restoreSawPending) {
        notice.value = _noPurchasesMessage;
      }
    } catch (error) {
      debugPrint('Purchase restore failed: $error');
      if (generation == _generation && !_restoreDelivered && !_restoreSawPending) {
        notice.value = _restoreErrorMessage;
      }
    } finally {
      if (generation == _generation) restoring.value = false;
    }
  }

  @visibleForTesting
  void dispose() {
    _generation++;
    _purchaseUpdates = 0;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _binding?.removeObserver(this);
    _binding = null;
    _priceRetry?.cancel();
    _priceRetry = null;
    _onUnlocked = null;
    _isPro = null;
    _availabilityCheck = null;
    _lastPriceAttempt = null;
    _lastSilentSync = null;
    _silentSync = null;
    _available = false;
    _inited = false;
    _priceLoading = false;
    _hasPendingPurchase = false;
    _restoreDelivered = false;
    _restoreSawPending = false;
    backendOverride = null;
    retryDelaysSeconds = _defaultRetryDelays;
    restoreSettleDelay = _defaultSettleDelay;
    restoreTimeout = _defaultRestoreTimeout;
    price.value = null;
    notice.value = null;
    buying.value = false;
    restoring.value = false;
    unlocked.value = 0;
  }

  String get _restoredMessage => tr(
    zh: '已恢复 Pro,欢迎回来!',
    en: 'Pro restored — welcome back!',
    zht: '已回復 Pro，歡迎回來！',
    ja: 'Pro を復元しました。おかえりなさい！',
    ko: 'Pro가 복원되었습니다. 다시 오신 것을 환영합니다!',
    de: 'Pro wiederhergestellt – willkommen zurück!',
    fr: 'Pro restauré, bon retour !',
    es: 'Pro restaurado, ¡bienvenido de nuevo!',
    pt: 'Pro restaurado, que bom ter você de volta!',
    it: 'Pro ripristinato, bentornato!',
  );

  String get _unlockedMessage => tr(
    zh: 'Pro 已解锁,感谢支持!',
    en: 'Pro unlocked — thank you!',
    zht: 'Pro 已解鎖，感謝支持！',
    ja: 'Pro を解除しました。ありがとうございます！',
    ko: 'Pro 잠금 해제! 감사합니다!',
    de: 'Pro freigeschaltet – danke!',
    fr: 'Pro débloqué, merci !',
    es: 'Pro desbloqueado, ¡gracias!',
    pt: 'Pro desbloqueado, obrigado!',
    it: 'Pro sbloccato, grazie!',
  );

  String get _errorMessage => tr(
    zh: '购买失败,请稍后重试',
    en: 'Purchase failed, please try again',
    zht: '購買失敗，請稍後再試',
    ja: '購入できませんでした。もう一度お試しください',
    ko: '구매에 실패했습니다. 다시 시도하세요',
    de: 'Kauf fehlgeschlagen, bitte erneut versuchen',
    fr: 'Échec de l’achat, veuillez réessayer',
    es: 'La compra falló, inténtalo de nuevo',
    pt: 'A compra falhou, tente de novo',
    it: 'Acquisto non riuscito, riprova',
  );

  String get _pendingMessage => tr(
    zh: '等待支付确认…',
    en: 'Waiting for payment confirmation…',
    zht: '等待付款確認…',
    ja: '支払いの確認を待っています…',
    ko: '결제 확인 대기 중…',
    de: 'Warte auf Zahlungsbestätigung …',
    fr: 'En attente de la confirmation du paiement…',
    es: 'Esperando la confirmación del pago…',
    pt: 'Aguardando a confirmação do pagamento…',
    it: 'In attesa della conferma del pagamento…',
  );

  String get _productUnavailableMessage => tr(
    zh: '商品暂不可用,请稍后重试',
    en: 'Product not available yet, please try again later',
    zht: '商品暫時無法購買，請稍後再試',
    ja: 'この商品はまだ購入できません。しばらくしてからお試しください',
    ko: '아직 구매할 수 없는 상품입니다. 잠시 후 다시 시도하세요',
    de: 'Produkt noch nicht verfügbar, bitte später erneut versuchen',
    fr: 'Produit pas encore disponible, réessayez plus tard',
    es: 'Producto aún no disponible, inténtalo más tarde',
    pt: 'Produto ainda indisponível, tente mais tarde',
    it: 'Prodotto non ancora disponibile, riprova più tardi',
  );

  String get _lookingMessage => tr(
    zh: '正在查找已购记录…',
    en: 'Looking for past purchases…',
    zht: '正在尋找購買紀錄…',
    ja: '購入履歴を確認しています…',
    ko: '이전 구매 내역 찾는 중…',
    de: 'Suche frühere Käufe …',
    fr: 'Recherche des achats précédents…',
    es: 'Buscando compras anteriores…',
    pt: 'Procurando compras anteriores…',
    it: 'Ricerca degli acquisti precedenti…',
  );

  String get _restoreErrorMessage => tr(
    zh: '恢复购买失败',
    en: 'Could not restore purchases',
    zht: '無法回復購買',
    ja: '購入を復元できませんでした',
    ko: '구매를 복원할 수 없습니다',
    de: 'Käufe konnten nicht wiederhergestellt werden',
    fr: 'Impossible de restaurer les achats',
    es: 'No se pudieron restaurar las compras',
    pt: 'Não foi possível restaurar as compras',
    it: 'Impossibile ripristinare gli acquisti',
  );

  String get _noPurchasesMessage => tr(
    zh: '这个商店账号下没有找到可恢复的购买',
    en: 'No previous purchase was found for this store account',
    zht: '這個商店帳號沒有找到購買紀錄',
    ja: 'このストアアカウントに購入履歴は見つかりませんでした',
    ko: '이 스토어 계정에서 이전 구매를 찾지 못했습니다',
    de: 'Für dieses Store-Konto wurde kein Kauf gefunden',
    fr: 'Aucun achat trouvé pour ce compte',
    es: 'No se encontró ninguna compra en esta cuenta',
    pt: 'Nenhuma compra encontrada nesta conta',
    it: 'Nessun acquisto trovato per questo account',
  );

  String get _canceledMessage => tr(
    zh: '购买已取消',
    en: 'Purchase canceled',
    zht: '購買已取消',
    ja: '購入をキャンセルしました',
    ko: '구매가 취소되었습니다',
    de: 'Kauf abgebrochen',
    fr: 'Achat annulé',
    es: 'Compra cancelada',
    pt: 'Compra cancelada',
    it: 'Acquisto annullato',
  );
}

/// Surfaces purchase results (errors, pending, unlocked, restored) as
/// snackbars. Mount it ONCE, above every route, via
/// `MaterialApp(builder: (_, child) => PurchaseNotices(child: child))`: the
/// snackbar then appears on whichever screen the user is on — the paywall,
/// a report page, settings — instead of only while settings is open.
///
/// Without it the store's failures are invisible: [PurchaseService] only writes
/// to [PurchaseService.notice] and something has to read it.
class PurchaseNotices extends StatefulWidget {
  const PurchaseNotices({super.key, this.child});

  final Widget? child;

  @override
  State<PurchaseNotices> createState() => _PurchaseNoticesState();
}

class _PurchaseNoticesState extends State<PurchaseNotices> {
  void _show() {
    final msg = PurchaseService.instance.notice.value;
    if (msg == null || !mounted) return;
    PurchaseService.instance.notice.value = null;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void initState() {
    super.initState();
    PurchaseService.instance.notice.addListener(_show);
    // A notice that arrived before this widget existed (StoreKit replays
    // transactions at launch) is still worth showing.
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  @override
  void dispose() {
    PurchaseService.instance.notice.removeListener(_show);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.child ?? const SizedBox.shrink();
}

/// "Restore purchases" — required by both stores for non-consumables, and the
/// only way a paying user gets Pro back after a reinstall or a new device.
/// Hide it once Pro is on by passing [pro].
class RestorePurchasesTile extends StatelessWidget {
  const RestorePurchasesTile({super.key, this.pro = false});

  final bool pro;

  @override
  Widget build(BuildContext context) {
    if (pro) return const SizedBox.shrink();
    return ListTile(
      leading: const Icon(Icons.restore),
      title: Text(tr(zh: '恢复购买', en: 'Restore purchases', zht: '回復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti')),
      subtitle: Text(tr(
        zh: '换机或重装后找回已购的 Pro',
        en: 'Recover Pro after a reinstall or new device', zht: '重新安裝或換新裝置後找回 Pro', ja: '再インストールや機種変更後に Pro を取り戻す', ko: '재설치나 새 기기에서 Pro 되찾기', de: 'Pro nach Neuinstallation oder auf neuem Gerät zurückholen', fr: 'Récupérer Pro après une réinstallation ou sur un nouvel appareil', es: 'Recupera Pro tras reinstalar o en un dispositivo nuevo', pt: 'Recupere o Pro após reinstalar ou em outro aparelho', it: 'Recupera Pro dopo una reinstallazione o su un nuovo dispositivo',
      )),
      onTap: () => PurchaseService.instance.restore(),
    );
  }
}

/// The store's real localized price for the Pro unlock once known, otherwise
/// [fallback] (the USD base price written in PLAN.md). Rebuilds when the
/// store answers, and nudges [PurchaseService.ensurePrice] on every build so
/// a lookup that failed at launch is retried the moment a price is shown.
///
/// The currency is whatever the user's App Store / Play account is billed
/// in — a Chinese UI with a US account correctly shows "$4.99". Never write
/// a "¥" figure into [fallback]: the apps are not sold in mainland China,
/// so a yuan fallback is wrong for everyone and only shows up while the
/// store has not answered yet.
class ProPriceText extends StatelessWidget {
  const ProPriceText({super.key, required this.fallback, this.style});

  final String fallback;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    PurchaseService.instance.ensurePrice();
    return ValueListenableBuilder<String?>(
      valueListenable: PurchaseService.instance.price,
      builder: (context, price, _) => Text(price ?? fallback, style: style),
    );
  }
}

/// Wrap a paywall page: when Pro lands (purchase or restore) while the page
/// is open, the page closes itself, so the gate that opened it continues
/// with Pro already on instead of making the user repeat the action.
class ProUnlockCloser extends StatefulWidget {
  const ProUnlockCloser({super.key, required this.child});
  final Widget child;

  @override
  State<ProUnlockCloser> createState() => _ProUnlockCloserState();
}

class _ProUnlockCloserState extends State<ProUnlockCloser> {
  final _n = PurchaseService.instance.unlocked;

  @override
  void initState() {
    super.initState();
    _n.addListener(_close);
  }

  @override
  void dispose() {
    _n.removeListener(_close);
    super.dispose();
  }

  void _close() {
    if (!mounted || _n.value == 0) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
