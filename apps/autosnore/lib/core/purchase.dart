import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'l10n.dart';

/// Every factory app sells exactly one non-consumable: the Pro unlock.
/// The product must exist in Play Console (and later App Store Connect)
/// under this id for every app.
// ⚠️ App Store 的商品 ID 全账号唯一(Play 是按 app 隔离)。每个新 app 必须用
// '<applicationId>.pro_unlock'(new_app.mjs 会替换);裸 'pro_unlock' 已被 remcard 占用。
const String kProProductId = 'com.noobclaw.autosnore.pro_unlock';

abstract interface class PurchaseBackend {
  Stream<List<PurchaseDetails>> get purchaseStream;
  Future<bool> isAvailable();
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids);
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam});
  Future<void> restorePurchases();
  Future<void> completePurchase(PurchaseDetails purchase);
}

class _StoreBackend implements PurchaseBackend {
  InAppPurchase get _store => InAppPurchase.instance;
  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _store.purchaseStream;
  @override
  Future<bool> isAvailable() => _store.isAvailable();
  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) =>
      _store.queryProductDetails(ids);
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
  static final instance = PurchaseService._();
  final notice = ValueNotifier<String?>(null);
  final price = ValueNotifier<String?>(null);
  final unlocked = ValueNotifier<int>(0);
  final buying = ValueNotifier<bool>(false);
  final restoring = ValueNotifier<bool>(false);

  static const _retryDelays = [2, 5, 10];
  static const _settleDelay = Duration(seconds: 5);
  static const _timeout = Duration(seconds: 15);

  @visibleForTesting
  PurchaseBackend? backendOverride;
  @visibleForTesting
  List<int> retryDelaysSeconds = _retryDelays;
  @visibleForTesting
  Duration restoreSettleDelay = _settleDelay;
  @visibleForTesting
  Duration restoreTimeout = _timeout;

  final PurchaseBackend _store = _StoreBackend();
  PurchaseBackend get _backend => backendOverride ?? _store;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  VoidCallback? _onUnlocked;
  bool Function()? _isPro;
  int _generation = 0;
  bool _inited = false;
  bool _available = false;
  bool _hasPendingPurchase = false;
  bool _restoreDelivered = false;
  bool _restoreSawPending = false;
  bool _restoreFailed = false;
  int _purchaseUpdates = 0;
  bool get _silentSyncing => _sync != null;
  Future<void>? _sync;
  bool _priceLoading = false;
  Timer? _priceRetry;
  DateTime? _lastPriceAttempt;
  DateTime? _lastSync;

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;
  bool get _isApple => defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  String get _unavailableMsg => _isApple
      ? tr(
          zh: '应用商店不可用(请确认已登录 App Store)',
          en: 'Store unavailable (make sure you are signed in to the App Store)',
          zht: 'App Store 無法使用（請確認已登入 App Store）',
          ja: 'ストアを利用できません（App Store にサインインしているか確認してください）',
          ko: '스토어를 사용할 수 없습니다(App Store에 로그인되어 있는지 확인하세요)',
          de: 'Store nicht verfügbar (prüfe, ob du im App Store angemeldet bist)',
          fr: 'Store indisponible (vérifiez que vous êtes connecté à l’App Store)',
          es: 'Tienda no disponible (comprueba que has iniciado sesión en el App Store)',
          pt: 'Loja indisponível (verifique se você está conectado à App Store)',
          it: 'Store non disponibile (verifica di aver effettuato l’accesso all’App Store)',
        )
      : tr(
          zh: '应用商店不可用(需要从 Google Play 安装并登录)',
          en: 'Store unavailable (install via Google Play and sign in)',
          zht: '應用程式商店無法使用（需要從 Google Play 安裝並登入）',
          ja: 'ストアを利用できません（Google Play からインストールしてサインインしてください）',
          ko: '스토어를 사용할 수 없습니다(Google Play에서 설치하고 로그인하세요)',
          de: 'Store nicht verfügbar (über Google Play installieren und anmelden)',
          fr: 'Store indisponible (installez via Google Play et connectez-vous)',
          es: 'Tienda no disponible (instala desde Google Play e inicia sesión)',
          pt: 'Loja indisponível (instale pelo Google Play e faça login)',
          it: 'Store non disponibile (installa da Google Play ed effettua l’accesso)',
        );

  Future<void> init({
    required VoidCallback onUnlocked,
    bool Function()? isPro,
  }) async {
    _onUnlocked = onUnlocked;
    _isPro = isPro;
    if (_inited) return;
    _inited = true;
    WidgetsBinding.instance.addObserver(this);
    final generation = _generation;
    try {
      _sub = _backend.purchaseStream.listen(
        (purchases) => unawaited(_handlePurchases(purchases, generation)),
        onError: (Object error) => debugPrint('purchase stream error: $error'),
      );
      if (!await _checkAvailable(generation) || generation != _generation) return;
      if (_isAndroid) unawaited(_syncAndroidPurchasesSilently());
      if (!_priceLoading && price.value == null) await _loadPrice(generation);
    } catch (error) {
      debugPrint('PurchaseService.init skipped: $error');
    }
  }

  Future<bool> _checkAvailable(int generation) async {
    if (generation != _generation) return false;
    if (_available) return true;
    final available = await _backend.isAvailable();
    if (generation != _generation) return false;
    return _available = available;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_isAndroid ||
        (_isPro?.call() == true && !_hasPendingPurchase)) {
      return;
    }
    final last = _lastSync;
    if (last == null ||
        DateTime.now().difference(last) >= const Duration(seconds: 10)) {
      unawaited(_syncAndroidPurchasesSilently());
    }
  }

  Future<void> _syncAndroidPurchasesSilently() async {
    if (!_inited || _silentSyncing || buying.value || restoring.value) return;
    final generation = _generation;
    _lastSync = DateTime.now();
    _sync = _runSilentSync(generation);
    try {
      await _sync;
    } catch (error) {
      debugPrint('Android purchase sync failed: $error');
    } finally {
      if (generation == _generation) _sync = null;
    }
  }

  Future<void> _runSilentSync(int generation) async {
    if (await _checkAvailable(generation).timeout(restoreTimeout) &&
        generation == _generation) {
      await _backend.restorePurchases().timeout(restoreTimeout);
    }
  }

  Future<ProductDetails?> _queryProduct() async {
    final response = await _backend.queryProductDetails({kProProductId});
    for (final product in response.productDetails) {
      if (product.id == kProProductId) return product;
    }
    return null;
  }

  Future<void> _loadPrice(int generation, [int retry = 0]) async {
    if (generation != _generation) return;
    _priceLoading = true;
    _lastPriceAttempt = DateTime.now();
    ProductDetails? product;
    try {
      product = await _queryProduct();
    } catch (error) {
      debugPrint('price lookup failed: $error');
    }
    if (generation != _generation) return;
    if (product != null) {
      _priceLoading = false;
      price.value = product.price;
    } else if (retry < retryDelaysSeconds.length) {
      _priceRetry = Timer(Duration(seconds: retryDelaysSeconds[retry]), () {
        _priceRetry = null;
        unawaited(_loadPrice(generation, retry + 1));
      });
    } else {
      _priceLoading = false;
    }
  }

  Future<void> ensurePrice() async {
    if (price.value != null || _priceLoading) return;
    final last = _lastPriceAttempt;
    if (last != null && DateTime.now().difference(last) < const Duration(seconds: 20)) {
      return;
    }
    final generation = _generation;
    try {
      if (await _checkAvailable(generation) && generation == _generation &&
          !_priceLoading && price.value == null) {
        await _loadPrice(generation);
      }
    } catch (error) {
      debugPrint('ensurePrice failed: $error');
    }
  }

  Future<void> _handlePurchases(
    List<PurchaseDetails> purchases,
    int generation,
  ) async {
    final silent = _silentSyncing;
    final backend = _backend;
    for (final p in purchases) {
      if (generation != _generation) return;
      if (p.productID != kProProductId) continue;
      _purchaseUpdates++;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _hasPendingPurchase = false;
          final isRestore = p.status == PurchaseStatus.restored || restoring.value;
          if (isRestore) _restoreDelivered = true;
          final alreadyPro = _isPro?.call() ?? false;
          _onUnlocked?.call();
          unlocked.value++;
          if (!silent || !alreadyPro) {
            notice.value = isRestore ? _restored : _unlocked;
          }
        case PurchaseStatus.canceled:
          _handleCanceled(silent);
        case PurchaseStatus.pending:
          _hasPendingPurchase = true;
          if (restoring.value) _restoreSawPending = true;
          if (!silent) notice.value = _pending;
        case PurchaseStatus.error:
          _hasPendingPurchase = false;
          final code = p.error?.code.trim() ?? '';
          final message = (p.error?.message ?? '').trim();
          if (_isCancellation(code, message)) {
            _handleCanceled(silent);
          } else if (_isAlreadyOwned(code, message)) {
            if (!silent) unawaited(_restorePurchases());
          } else {
            if (restoring.value) _restoreFailed = true;
            if (!silent) {
              notice.value = message.isEmpty ||
                      message.startsWith('BillingResponse.') ||
                      message.startsWith('storekit_')
                  ? _purchaseFailed
                  : message;
            }
          }
      }

      if (generation != _generation) return;
      if (p.pendingCompletePurchase && p.status != PurchaseStatus.pending) {
        try {
          await backend.completePurchase(p);
        } catch (error) {
          debugPrint('completePurchase failed: $error');
        }
      }
    }
  }

  bool _isCancellation(String code, String message) =>
      _matchesError(code, message, const [
        'usercanceled',
        'usercancelled',
        'paymentcancelled',
        'purchasecancelled',
      ]);

  bool _isAlreadyOwned(String code, String message) =>
      code == '7' || _matchesError(code, message, const ['itemalreadyowned']);

  bool _matchesError(String code, String message, List<String> names) {
    final separators = RegExp(r'[^a-z0-9]');
    final normalizedCode = code.toLowerCase().replaceAll(separators, '');
    final normalizedMessage = message.toLowerCase().replaceAll(separators, '');
    return names.any((name) =>
        normalizedCode == name ||
        normalizedCode == 'billingresponse$name' ||
        normalizedMessage == name ||
        normalizedMessage.startsWith('billingresponse$name'));
  }

  void _handleCanceled(bool silent) {
    _hasPendingPurchase = false;
    if (restoring.value) _restoreFailed = true;
    if (!silent) notice.value = _canceled;
  }

  Future<void> buyPro() async {
    if (buying.value || restoring.value || _isPro?.call() == true) return;
    final generation = _generation;
    buying.value = true;
    try {
      await _sync;
      if (generation != _generation || _isPro?.call() == true) return;
      final available = await _checkAvailable(generation);
      if (generation != _generation) return;
      if (!available) {
        notice.value = _unavailableMsg;
        return;
      }
      final product = await _queryProduct();
      if (generation != _generation) return;
      if (product == null) {
        notice.value = _productUnavailable;
        return;
      }
      final updatesBeforeLaunch = _purchaseUpdates;
      final launched = await _backend.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
      if (!launched && generation == _generation &&
          _purchaseUpdates == updatesBeforeLaunch) {
        notice.value = _purchaseFailed;
      }
    } on PlatformException catch (error) {
      if (generation != _generation) return;
      final message = error.message ?? '';
      if (_isAlreadyOwned(error.code, message)) {
        unawaited(_restorePurchases());
      } else if (_isCancellation(error.code, message)) {
        _handleCanceled(false);
      } else {
        notice.value = _purchaseFailed;
      }
    } catch (error) {
      debugPrint('buyPro failed: $error');
      if (generation == _generation) notice.value = _purchaseFailed;
    } finally {
      if (generation == _generation) buying.value = false;
    }
  }

  Future<void> restore() async {
    if (buying.value) return;
    await _restorePurchases();
  }

  Future<void> _restorePurchases() async {
    if (restoring.value) return;
    final generation = _generation;
    final elapsed = Stopwatch()..start();
    final timeout = restoreTimeout;
    Duration remaining() => timeout - elapsed.elapsed;
    restoring.value = true;
    _restoreDelivered = false;
    _restoreSawPending = false;
    _restoreFailed = false;
    try {
      await _sync?.timeout(remaining());
      if (generation != _generation) return;
      final available = await _checkAvailable(generation).timeout(remaining());
      if (generation != _generation) return;
      if (!available) {
        notice.value = _unavailableMsg;
        return;
      }
      notice.value = _looking;
      await _backend.restorePurchases().timeout(remaining());
      if (generation == _generation && !_restoreDelivered &&
          !_restoreSawPending && !_restoreFailed) {
        final settle = restoreSettleDelay;
        if (settle > remaining()) {
          await Future<void>.delayed(remaining());
          throw TimeoutException('Settling purchase updates timed out', timeout);
        }
        await Future<void>.delayed(settle);
        if (generation == _generation && !_restoreDelivered &&
            !_restoreSawPending && !_restoreFailed) {
          notice.value = _noPrevious;
        }
      }
    } catch (error) {
      debugPrint('restore failed: $error');
      if (generation == _generation && !_restoreDelivered && !_restoreSawPending) {
        notice.value = _restoreError;
      }
    } finally {
      if (generation == _generation) restoring.value = false;
    }
  }

  String get _restored => tr(
    zh: '已恢复 Pro,欢迎回来!',
    en: 'Pro restored — welcome back!',
    zht: '已恢復 Pro，歡迎回來！',
    ja: 'Pro を復元しました。おかえりなさい！',
    ko: 'Pro를 복원했습니다. 다시 오신 것을 환영합니다!',
    de: 'Pro wiederhergestellt – willkommen zurück!',
    fr: 'Pro restauré, bon retour\u00A0!',
    es: '¡Pro restaurado! Bienvenido de nuevo.',
    pt: 'Pro restaurado. Que bom ter você de volta!',
    it: 'Pro ripristinato, bentornato!',
  );

  String get _unlocked => tr(
    zh: 'Pro 已解锁,感谢支持!',
    en: 'Pro unlocked — thank you!',
    zht: 'Pro 已解鎖，感謝支持！',
    ja: 'Pro のロックを解除しました。ありがとうございます！',
    ko: 'Pro가 잠금 해제되었습니다. 감사합니다!',
    de: 'Pro freigeschaltet – danke!',
    fr: 'Pro débloqué, merci\u00A0!',
    es: '¡Pro desbloqueado, gracias!',
    pt: 'Pro desbloqueado. Obrigado!',
    it: 'Pro sbloccato, grazie!',
  );

  String get _purchaseFailed => tr(
    zh: '购买失败,请稍后重试',
    en: 'Purchase failed, please try again',
    zht: '購買失敗，請稍後再試',
    ja: '購入できませんでした。もう一度お試しください',
    ko: '구매하지 못했습니다. 다시 시도하세요',
    de: 'Kauf fehlgeschlagen, bitte erneut versuchen',
    fr: 'Échec de l’achat, veuillez réessayer',
    es: 'No se pudo completar la compra; inténtalo de nuevo',
    pt: 'Falha na compra. Tente novamente',
    it: 'Acquisto non riuscito, riprova',
  );

  String get _pending => tr(
    zh: '等待支付确认…',
    en: 'Waiting for payment confirmation…',
    zht: '等待付款確認…',
    ja: '支払いの確認を待っています…',
    ko: '결제 확인을 기다리는 중…',
    de: 'Warte auf Zahlungsbestätigung …',
    fr: 'En attente de la confirmation du paiement…',
    es: 'Esperando la confirmación del pago…',
    pt: 'Aguardando a confirmação do pagamento…',
    it: 'In attesa della conferma del pagamento…',
  );

  String get _productUnavailable => tr(
    zh: '商品暂不可用,请稍后重试',
    en: 'Product not available yet, please try again later',
    zht: '商品暫時無法使用，請稍後再試',
    ja: 'この商品はまだ利用できません。しばらくしてからお試しください',
    ko: '아직 상품을 사용할 수 없습니다. 잠시 후 다시 시도하세요',
    de: 'Produkt noch nicht verfügbar, bitte später erneut versuchen',
    fr: 'Produit pas encore disponible, réessayez plus tard',
    es: 'El producto aún no está disponible; inténtalo más tarde',
    pt: 'Produto ainda indisponível. Tente novamente mais tarde',
    it: 'Prodotto non ancora disponibile, riprova più tardi',
  );

  String get _looking => tr(
    zh: '正在查找已购记录…',
    en: 'Looking for past purchases…',
    zht: '正在尋找購買記錄…',
    ja: '過去の購入を確認しています…',
    ko: '이전 구매 내역을 찾는 중…',
    de: 'Suche nach früheren Käufen …',
    fr: 'Recherche des achats précédents…',
    es: 'Buscando compras anteriores…',
    pt: 'Procurando compras anteriores…',
    it: 'Ricerca degli acquisti precedenti…',
  );

  String get _restoreError => tr(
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

  String get _noPrevious => tr(
    zh: '这个商店账号下没有找到可恢复的购买',
    en: 'No previous purchase was found for this store account',
    zht: '這個商店帳號下找不到可恢復的購買',
    ja: 'このストアアカウントには復元できる購入がありません',
    ko: '이 스토어 계정에서 복원할 구매를 찾지 못했습니다',
    de: 'Für dieses Store-Konto wurde kein früherer Kauf gefunden',
    fr: 'Aucun achat précédent trouvé pour ce compte',
    es: 'No se encontró ninguna compra anterior en esta cuenta',
    pt: 'Nenhuma compra anterior encontrada nesta conta',
    it: 'Nessun acquisto precedente trovato per questo account',
  );

  String get _canceled => tr(
    zh: '购买已取消',
    en: 'Purchase canceled',
    zht: '購買已取消',
    ja: '購入がキャンセルされました',
    ko: '구매가 취소되었습니다',
    de: 'Kauf abgebrochen',
    fr: 'Achat annulé',
    es: 'Compra cancelada',
    pt: 'Compra cancelada',
    it: 'Acquisto annullato',
  );

  @visibleForTesting
  void dispose() {
    _generation++;
    unawaited(_sub?.cancel());
    if (_inited) WidgetsBinding.instance.removeObserver(this);
    _priceRetry?.cancel();
    _sub = null;
    _onUnlocked = null;
    _isPro = null;
    _inited = false;
    _available = false;
    _hasPendingPurchase = false;
    _restoreDelivered = false;
    _restoreSawPending = false;
    _restoreFailed = false;
    _sync = null;
    _priceLoading = false;
    _priceRetry = null;
    _lastPriceAttempt = null;
    _lastSync = null;
    _purchaseUpdates = 0;
    backendOverride = null;
    retryDelaysSeconds = _retryDelays;
    restoreSettleDelay = _settleDelay;
    restoreTimeout = _timeout;
    price.value = null;
    notice.value = null;
    buying.value = false;
    restoring.value = false;
    unlocked.value = 0;
  }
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
      title: Text(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti')),
      subtitle: Text(tr(
        zh: '换机或重装后找回已购的 Pro',
        en: 'Recover Pro after a reinstall or new device',
        zht: '換機或重新安裝後找回已購買的 Pro',
        ja: '再インストールや機種変更の後に Pro を復元',
        ko: '재설치하거나 기기를 바꾼 뒤 Pro 복원',
        de: 'Pro nach Neuinstallation oder Gerätewechsel zurückholen',
        fr: 'Récupérer Pro après une réinstallation ou un nouvel appareil',
        es: 'Recupera Pro tras reinstalar o cambiar de dispositivo',
        pt: 'Recupere o Pro após reinstalar ou trocar de aparelho',
        it: 'Recupera Pro dopo una reinstallazione o un nuovo dispositivo',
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
