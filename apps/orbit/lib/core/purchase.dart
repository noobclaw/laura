import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'l10n.dart';

/// Every factory app sells exactly one non-consumable: the Pro unlock.
/// The product must exist in Play Console (and later App Store Connect)
/// under this id for every app.
// ⚠️ App Store 的商品 ID 全账号唯一(Play 是按 app 隔离)。每个新 app 必须用
// '<applicationId>.pro_unlock'(new_app.mjs 会替换);裸 'pro_unlock' 已被 remcard 占用。
const String kProProductId = 'com.noobclaw.orbit.pro_unlock';

/// Seam around [InAppPurchase] so unit and widget tests can drive every Play
/// Billing and StoreKit transition deterministically without touching the
/// platform channel.
abstract interface class PurchaseBackend {
  Stream<List<PurchaseDetails>> get purchaseStream;
  Future<bool> isAvailable();
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers);
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam});
  Future<void> restorePurchases({String? applicationUserName});
  Future<void> completePurchase(PurchaseDetails purchase);
}

class _LivePurchaseBackend implements PurchaseBackend {
  const _LivePurchaseBackend();

  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      InAppPurchase.instance.purchaseStream;

  @override
  Future<bool> isAvailable() => InAppPurchase.instance.isAvailable();

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) =>
      InAppPurchase.instance.queryProductDetails(identifiers);

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) =>
      InAppPurchase.instance.buyNonConsumable(purchaseParam: purchaseParam);

  @override
  Future<void> restorePurchases({String? applicationUserName}) =>
      InAppPurchase.instance.restorePurchases(
        applicationUserName: applicationUserName,
      );

  @override
  Future<void> completePurchase(PurchaseDetails purchase) =>
      InAppPurchase.instance.completePurchase(purchase);
}

/// Thin wrapper around the official in_app_purchase plugin (Play Billing /
/// StoreKit). Billing runs through the store app's own process, so the app
/// keeps working without the INTERNET permission.
///
/// Every failure degrades gracefully: on devices without a store (emulator,
/// sideload) nothing crashes — [notice] carries a user-facing message and the
/// buy/restore calls simply refuse. The app's ONLY unlock path in release
/// builds is a store purchase; local placeholder unlocks must not survive
/// past SOP gate G8.
class PurchaseService with WidgetsBindingObserver {
  PurchaseService._();
  static final PurchaseService instance = PurchaseService._();

  /// Last user-facing purchase message (error, pending, canceled, restored…).
  /// UI shows it via a listener and may clear it after display.
  final ValueNotifier<String?> notice = ValueNotifier<String?>(null);

  /// The store's own localized price for [kProProductId] ("¥28.00", "€4,99"),
  /// once known. Null until the store answers; the paywall then falls back to
  /// its written price. Never show a currency the store will not charge.
  final ValueNotifier<String?> price = ValueNotifier<String?>(null);

  /// Bumped each time Pro is granted (purchase or restore). Paywalls listen to
  /// it to close themselves only once the purchase has actually landed.
  final ValueNotifier<int> unlocked = ValueNotifier<int>(0);

  /// True while a purchase launch or explicit restore is in flight, so paywall
  /// buttons can show busy feedback and reject duplicate taps.
  final ValueNotifier<bool> buying = ValueNotifier<bool>(false);
  final ValueNotifier<bool> restoring = ValueNotifier<bool>(false);

  @visibleForTesting
  PurchaseBackend backendOverride = const _LivePurchaseBackend();

  @visibleForTesting
  List<int> retryDelaysSeconds = const [0, 2, 5, 10];

  @visibleForTesting
  Duration restoreSettleDelay = const Duration(seconds: 5);

  @visibleForTesting
  Duration restoreTimeout = const Duration(seconds: 25);

  VoidCallback? _onUnlocked;
  bool Function()? _isPro;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  ProductDetails? _cachedProduct;
  bool _available = false;
  bool _inited = false;
  bool _observing = false;
  int _generation = 0;

