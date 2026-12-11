import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:in_app_purchase/in_app_purchase.dart';

import 'l10n.dart';

/// Every factory app sells exactly one non-consumable: the Pro unlock.
/// The product must exist in Play Console (and later App Store Connect)
/// under this id for every app.
// ⚠️ App Store 的商品 ID 全账号唯一(Play 是按 app 隔离)。每个新 app 必须用
// '<applicationId>.pro_unlock'(new_app.mjs 会替换);裸 'pro_unlock' 已被 remcard 占用。
const String kProProductId = 'com.noobclaw.daycount.pro_unlock';

abstract interface class PurchaseBackend {
  Stream<List<PurchaseDetails>> get purchaseStream;
  Future<bool> isAvailable();
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers);
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam});
  Future<void> completePurchase(PurchaseDetails purchase);
  Future<void> restorePurchases();
}

class _StorePurchaseBackend implements PurchaseBackend {
  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      InAppPurchase.instance.purchaseStream.map((purchases) {
        for (final purchase in purchases) {
          // The Android plugin marks queried purchases as restored even when
          // payment is pending. Play assigns the order ID after payment.
          if (purchase.verificationData.source == 'google_play' &&
              purchase.status == PurchaseStatus.restored &&
              (purchase.purchaseID?.isEmpty ?? true)) {
            purchase.status = PurchaseStatus.pending;
          }
        }
        return purchases;
      });

  @override
  Future<bool> isAvailable() => InAppPurchase.instance.isAvailable();

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) =>
      InAppPurchase.instance.queryProductDetails(identifiers);

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) =>
      InAppPurchase.instance.buyNonConsumable(purchaseParam: purchaseParam);

  @override
  Future<void> completePurchase(PurchaseDetails purchase) =>
      InAppPurchase.instance.completePurchase(purchase);

  @override
  Future<void> restorePurchases() => InAppPurchase.instance.restorePurchases();
}

class PurchaseService with WidgetsBindingObserver {
  PurchaseService._();
  static final PurchaseService instance = PurchaseService._();

  final ValueNotifier<String?> notice = ValueNotifier<String?>(null);
  final ValueNotifier<String?> price = ValueNotifier<String?>(null);
  final ValueNotifier<int> unlocked = ValueNotifier<int>(0);
  final ValueNotifier<bool> buying = ValueNotifier<bool>(false);
  final ValueNotifier<bool> restoring = ValueNotifier<bool>(false);

  @visibleForTesting
  PurchaseBackend? backendOverride;
  @visibleForTesting
  List<int> retryDelaysSeconds = const [2, 5, 10];
  @visibleForTesting
  Duration restoreSettleDelay = const Duration(seconds: 5);
  @visibleForTesting
  Duration restoreTimeout = const Duration(seconds: 15);

  final _storeBackend = _StorePurchaseBackend();
  PurchaseBackend get _backend => backendOverride ?? _storeBackend;

  VoidCallback? _onUnlocked;
  bool Function()? _isPro;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  ProductDetails? _product;
  Timer? _priceRetry;
  DateTime? _lastPriceAttempt;
  final Stopwatch _syncClock = Stopwatch();
  Future<void>? _silentSync;
  bool _available = false;
  bool _inited = false;
  bool _priceLoading = false;
  bool _restoring = false;
  bool _restoreDelivered = false;
  bool _restoreSawPending = false;
  bool _hasPendingPurchase = false;
  int _generation = 0;
  int _purchaseUpdates = 0;
  int _purchaseFailures = 0;

  bool get _silentSyncing => _silentSync != null;

