import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:orbit/core/l10n.dart';
import 'package:orbit/core/purchase.dart';
import 'package:orbit/tool/app_theme.dart';
import 'package:orbit/tool/store.dart';
import 'package:orbit/tool/ui/paywall_screen.dart';

class FakePlayBillingBackend implements PurchaseBackend {
  final StreamController<List<PurchaseDetails>> controller =
      StreamController<List<PurchaseDetails>>.broadcast();

  bool available = true;
  List<ProductDetails> products = <ProductDetails>[];
  List<PurchaseDetails> restoreQueue = <PurchaseDetails>[];
  List<PurchaseDetails> completed = <PurchaseDetails>[];
  List<PurchaseParam> buyCalls = <PurchaseParam>[];
  int queryCalls = 0;
  int restoreCalls = 0;
  bool launchResult = true;

  void Function(PurchaseParam param)? onBuy;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => controller.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    queryCalls++;
    final found =
        products.where((p) => identifiers.contains(p.id)).toList();
    final missing = identifiers
        .where((id) => !found.any((p) => p.id == id))
        .toList();
    return ProductDetailsResponse(
      productDetails: found,
      notFoundIDs: missing,
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    buyCalls.add(purchaseParam);
    onBuy?.call(purchaseParam);
    return launchResult;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restoreCalls++;
    if (restoreQueue.isNotEmpty) {
      controller.add(List<PurchaseDetails>.from(restoreQueue));
    }
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase);
  }

  Future<void> close() => controller.close();
}

ProductDetails _playProduct({String price = 'NT\$130.00'}) {
  return ProductDetails(
    id: kProProductId,
    title: 'Orbit Pro',
    description: 'Unlock Orbit Pro',
    price: price,
    rawPrice: 130.0,
    currencyCode: 'TWD',
    currencySymbol: 'NT\$',
  );
}

PurchaseDetails _playPurchase({
  required PurchaseStatus status,
  String productId = kProProductId,
  bool pendingComplete = true,
  IAPError? error,
}) {
  final p = PurchaseDetails(
    purchaseID: 'GPA.3312-4921-8810-10001',
    productID: productId,
    verificationData: PurchaseVerificationData(
      localVerificationData: '{"productId":"$productId"}',
      serverVerificationData: 'play-purchase-token',
      source: 'google_play',
    ),
    transactionDate: '1796980000000',
    status: status,
  )..pendingCompletePurchase = pendingComplete;
  if (error != null) p.error = error;
  return p;
}