  /// Set by the purchase stream whenever a restore delivers an owned or
  /// pending transaction, so [restore] can tell the user when nothing exists.
  bool _restoreDelivered = false;
  bool _restoreSawPending = false;
  bool _restoring = false;
  bool _silentSyncing = false;
  bool _hasPendingPurchase = false;
  DateTime? _lastSilentSync;

  static bool get _isApple =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  static bool get _isAndroid =>
      defaultTargetPlatform == TargetPlatform.android;

  String get _unavailableMsg => _isApple
      ? tr(
          zh: '应用商店不可用(请确认已登录 App Store)',
          en: 'Store unavailable (make sure you are signed in to the App Store)',
          zht: 'App Store 無法使用（請確認已登入 App Store)',
          ja: 'App Store を利用できません(App Store にサインインしているか確認してください)',
          ko: 'App Store를 사용할 수 없습니다(App Store에 로그인했는지 확인하세요)',
          de: 'Store nicht verfügbar (prüfe, ob du im App Store angemeldet bist)',
          fr: 'Store indisponible (vérifiez que vous êtes connecté à l’App Store)',
          es: 'Tienda no disponible (comprueba que has iniciado sesión en el App Store)',
          pt: 'Loja indisponível (verifique se você entrou na App Store)',
          it: 'Store non disponibile (verifica di aver effettuato l’accesso all’App Store)',
        )
      : tr(
          zh: '应用商店不可用(需要从 Google Play 安装并登录)',
          en: 'Store unavailable (install via Google Play and sign in)',
          zht: '商店無法使用（需要從 Google Play 安裝並登入）',
          ja: 'ストアを利用できません(Google Play からインストールしてサインインしてください)',
          ko: '스토어를 사용할 수 없습니다(Google Play에서 설치하고 로그인하세요)',
          de: 'Store nicht verfügbar (über Google Play installieren und anmelden)',
          fr: 'Store indisponible (installez via Google Play et connectez-vous)',
          es: 'Tienda no disponible (instala desde Google Play e inicia sesión)',
          pt: 'Loja indisponível (instale pelo Google Play e entre na conta)',
          it: 'Store non disponibile (installa da Google Play ed effettua l’accesso)',
        );

  String get _canceledMsg => tr(
        zh: '已取消购买',
        en: 'Purchase canceled',
        zht: '已取消購買',
        ja: '購入をキャンセルしました',
        ko: '구매가 취소되었습니다',
        de: 'Kauf abgebrochen',
        fr: 'Achat annulé',
        es: 'Compra cancelada',
        pt: 'Compra cancelada',
        it: 'Acquisto annullato',
      );

  String get _purchaseFailedMsg => tr(
        zh: '购买失败,请稍后重试',
        en: 'Purchase failed, please try again',
        zht: '購買失敗，請稍後再試',
        ja: '購入できませんでした。もう一度お試しください',
        ko: '구매하지 못했습니다. 다시 시도해 주세요',
        de: 'Kauf fehlgeschlagen, bitte erneut versuchen',
        fr: 'Échec de l’achat, veuillez réessayer',
        es: 'No se pudo completar la compra; inténtalo de nuevo',
        pt: 'A compra falhou; tente novamente',
        it: 'Acquisto non riuscito, riprova',
      );