  static bool get _isApple =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  static bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  String get _unavailableMsg => _isApple
      ? tr(
          zh: '应用商店不可用(请确认已登录 App Store)',
          en: 'Store unavailable (make sure you are signed in to the App Store)',
          zht: 'App Store 無法使用（請確認已登入 App Store）',
          ja: 'ストアを利用できません（App Store にサインインしているか確認してください）',
          ko: '스토어를 사용할 수 없습니다(App Store에 로그인했는지 확인하세요)',
          de: 'Store nicht verfügbar (bitte im App Store anmelden)',
          fr: 'Boutique indisponible (vérifiez que vous êtes connecté à l’App Store)',
          es: 'Tienda no disponible (comprueba que has iniciado sesión en el App Store)',
          pt: 'Loja indisponível (verifique se você entrou na App Store)',
          it: 'Store non disponibile (verifica di aver effettuato l’accesso all’App Store)',
        )
      : tr(
          zh: '应用商店不可用(需要从 Google Play 安装并登录)',
          en: 'Store unavailable (install via Google Play and sign in)',
          zht: '商店無法使用（需從 Google Play 安裝並登入）',
          ja: 'ストアを利用できません（Google Play からインストールしてサインインしてください）',
          ko: '스토어를 사용할 수 없습니다(Google Play에서 설치하고 로그인하세요)',
          de: 'Store nicht verfügbar (über Google Play installieren und anmelden)',
          fr: 'Boutique indisponible (installez via Google Play et connectez-vous)',
          es: 'Tienda no disponible (instala desde Google Play e inicia sesión)',
          pt: 'Loja indisponível (instale pelo Google Play e entre na conta)',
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
    final generation = _generation;
    WidgetsBinding.instance.addObserver(this);
    try {
      _sub = _backend.purchaseStream.listen(
        (purchases) {
          if (generation == _generation) _handlePurchases(purchases);
        },
        onError: (Object e) => debugPrint('purchase stream error: $e'),
      );
      if (!await _checkAvailable(generation) || generation != _generation) {
        return;
      }
      if (_isAndroid) unawaited(_syncAndroidPurchasesSilently());
      await _loadPrice(generation);
    } catch (e) {
      debugPrint('PurchaseService.init skipped: $e');
    }
  }