Future<void> _withPlatform(
  TargetPlatform platform,
  Future<void> Function() body,
) async {
  debugDefaultTargetPlatformOverride = platform;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakePlayBillingBackend backend;
  final ps = PurchaseService.instance;

  setUp(() async {
    ps.dispose();
    backend = FakePlayBillingBackend();
    ps.backendOverride = backend;
    ps.retryDelaysSeconds = const [0];
    ps.restoreSettleDelay = const Duration(milliseconds: 20);
    ps.restoreTimeout = const Duration(seconds: 2);
    AppLanguage.override.value = 'en';
  });

  tearDown(() async {
    ps.dispose();
    await backend.close();
  });

  test('queries Google Play product ID and loads localized price', () async {
    await _withPlatform(TargetPlatform.android, () async {
      backend.products = [_playProduct(price: '€3,99')];
      var unlocked = false;

      await ps.init(onUnlocked: () => unlocked = true, isPro: () => unlocked);

      expect(kProProductId, 'com.noobclaw.orbit.pro_unlock');
      expect(backend.queryCalls, 1);
      expect(ps.price.value, '€3,99');
      // Silent startup check ran on Android and found no prior purchase.
      expect(backend.restoreCalls, 1);
      expect(unlocked, isFalse);
      expect(ps.notice.value, isNull);
    });
  });

  testWidgets(
    'paywall renders localized Google Play price, unlocks on purchase, acknowledges, and auto-closes',
    (tester) async {
      await _withPlatform(TargetPlatform.android, () async {
        backend.products = [_playProduct(price: 'NT\$130.00')];
        final store = OrbitStore()..loaded = true;

        await ps.init(
          onUnlocked: () => store.pro = true,
          isPro: () => store.pro,
        );

        backend.onBuy = (_) {
          backend.controller.add([
            _playPurchase(
              status: PurchaseStatus.purchased,
              pendingComplete: true,
            ),
          ]);
        };

        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(Brightness.dark),
            builder: (_, child) => PurchaseNotices(child: child),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showPaywall(ctx, store),
                    child: const Text('Open Paywall'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Paywall'));
        await tester.pumpAndSettle();

        expect(find.byType(PaywallScreen), findsOneWidget);
        expect(find.text('NT\$130.00'), findsOneWidget);
        expect(termsText(), contains('Google Play'));
        expect(termsText(), isNot(contains('stdeula')));

        await tester.tap(find.text('Unlock Pro'));
        await tester.pumpAndSettle();

        expect(backend.buyCalls, hasLength(1));
        expect(backend.buyCalls.single.productDetails.id, kProProductId);
        expect(store.pro, isTrue);
        expect(backend.completed, hasLength(1));
        expect(find.byType(PaywallScreen), findsNothing);
        expect(find.text('Pro unlocked — thank you!'), findsOneWidget);
      });
    },
  );

  test('canceling Google Play billing sheet keeps free tier and notifies cleanly', () async {
    await _withPlatform(TargetPlatform.android, () async {
      backend.products = [_playProduct()];
      var pro = false;
      await ps.init(onUnlocked: () => pro = true, isPro: () => pro);

      backend.onBuy = (_) {
        backend.controller.add([
          _playPurchase(
            status: PurchaseStatus.canceled,
            pendingComplete: false,
          ),
        ]);
      };

      await ps.buyPro();
      await Future<void>.delayed(Duration.zero);

      expect(pro, isFalse);
      expect(ps.notice.value, 'Purchase canceled');
      expect(backend.completed, isEmpty);
    });
  });

  test('pending payment does not prematurely acknowledge or unlock until approved', () async {
    await _withPlatform(TargetPlatform.android, () async {
      backend.products = [_playProduct()];
      var pro = false;
      await ps.init(onUnlocked: () => pro = true, isPro: () => pro);

      // Slow test card: Google Play emits pending with unacknowledged flag.
      final pendingTx = _playPurchase(
        status: PurchaseStatus.pending,
        pendingComplete: true,
      );
      backend.onBuy = (_) => backend.controller.add([pendingTx]);

      await ps.buyPro();
      await Future<void>.delayed(Duration.zero);

      expect(pro, isFalse);
      expect(ps.notice.value, 'Waiting for payment confirmation…');
      // Must NOT call completePurchase while still PENDING on Google Play.
      expect(backend.completed, isEmpty);

      // Tapping Restore while payment is still pending must not claim "not found".
      backend.restoreQueue = [pendingTx];
      await ps.restore();
      expect(ps.notice.value, 'Waiting for payment confirmation…');
      expect(pro, isFalse);

      // Payment clears later -> unlocks Pro and acknowledges purchase.
      backend.controller.add([
        _playPurchase(
          status: PurchaseStatus.purchased,
          pendingComplete: true,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(pro, isTrue);
      expect(backend.completed, hasLength(1));
      expect(ps.notice.value, 'Pro unlocked — thank you!');
    });
  });

  test('reinstall recovery: silent Android startup, explicit restore, empty account, and itemAlreadyOwned', () async {
    await _withPlatform(TargetPlatform.android, () async {
      backend.products = [_playProduct()];

      // 1. Fresh reinstall where Google Play already holds the owned SKU:
      // silent startup sync restores Pro automatically and acknowledges if needed.
      var proAfterReinstall = false;
      backend.restoreQueue = [
        _playPurchase(
          status: PurchaseStatus.restored,
          pendingComplete: true,
        ),
      ];
      await ps.init(
        onUnlocked: () => proAfterReinstall = true,
        isPro: () => proAfterReinstall,
      );
      await Future<void>.delayed(Duration.zero);
      expect(proAfterReinstall, isTrue);
      expect(backend.completed, hasLength(1));

      // 2. Fresh account with NO prior purchase -> explicit restore gives clear answer.
      ps.dispose();
      ps.backendOverride = backend;
      ps.retryDelaysSeconds = const [0];
      ps.restoreSettleDelay = const Duration(milliseconds: 20);
      backend.restoreQueue = [];
      backend.completed.clear();
      var freshPro = false;
      await ps.init(onUnlocked: () => freshPro = true, isPro: () => freshPro);

      await ps.restore();
      expect(freshPro, isFalse);
      expect(
        ps.notice.value,
        'No previous purchase was found for this store account',
      );

      // 3. Returning user taps Unlock Pro and Play responds itemAlreadyOwned ->
      // automatically recovers entitlement instead of failing.
      backend.restoreQueue = [
        _playPurchase(
          status: PurchaseStatus.restored,
          pendingComplete: false,
        ),
      ];
      backend.onBuy = (_) {
        backend.controller.add([
          _playPurchase(
            status: PurchaseStatus.error,
            pendingComplete: false,
            error: IAPError(
              source: 'google_play',
              code: 'BillingResponse.itemAlreadyOwned',
              message: 'BillingResponse.itemAlreadyOwned',
            ),
          ),
        ]);
      };

      await ps.buyPro();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(freshPro, isTrue);
      expect(ps.notice.value, 'Pro restored — welcome back!');
    });
  });

  test('preserves iOS StoreKit behavior without silent startup restore prompt', () async {
    await _withPlatform(TargetPlatform.iOS, () async {
      backend.products = [_playProduct(price: '\$3.99')];
      var pro = false;
      await ps.init(onUnlocked: () => pro = true, isPro: () => pro);

      // iOS must NOT call restorePurchases() silently at cold launch.
      expect(backend.restoreCalls, 0);
      expect(ps.price.value, '\$3.99');
      expect(termsText(), contains('stdeula'));
    });
  });
}