  /// Call once at startup. [onUnlocked] flips the app's persisted Pro flag;
  /// it fires for both fresh purchases and restores. [isPro] lets silent
  /// Android startup reconciliation avoid repeating "welcome back" snackbars
  /// on every launch when Pro is already persisted locally.
  Future<void> init({
    required VoidCallback onUnlocked,
    bool Function()? isPro,
  }) async {
    _onUnlocked = onUnlocked;
    if (isPro != null) _isPro = isPro;
    if (_inited) return;
    _inited = true;
    final gen = ++_generation;
    if (!_observing) {
      try {
        WidgetsBinding.instance.addObserver(this);
        _observing = true;
      } catch (_) {}
    }
    try {
      _sub = backendOverride.purchaseStream.listen(
        _handlePurchases,
        onError: (Object e) => debugPrint('purchase stream error: $e'),
      );
      _available = await backendOverride.isAvailable();
      if (!_available || gen != _generation) return;
      await _loadPrice(gen: gen);
      // On Android, Google Play Billing does not replay completed/pending
      // purchases automatically on launch unless queried. Querying owned items
      // silently recovers entitlements after a reinstall and acknowledges
      // delayed pending payments that settled while the app was closed.
      // StoreKit on iOS handles transaction replay on its own and may prompt
      // for an Apple ID password on restorePurchases(), so leave iOS untouched.
      if (_isAndroid && gen == _generation) {
        await _syncAndroidPurchasesSilently();
      }
    } catch (e) {
      // No billing backend (emulator, tests, sideload) — stay silent.
      debugPrint('PurchaseService.init skipped: $e');
      _available = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_inited || !_isAndroid) return;
    final alreadyPro = _isPro?.call() ?? false;
    if (alreadyPro && !_hasPendingPurchase) return;
    final last = _lastSilentSync;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 10)) {
      return;
    }
    unawaited(_syncAndroidPurchasesSilently());
  }

  Future<void> _syncAndroidPurchasesSilently() async {
    if (_restoring || _silentSyncing || buying.value) return;
    _silentSyncing = true;
    _lastSilentSync = DateTime.now();
    try {
      if (!_available) _available = await backendOverride.isAvailable();
      if (!_available) return;
      await backendOverride.restorePurchases().timeout(restoreTimeout);
    } catch (e) {
      debugPrint('silent purchase sync skipped: $e');
    } finally {
      _silentSyncing = false;
    }
  }

  bool _priceLoading = false;
  DateTime? _lastPriceAttempt;

  /// Ask the store what it will actually charge, so the paywall can show that
  /// instead of a hardcoded figure. Runs the first lookup immediately and
  /// schedules any backoff retries asynchronously so startup never stalls.
  Future<void> _loadPrice({int? gen}) async {
    if (_priceLoading) return;
    final activeGen = gen ?? _generation;
    _priceLoading = true;
    _lastPriceAttempt = DateTime.now();
    final delays = retryDelaysSeconds;
    try {
      if (delays.isNotEmpty) {
        final found = await _tryQueryPrice(activeGen);
        if (found || delays.length <= 1 || activeGen != _generation) {
          _priceLoading = false;
          return;
        }
      }
    } catch (_) {
      _priceLoading = false;
      return;
    }
    unawaited(_retryPriceInBackground(activeGen, delays.skip(1).toList()));
  }

  Future<void> _retryPriceInBackground(int gen, List<int> remaining) async {
    try {
      for (final delay in remaining) {
        if (gen != _generation || price.value != null) return;
        if (delay > 0) await Future<void>.delayed(Duration(seconds: delay));
        if (gen != _generation || price.value != null) return;
        if (await _tryQueryPrice(gen)) return;
      }
    } finally {
      if (gen == _generation) _priceLoading = false;
    }
  }

  Future<bool> _tryQueryPrice(int gen) async {
    try {
      final resp = await backendOverride.queryProductDetails({kProProductId});
      if (gen != _generation) return false;
      if (resp.productDetails.isNotEmpty) {
        _cachedProduct = resp.productDetails.first;
        price.value = _cachedProduct!.price;
        return true;
      }
      debugPrint(
        'price lookup: product not found (notFound=${resp.notFoundIDs}, err=${resp.error})',
      );
    } catch (e) {
      debugPrint('price lookup failed: $e');
    }
    return false;
  }

  /// Called by every widget that displays the price. A no-op once the store
  /// has answered; otherwise re-checks store availability and looks the price
  /// up again (at most once per 20 s), so opening Settings or the Pro sheet
  /// after the network came up shows the real figure instead of the fallback.
  Future<void> ensurePrice() async {
    if (price.value != null || _priceLoading) return;
    final last = _lastPriceAttempt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 20)) {
      return;
    }
    try {
      if (!_available) _available = await backendOverride.isAvailable();
      if (_available) await _loadPrice();
    } catch (e) {
      debugPrint('ensurePrice failed: $e');
    }
  }

  static bool _isUserCanceledError(IAPError? error) {
    if (error == null) return false;
    final combined =
        '${error.code} ${error.message} ${error.details ?? ''}'.toLowerCase();
    return combined.contains('usercanceled') ||
        combined.contains('user_canceled') ||
        combined.contains('user_cancelled') ||
        combined.contains('payment_cancelled') ||
        combined.contains('purchase_cancelled');
  }

  static bool _isAlreadyOwnedError(IAPError? error) {
    if (error == null) return false;
    final combined =
        '${error.code} ${error.message} ${error.details ?? ''}'.toLowerCase();
    return combined.contains('itemalreadyowned') ||
        combined.contains('item_already_owned') ||
        error.code == '7';
  }

  String _friendlyErrorMessage(IAPError? error) {
    final msg = error?.message.trim();
    if (msg == null ||
        msg.isEmpty ||
        msg.startsWith('BillingResponse.') ||
        msg.startsWith('storekit_')) {
      return _purchaseFailedMsg;
    }
    return msg;
  }

  Future<void> _handlePurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored) {
        if (p.productID == kProProductId) {
          _hasPendingPurchase = false;
          if (p.status == PurchaseStatus.restored || _restoring) {
            _restoreDelivered = true;
          }
          final alreadyPro = _isPro?.call() ?? false;
          _onUnlocked?.call();
          unlocked.value++;
          if (!(_silentSyncing && alreadyPro)) {
            notice.value = p.status == PurchaseStatus.restored
                ? tr(
                    zh: '已恢复 Pro,欢迎回来!',
                    en: 'Pro restored — welcome back!',
                    zht: '已恢復 Pro，歡迎回來！',
                    ja: 'Pro を復元しました。おかえりなさい!',
                    ko: 'Pro를 복원했습니다. 다시 오신 걸 환영해요!',
                    de: 'Pro wiederhergestellt – willkommen zurück!',
                    fr: 'Pro restauré – bon retour !',
                    es: 'Pro restaurado: ¡bienvenido de nuevo!',
                    pt: 'Pro restaurado – que bom ter você de volta!',
                    it: 'Pro ripristinato: bentornato!',
                  )
                : tr(
                    zh: 'Pro 已解锁,感谢支持!',
                    en: 'Pro unlocked — thank you!',
                    zht: 'Pro 已解鎖，感謝支持！',
                    ja: 'Pro を解除しました。ありがとうございます!',
                    ko: 'Pro가 해제되었습니다. 감사합니다!',
                    de: 'Pro freigeschaltet – danke!',
                    fr: 'Pro débloqué – merci !',
                    es: 'Pro desbloqueado: ¡gracias!',
                    pt: 'Pro desbloqueado – obrigado!',
                    it: 'Pro sbloccato: grazie!',
                  );
          }
        }
      } else if (p.status == PurchaseStatus.canceled) {
        _hasPendingPurchase = false;
        if (!_silentSyncing) {
          notice.value = _canceledMsg;
        }
      } else if (p.status == PurchaseStatus.pending) {
        if (p.productID.isEmpty || p.productID == kProProductId) {
          _hasPendingPurchase = true;
          if (_restoring) _restoreSawPending = true;
        }
        if (!_silentSyncing) {
          notice.value = tr(
            zh: '等待支付确认…',
            en: 'Waiting for payment confirmation…',
            zht: '等待付款確認…',
            ja: '支払いの確認を待っています…',
            ko: '결제 확인을 기다리는 중…',
            de: 'Warte auf Zahlungsbestätigung …',
            fr: 'En attente de confirmation du paiement…',
            es: 'Esperando la confirmación del pago…',
            pt: 'Aguardando a confirmação do pagamento…',
            it: 'In attesa della conferma del pagamento…',
          );
        }
      } else if (p.status == PurchaseStatus.error) {
        if (_isUserCanceledError(p.error)) {
          _hasPendingPurchase = false;
          if (!_silentSyncing) notice.value = _canceledMsg;
        } else if (_isAlreadyOwnedError(p.error)) {
          // Returning Play user tapped Unlock instead of Restore: query owned
          // purchases immediately so Pro unlocks without an error dead-end.
          unawaited(_recoverAlreadyOwned());
        } else if (!_silentSyncing) {
          notice.value = _friendlyErrorMessage(p.error);
        }
      }

      // Never acknowledge a PENDING purchase on Google Play: Play Billing
      // rejects acknowledging unapproved transactions with developerError, and
      // requires acknowledgment only once status reaches purchased/restored.
      if (p.pendingCompletePurchase && p.status != PurchaseStatus.pending) {
        try {
          await backendOverride.completePurchase(p);
        } catch (e) {
          debugPrint('completePurchase failed: $e');
        }
      }
    }
  }

  Future<void> _recoverAlreadyOwned() async {
    try {
      await backendOverride.restorePurchases().timeout(restoreTimeout);
    } catch (e) {
      debugPrint('already-owned recovery failed: $e');
      notice.value = _purchaseFailedMsg;
    }
  }

  /// Launch the store's purchase sheet for the Pro unlock.
  Future<void> buyPro() async {
    if (buying.value || _restoring) return;
    buying.value = true;
    try {
      if (!_available) {
        _available = await backendOverride.isAvailable();
      }
      if (!_available) {
        notice.value = _unavailableMsg;
        return;
      }
      var product = _cachedProduct;
      if (product == null) {
        final resp =
            await backendOverride.queryProductDetails({kProProductId});
        if (resp.productDetails.isNotEmpty) {
          product = resp.productDetails.first;
          _cachedProduct = product;
          price.value = product.price;
        }
      }
      if (product == null) {
        notice.value = tr(
          zh: '商品暂不可用,请稍后重试',
          en: 'Product not available yet, please try again later',
          zht: '商品暫時無法使用，請稍後再試',
          ja: 'まだ購入できません。しばらくしてからお試しください',
          ko: '아직 구매할 수 없습니다. 잠시 후 다시 시도해 주세요',
          de: 'Produkt noch nicht verfügbar, bitte später erneut versuchen',
          fr: 'Produit pas encore disponible, réessayez plus tard',
          es: 'Producto aún no disponible; inténtalo más tarde',
          pt: 'Produto ainda indisponível; tente mais tarde',
          it: 'Prodotto non ancora disponibile, riprova più tardi',
        );
        return;
      }
      final launched = await backendOverride.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
      if (!launched) {
        notice.value = _purchaseFailedMsg;
      }
    } catch (e) {
      debugPrint('buyPro failed: $e');
      final text = e.toString().toLowerCase();
      if (text.contains('itemalreadyowned') ||
          text.contains('item_already_owned')) {
        await _recoverAlreadyOwned();
      } else {
        notice.value = _purchaseFailedMsg;
      }
    } finally {
      buying.value = false;
    }
  }

  /// Re-deliver past purchases (new device, reinstall). Results arrive on the
  /// purchase stream as [PurchaseStatus.restored]; if nothing has arrived a
  /// few seconds later, say so — silence reads as a broken button.
  Future<void> restore() async {
    if (_restoring || buying.value) return;
    _restoring = true;
    restoring.value = true;
    final gen = _generation;
    try {
      if (!_available) {
        _available = await backendOverride.isAvailable();
      }
      if (!_available) {
        notice.value = _unavailableMsg;
        return;
      }
      _restoreDelivered = false;
      _restoreSawPending = false;
      notice.value = tr(
        zh: '正在查找已购记录…',
        en: 'Looking for past purchases…',
        zht: '正在尋找購買紀錄…',
        ja: '過去の購入を確認しています…',
        ko: '이전 구매 내역을 찾는 중…',
        de: 'Suche nach früheren Käufen …',
        fr: 'Recherche des achats précédents…',
        es: 'Buscando compras anteriores…',
        pt: 'Procurando compras anteriores…',
        it: 'Ricerca degli acquisti precedenti…',
      );
      try {
        await backendOverride.restorePurchases().timeout(restoreTimeout);
      } catch (e) {
        debugPrint('restore failed: $e');
        if (_restoreDelivered || _restoreSawPending) return;
        notice.value = tr(
          zh: '恢复购买失败',
          en: 'Could not restore purchases',
          zht: '無法恢復購買',
          ja: '購入を復元できませんでした',
          ko: '구매를 복원하지 못했습니다',
          de: 'Käufe konnten nicht wiederhergestellt werden',
          fr: 'Impossible de restaurer les achats',
          es: 'No se pudieron restaurar las compras',
          pt: 'Não foi possível restaurar as compras',
          it: 'Impossibile ripristinare gli acquisti',
        );
        return;
      }
      if (!_restoreDelivered && !_restoreSawPending) {
        await Future<void>.delayed(restoreSettleDelay);
      }
      if (gen != _generation) return;
      if (!_restoreDelivered && !_restoreSawPending) {
        notice.value = tr(
          zh: '这个商店账号下没有找到可恢复的购买',
          en: 'No previous purchase was found for this store account',
          zht: '這個商店帳號沒有可恢復的購買',
          ja: 'このストアアカウントには復元できる購入がありません',
          ko: '이 스토어 계정에는 복원할 구매가 없습니다',
          de: 'Für dieses Store-Konto wurde kein früherer Kauf gefunden',
          fr: 'Aucun achat précédent trouvé pour ce compte',
          es: 'No hay compras anteriores en esta cuenta de la tienda',
          pt: 'Nenhuma compra anterior encontrada nesta conta da loja',
          it: 'Nessun acquisto precedente trovato per questo account',
        );
      }
    } finally {
      _restoring = false;
      restoring.value = false;
    }
  }

  @visibleForTesting
  void dispose() {
    _generation++;
    _sub?.cancel();
    _sub = null;
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    _inited = false;
    _available = false;
    _priceLoading = false;
    _lastPriceAttempt = null;
    _lastSilentSync = null;
    _cachedProduct = null;
    _hasPendingPurchase = false;
    _restoreDelivered = false;
    _restoreSawPending = false;
    _restoring = false;
    _silentSyncing = false;
    buying.value = false;
    restoring.value = false;
    price.value = null;
    notice.value = null;
  }
}

/// Surfaces purchase results (errors, pending, canceled, unlocked, restored) as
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
      title: Text(tr(
        zh: '恢复购买',
        en: 'Restore purchases',
        zht: '恢復購買',
        ja: '購入を復元',
        ko: '구매 복원',
        de: 'Käufe wiederherstellen',
        fr: 'Restaurer les achats',
        es: 'Restaurar compras',
        pt: 'Restaurar compras',
        it: 'Ripristina acquisti',
      )),
      subtitle: Text(tr(
        zh: '换机或重装后找回已购的 Pro',
        en: 'Recover Pro after a reinstall or new device',
        zht: '換機或重新安裝後找回已購買的 Pro',
        ja: '再インストールや機種変更の後に Pro を取り戻します',
        ko: '재설치나 기기 변경 후 Pro를 되찾습니다',
        de: 'Pro nach Neuinstallation oder auf neuem Gerät zurückholen',
        fr: 'Récupérer Pro après une réinstallation ou un nouvel appareil',
        es: 'Recupera Pro tras reinstalar o cambiar de dispositivo',
        pt: 'Recupere o Pro após reinstalar ou trocar de aparelho',
        it: 'Recupera Pro dopo una reinstallazione o su un nuovo dispositivo',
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
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