  Future<bool> _checkAvailable(int generation) async {
    if (generation != _generation) return false;
    if (_available) return true;
    final available = await _backend.isAvailable();
    if (generation != _generation) return false;
    if (available) _available = true;
    return _available;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_isAndroid) return;
    if (buying.value || !(_isPro?.call() ?? false) || _hasPendingPurchase) {
      unawaited(_syncAndroidPurchasesSilently());
    }
    if (buying.value) {
      final generation = _generation;
      final updates = _purchaseUpdates;
      scheduleMicrotask(() {
        // A Play purchase sheet can disappear without a stream event.
        if (generation == _generation &&
            updates == _purchaseUpdates &&
            buying.value) {
          _purchaseUpdates++;
          buying.value = false;
        }
      });
    }
  }

  Future<void> _syncAndroidPurchasesSilently() async {
    if (!_inited || _silentSyncing || _restoring) return;
    if (_syncClock.isRunning && _syncClock.elapsed < const Duration(seconds: 10)) {
      return;
    }
    _syncClock
      ..reset()
      ..start();
    final generation = _generation;
    final sync = _restoreSilently(generation);
    _silentSync = sync;
    try {
      await sync;
    } finally {
      if (generation == _generation) _silentSync = null;
    }
  }

  Future<void> _restoreSilently(int generation) async {
    try {
      if (await _checkAvailable(generation) && generation == _generation) {
        await _backend.restorePurchases().timeout(restoreTimeout);
      }
    } catch (e) {
      debugPrint('Android purchase sync failed: $e');
    }
  }

  Future<ProductDetails?> _queryProduct(int generation) async {
    final response = await _backend.queryProductDetails({kProProductId});
    if (generation != _generation) return null;
    final product = response.productDetails
        .where((product) => product.id == kProProductId)
        .firstOrNull;
    if (product != null) {
      _product = product;
      _priceRetry?.cancel();
      _priceRetry = null;
      price.value = product.price;
    }
    return product;
  }

  Future<void> _loadPrice(int generation, [int retry = 0]) async {
    if (generation != _generation || _product != null || _priceLoading) return;
    _priceLoading = true;
    _lastPriceAttempt = DateTime.now();
    try {
      await _queryProduct(generation);
    } catch (e) {
      debugPrint('price lookup failed: $e');
    } finally {
      if (generation == _generation) {
        _priceLoading = false;
        if (_product == null && retry < retryDelaysSeconds.length) {
          _priceRetry = Timer(Duration(seconds: retryDelaysSeconds[retry]), () {
            _priceRetry = null;
            unawaited(_loadPrice(generation, retry + 1));
          });
        }
      }
    }
  }

  Future<void> ensurePrice() async {
    if (!_inited || _product != null || _priceLoading || _priceRetry != null) {
      return;
    }
    final now = DateTime.now();
    final last = _lastPriceAttempt;
    if (last != null && now.difference(last) < const Duration(seconds: 20)) {
      return;
    }
    _lastPriceAttempt = now;
    final generation = _generation;
    try {
      if (await _checkAvailable(generation)) await _loadPrice(generation);
    } catch (e) {
      debugPrint('ensurePrice failed: $e');
    }
  }

  void _handlePurchases(List<PurchaseDetails> purchases) {
    for (final p in purchases) {
      final isProProduct = p.productID == kProProductId;
      final hasNoProduct = p.productID.isEmpty;
      final silent = _silentSyncing && !_restoring;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (!isProProduct) {
            // The Android plugin can emit an empty successful billing result.
            if (hasNoProduct && p.status == PurchaseStatus.purchased) {
              _purchaseUpdates++;
              buying.value = false;
            }
            break;
          }
          _purchaseUpdates++;
          _hasPendingPurchase = false;
          final alreadyPro = _isPro?.call() ?? false;
          final restored = p.status == PurchaseStatus.restored || _restoring;
          if (restored) _restoreDelivered = true;
          _onUnlocked?.call();
          unlocked.value++;
          if (!silent || !alreadyPro) {
            notice.value = restored ? _restoredMsg : _unlockedMsg;
          }
          buying.value = false;
        case PurchaseStatus.pending:
          if (!isProProduct) break;
          _purchaseUpdates++;
          _hasPendingPurchase = true;
          if (_restoring) _restoreSawPending = true;
          if (!silent) notice.value = _pendingMsg;
          buying.value = false;
        case PurchaseStatus.canceled:
          if (isProProduct || hasNoProduct) _cancelPurchase(silent);
        case PurchaseStatus.error:
          if (!isProProduct && !hasNoProduct) break;
          final error = p.error;
          if (_isCanceled(error?.code, error?.message)) {
            _cancelPurchase(silent);
          } else {
            _purchaseUpdates++;
            if (_isAlreadyOwned(error?.code, error?.message)) {
              unawaited(_restore(emptyNotice: _purchaseFailedMsg, fromBuy: true));
            } else if (!silent) {
              _purchaseFailures++;
              notice.value = _friendlyError(error?.message);
            }
            buying.value = false;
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
    } catch (e) {
      debugPrint('completePurchase failed: $e');
    }
  }

  void _cancelPurchase(bool silent) {
    _purchaseUpdates++;
    if (!silent) _purchaseFailures++;
    _hasPendingPurchase = false;
    if (!silent) notice.value = _canceledMsg;
    buying.value = false;
  }

  static bool _isCanceled(String? code, String? message) =>
      RegExp(r'userCanceled|user_canceled|user_cancelled|payment_cancelled|purchase_cancelled',
              caseSensitive: false)
          .hasMatch('$code $message');

  static bool _isAlreadyOwned(String? code, String? message) =>
      code == '7' ||
      RegExp(r'itemAlreadyOwned|item_already_owned', caseSensitive: false)
          .hasMatch('$code $message');

  String _friendlyError(String? message) {
    final value = message?.trim() ?? '';
    final lower = value.toLowerCase();
    return value.isEmpty ||
            lower.startsWith('billingresponse.') ||
            lower.startsWith('storekit_')
        ? _purchaseFailedMsg
        : value;
  }

  Future<void> buyPro() async {
    if (buying.value || _restoring || (_isPro?.call() ?? false)) return;
    buying.value = true;
    final generation = _generation;
    final updates = ++_purchaseUpdates;
    var launched = false;
    try {
      await _silentSync;
      if (generation != _generation || updates != _purchaseUpdates) return;
      final available = await _checkAvailable(generation);
      if (generation != _generation || updates != _purchaseUpdates) return;
      if (!available) {
        notice.value = _unavailableMsg;
        return;
      }
      final product = _product ?? await _queryProduct(generation);
      if (generation != _generation || updates != _purchaseUpdates) return;
      if (product == null) {
        notice.value = _productUnavailableMsg;
        return;
      }
      launched = await _backend.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
      if (generation != _generation || updates != _purchaseUpdates) return;
      if (!launched) {
        // Play may return false without exposing the immediate billing code.
        if (_isAndroid) {
          await _restore(emptyNotice: _purchaseFailedMsg, fromBuy: true);
        } else {
          notice.value = _purchaseFailedMsg;
        }
      }
    } catch (e) {
      if (generation != _generation || updates != _purchaseUpdates) return;
      final code = switch (e) {
        PlatformException() => e.code,
        _ => null,
      };
      final message = e.toString();
      if (_isAlreadyOwned(code, message)) {
        await _restore(emptyNotice: _purchaseFailedMsg, fromBuy: true);
      } else if (_isCanceled(code, message)) {
        _cancelPurchase(false);
      } else {
        debugPrint('buyPro failed: $e');
        notice.value = _purchaseFailedMsg;
      }
    } finally {
      if (generation == _generation &&
          updates == _purchaseUpdates &&
          !launched) {
        buying.value = false;
      }
    }
  }

  Future<void> restore() => _restore();

  Future<void> _restore({String? emptyNotice, bool fromBuy = false}) async {
    if (_restoring || (buying.value && !fromBuy)) return;
    _restoring = true;
    restoring.value = true;
    _restoreDelivered = false;
    _restoreSawPending = _hasPendingPurchase;
    final generation = _generation;
    final failures = _purchaseFailures;
    try {
      await _silentSync;
      if (_restoreDelivered || generation != _generation) return;
      final available = await _checkAvailable(generation);
      if (generation != _generation) return;
      if (!available) {
        notice.value = _restoreSawPending ? _pendingMsg : _unavailableMsg;
        return;
      }
      await _backend.restorePurchases().timeout(restoreTimeout);
      if (generation != _generation || _restoreDelivered) return;
      if (!_restoreSawPending) {
        await Future<void>.delayed(restoreSettleDelay);
      }
      if (generation == _generation &&
          !_restoreDelivered &&
          _purchaseFailures == failures) {
        notice.value = _restoreSawPending
            ? _pendingMsg
            : emptyNotice ?? _noPurchaseMsg;
      }
    } catch (e) {
      debugPrint('restore failed: $e');
      if (generation == _generation &&
          !_restoreDelivered &&
          _purchaseFailures == failures) {
        notice.value = _restoreSawPending
            ? _pendingMsg
            : emptyNotice ?? _restoreFailedMsg;
      }
    } finally {
      if (generation == _generation) {
        _restoring = false;
        restoring.value = false;
      }
    }
  }

  @visibleForTesting
  void dispose() {
    _generation++;
    if (_inited) WidgetsBinding.instance.removeObserver(this);
    unawaited(_sub?.cancel());
    _sub = null;
    _priceRetry?.cancel();
    _priceRetry = null;
    _onUnlocked = null;
    _isPro = null;
    _product = null;
    _lastPriceAttempt = null;
    _syncClock
      ..stop()
      ..reset();
    _silentSync = null;
    _available = false;
    _inited = false;
    _priceLoading = false;
    _restoring = false;
    _restoreDelivered = false;
    _restoreSawPending = false;
    _hasPendingPurchase = false;
    _purchaseUpdates = 0;
    _purchaseFailures = 0;
    backendOverride = null;
    retryDelaysSeconds = const [2, 5, 10];
    restoreSettleDelay = const Duration(seconds: 5);
    restoreTimeout = const Duration(seconds: 15);
    unlocked.value = 0;
    price.value = null;
    notice.value = null;
    buying.value = false;
    restoring.value = false;
  }

  String get _restoredMsg => tr(
    zh: '已恢复 Pro,欢迎回来!',
    en: 'Pro restored — welcome back!',
    zht: '已恢復 Pro，歡迎回來！',
    ja: 'Pro を復元しました。おかえりなさい！',
    ko: 'Pro를 복원했습니다. 다시 오신 걸 환영해요!',
    de: 'Pro wiederhergestellt – willkommen zurück!',
    fr: 'Pro restauré — bon retour !',
    es: 'Pro restaurado: ¡bienvenido de nuevo!',
    pt: 'Pro restaurado — que bom ter você de volta!',
    it: 'Pro ripristinato: bentornato!',
  );

  String get _unlockedMsg => tr(
    zh: 'Pro 已解锁,感谢支持!',
    en: 'Pro unlocked — thank you!',
    zht: 'Pro 已解鎖，感謝支持！',
    ja: 'Pro を解除しました。ありがとうございます！',
    ko: 'Pro가 잠금 해제되었습니다. 감사합니다!',
    de: 'Pro freigeschaltet – danke!',
    fr: 'Pro débloqué — merci !',
    es: 'Pro desbloqueado: ¡gracias!',
    pt: 'Pro desbloqueado — obrigado!',
    it: 'Pro sbloccato: grazie!',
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
    pt: 'Falha na compra, tente novamente',
    it: 'Acquisto non riuscito, riprova',
  );

  String get _pendingMsg => tr(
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

  String get _productUnavailableMsg => tr(
    zh: '商品暂不可用,请稍后重试',
    en: 'Product not available yet, please try again later',
    zht: '商品暫時無法購買，請稍後再試',
    ja: 'この商品はまだ購入できません。しばらくしてからお試しください',
    ko: '상품을 아직 구매할 수 없습니다. 잠시 후 다시 시도해 주세요',
    de: 'Produkt noch nicht verfügbar, bitte später erneut versuchen',
    fr: 'Produit pas encore disponible, réessayez plus tard',
    es: 'El producto aún no está disponible; inténtalo más tarde',
    pt: 'Produto ainda indisponível, tente mais tarde',
    it: 'Prodotto non ancora disponibile, riprova più tardi',
  );

  String get _restoreFailedMsg => tr(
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

  String get _noPurchaseMsg => tr(
    zh: '这个商店账号下没有找到可恢复的购买',
    en: 'No previous purchase was found for this store account',
    zht: '這個商店帳號下沒有找到可恢復的購買',
    ja: 'このストアアカウントには復元できる購入がありません',
    ko: '이 스토어 계정에서 복원할 구매를 찾지 못했습니다',
    de: 'Für dieses Store-Konto wurde kein früherer Kauf gefunden',
    fr: 'Aucun achat précédent trouvé pour ce compte',
    es: 'No se encontró ninguna compra anterior en esta cuenta',
    pt: 'Nenhuma compra anterior encontrada nesta conta',
    it: 'Nessun acquisto precedente trovato per questo account',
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
        ja: '再インストールや機種変更後に Pro を復元',
        ko: '재설치하거나 새 기기에서 Pro 되찾기',
        de: 'Pro nach Neuinstallation oder auf neuem Gerät zurückholen',
        fr: 'Récupérer Pro après une réinstallation ou un nouvel appareil',
        es: 'Recupera Pro tras reinstalar o en un dispositivo nuevo',
        pt: 'Recupere o Pro após reinstalar ou num aparelho novo',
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
