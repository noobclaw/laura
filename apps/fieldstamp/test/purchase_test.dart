import 'dart:async';

import 'package:fieldstamp/core/l10n.dart';
import 'package:fieldstamp/core/purchase.dart';
import 'package:fieldstamp/tool/store.dart';
import 'package:fieldstamp/tool/ui/ds_widgets.dart' show DsButton;
import 'package:fieldstamp/tool/ui/paywall_screen.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

const _productId = 'com.noobclaw.fieldstamp.pro_unlock';
const _localPrice = r'NT$220.00';

Future<void> _withPlatform(
  TargetPlatform platform,
  Future<void> Function() run,
) async {
  try {
    debugDefaultTargetPlatformOverride = platform;
    await run();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

class _FakePurchaseBackend implements PurchaseBackend {
  final _stream = StreamController<List<PurchaseDetails>>.broadcast(sync: true);
  final queriedIds = <Set<String>>[];
  final completed = <PurchaseDetails>[];
  final boughtIds = <String>[];
  PurchaseDetails? restoreResult;
  Future<bool> Function()? onBuy;
  Future<void> Function()? onRestore;
  int restoreCalls = 0;
  int emptyPriceResponses = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _stream.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) async {
    queriedIds.add(Set.of(identifiers));
    if (queriedIds.length <= emptyPriceResponses) {
      return ProductDetailsResponse(
        productDetails: [],
        notFoundIDs: identifiers.toList(),
      );
    }
    return ProductDetailsResponse(
      productDetails: [
        ProductDetails(
          id: _productId,
          title: 'SiteStamp Pro',
          description: 'One-time purchase',
          price: _localPrice,
          rawPrice: 220,
          currencyCode: 'TWD',
        ),
      ],
      notFoundIDs: [],
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    boughtIds.add(purchaseParam.productDetails.id);
    return await onBuy?.call() ?? true;
  }

  @override
  Future<void> restorePurchases() async {
    restoreCalls++;
    final result = restoreResult;
    if (result != null) emit(result);
    await onRestore?.call();
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase);
  }

  void emit(PurchaseDetails purchase) => _stream.add([purchase]);

  Future<void> close() async {
    await _stream.close();
  }
}

PurchaseDetails _purchase(
  PurchaseStatus status, {
  bool needsCompletion = false,
  IAPError? error,
}) =>
    PurchaseDetails(
      productID: _productId,
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: '',
        source: 'google_play',
      ),
      transactionDate: null,
      status: status,
    )
      ..pendingCompletePurchase = needsCompletion
      ..error = error;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ps = PurchaseService.instance;
  late _FakePurchaseBackend backend;
  late FieldStampStore store;

  Future<void> init() => ps.init(
    onUnlocked: store.unlockPro,
    isPro: () => store.pro,
  );

  setUp(() {
    AppLanguage.override.value = 'en';
    backend = _FakePurchaseBackend();
    store = FieldStampStore();
    ps.backendOverride = backend;
    ps.retryDelaysSeconds = [];
    ps.restoreSettleDelay = Duration.zero;
  });

  tearDown(() async {
    AppLanguage.override.value = null;
    ps.dispose();
    store.dispose();
    await backend.close();
  });

  test('queries the Pro SKU and exposes the store price', () async {
    await init();

    expect(kProProductId, _productId);
    expect(backend.queriedIds, [{_productId}]);
    expect(ps.price.value, _localPrice);
    expect(termsText(), contains('https://play.google.com/intl/en_us/about/play-terms/'));
  });

  testWidgets('retries missing prices in the background', (tester) async {
    backend.emptyPriceResponses = 1;
    ps.retryDelaysSeconds = [2];

    await init();
    expect(backend.queriedIds, hasLength(1));
    expect(ps.price.value, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(backend.queriedIds, hasLength(2));
    expect(ps.price.value, _localPrice);
  });

  testWidgets('paywall buys Pro at the local price and closes', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final purchase = _purchase(PurchaseStatus.purchased, needsCompletion: true);
    final storeSheet = Completer<bool>();
    backend.onBuy = () => storeSheet.future;
    await init();

    try {
      await tester.pumpWidget(MaterialApp(
        builder: (_, child) => PurchaseNotices(child: child),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPaywall(context, store),
              child: const Text('Open paywall'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Open paywall'));
      await tester.pumpAndSettle();

      final unlock = find.text('Unlock Pro');
      await tester.scrollUntilVisible(unlock, 150);
      final unlockButton = find.ancestor(of: unlock, matching: find.byType(DsButton));
      await tester.ensureVisible(unlockButton);
      await tester.pumpAndSettle();
      expect(unlockButton.hitTestable(), findsOneWidget);
      expect(find.text(_localPrice), findsOneWidget);
      await tester.tap(unlockButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(ps.buying.value, isTrue);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(backend.boughtIds, [_productId]);
      await tester.tap(unlockButton);
      await tester.pump();
      expect(backend.boughtIds, [_productId]);

      backend.emit(purchase);
      storeSheet.complete(true);
      await tester.pumpAndSettle();

      expect(store.pro, isTrue);
      expect(ps.buying.value, isFalse);
      expect(backend.completed, [purchase]);
      expect(find.byType(PaywallScreen), findsNothing);
      expect(find.text('Open paywall'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('reports a canceled purchase and a store cancellation error', () async {
    await init();
    await Future<void>.delayed(Duration.zero);

    backend.emit(_purchase(PurchaseStatus.canceled));
    expect(ps.notice.value, 'Purchase canceled');
    expect(store.pro, isFalse);

    ps.notice.value = null;
    backend.emit(_purchase(
      PurchaseStatus.error,
      error: IAPError(source: 'google_play', code: 'user_canceled', message: ''),
    ));
    expect(ps.notice.value, 'Purchase canceled');
    expect(backend.completed, isEmpty);
  });

  test('pending payment is completed only after Play reports purchased', () async {
    await init();
    await Future<void>.delayed(Duration.zero);

    backend.emit(_purchase(PurchaseStatus.pending, needsCompletion: true));
    expect(ps.notice.value, 'Waiting for payment confirmation…');
    expect(store.pro, isFalse);
    expect(backend.completed, isEmpty);

    final paid = _purchase(PurchaseStatus.purchased, needsCompletion: true);
    backend.emit(paid);
    expect(store.pro, isTrue);
    expect(ps.notice.value, 'Pro unlocked — thank you!');
    expect(backend.completed, [paid]);
  });

  test('Android startup restores Pro after reinstall', () async {
    final restored = _purchase(PurchaseStatus.restored, needsCompletion: true);
    backend.restoreResult = restored;
    expect(store.pro, isFalse);

    await init();

    expect(backend.restoreCalls, 1);
    expect(store.pro, isTrue);
    expect(backend.completed, [restored]);
  });

  test('Android startup suppresses a duplicate welcome for an existing Pro', () async {
    store.unlockPro();
    backend.restoreResult = _purchase(PurchaseStatus.restored);

    await init();

    expect(backend.restoreCalls, 1);
    expect(ps.notice.value, isNull);
  });

  test('manual restore gives feedback for an empty store account', () async {
    await init();
    await ps.restore();

    expect(backend.restoreCalls, 2);
    expect(ps.restoring.value, isFalse);
    expect(store.pro, isFalse);
    expect(ps.notice.value, 'No previous purchase was found for this store account');
  });

  test('manual restore preserves a pending payment message', () async {
    await init();
    await Future<void>.delayed(Duration.zero);
    backend.restoreResult = _purchase(PurchaseStatus.pending, needsCompletion: true);

    await ps.restore();

    expect(ps.notice.value, 'Waiting for payment confirmation…');
    expect(ps.restoring.value, isFalse);
    expect(store.pro, isFalse);
    expect(backend.completed, isEmpty);
  });

  test('a timed-out restore re-enables the buttons', () async {
    await _withPlatform(TargetPlatform.iOS, () async {
      ps.restoreTimeout = const Duration(milliseconds: 10);
      final storeRequest = Completer<void>();
      backend.onRestore = () => storeRequest.future;
      await init();

      final restore = ps.restore();
      expect(ps.restoring.value, isTrue);
      await restore;

      expect(ps.restoring.value, isFalse);
      expect(ps.notice.value, 'Could not restore purchases');
      storeRequest.complete();
    });
  });

  test('already-owned Play billing error triggers a restore', () async {
    await init();
    await Future<void>.delayed(Duration.zero);
    final restored = _purchase(PurchaseStatus.restored, needsCompletion: true);
    backend.restoreResult = restored;
    backend.onBuy = () async {
      backend.emit(_purchase(
        PurchaseStatus.error,
        error: IAPError(
          source: 'google_play',
          code: 'purchase_error',
          message: 'BillingResponse.itemAlreadyOwned',
        ),
      ));
      return false;
    };

    await ps.buyPro();
    await Future<void>.delayed(Duration.zero);

    expect(backend.restoreCalls, 2);
    expect(store.pro, isTrue);
    expect(ps.notice.value, 'Pro restored — welcome back!');
    expect(backend.completed, [restored]);
    expect(ps.buying.value, isFalse);
    expect(ps.restoring.value, isFalse);
  });

  test('iOS does not request a startup restore and keeps the Apple EULA', () async {
    await _withPlatform(TargetPlatform.iOS, () async {
      backend.restoreResult = _purchase(PurchaseStatus.restored);

      await init();

      expect(backend.restoreCalls, 0);
      expect(store.pro, isFalse);
      expect(termsText(), contains('stdeula'));
    });
  });
}
