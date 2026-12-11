import 'dart:async';

import 'package:autosnore/core/l10n.dart';
import 'package:autosnore/core/purchase.dart';
import 'package:autosnore/tool/app_theme.dart';
import 'package:autosnore/tool/store.dart';
import 'package:autosnore/tool/ui/paywall_screen.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

const _productId = 'com.noobclaw.autosnore.pro_unlock';

class _FakeBackend implements PurchaseBackend {
  final _events = StreamController<List<PurchaseDetails>>.broadcast();
  final queries = <Set<String>>[];
  final completed = <PurchaseDetails>[];
  final product = ProductDetails(
    id: _productId,
    title: 'AutoSnore Pro',
    description: 'One-time purchase',
    price: 'NT\$130.00',
    rawPrice: 130,
    currencyCode: 'TWD',
  );
  int restoreCalls = 0;
  int buyCalls = 0;
  String? boughtProductId;
  List<PurchaseDetails> restoreResults = [];
  List<PurchaseDetails> buyResults = [];
  Completer<void>? buyGate;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _events.stream;

  void emit(PurchaseDetails purchase) => _events.add([purchase]);

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async {
    queries.add(Set.of(ids));
    return ProductDetailsResponse(productDetails: [product], notFoundIDs: []);
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    buyCalls++;
    boughtProductId = purchaseParam.productDetails.id;
    await buyGate?.future;
    _events.add(buyResults);
    return true;
  }

  @override
  Future<void> restorePurchases() async {
    restoreCalls++;
    _events.add(restoreResults);
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase);
  }

  Future<void> close() => _events.close();
}

PurchaseDetails _purchase(
  PurchaseStatus status, {
  bool needsCompletion = true,
  IAPError? error,
}) =>
    PurchaseDetails(
      productID: _productId,
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: '',
        source: 'test',
      ),
      transactionDate: null,
      status: status,
    )
      ..pendingCompletePurchase = needsCompletion
      ..error = error;

Future<void> _flushEvents() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ps = PurchaseService.instance;
  late _FakeBackend backend;
  late int unlocks;

  Future<void> init() => ps.init(
        onUnlocked: () => unlocks++,
        isPro: () => unlocks > 0,
      );

  setUp(() {
    AppLanguage.override.value = 'en';
    backend = _FakeBackend();
    unlocks = 0;
    ps.backendOverride = backend;
    ps.retryDelaysSeconds = [];
    ps.restoreSettleDelay = Duration.zero;
    ps.restoreTimeout = const Duration(seconds: 1);
  });

  tearDown(() async {
    AppLanguage.override.value = null;
    ps.dispose();
    debugDefaultTargetPlatformOverride = null;
    await backend.close();
  });

  test('queries the Pro SKU and exposes its localized price', () async {
    await init();
    expect(backend.queries, [
      {_productId},
    ]);
    expect(ps.price.value, r'NT$130.00');
  });

  testWidgets('paywall uses store price and closes after purchase', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final store = AutoSnoreStore()..loaded = true;
    addTearDown(store.dispose);
    final purchase = _purchase(PurchaseStatus.purchased);
    backend.buyResults = [purchase];
    final gate = Completer<void>();
    backend.buyGate = gate;
    await ps.init(onUnlocked: store.unlockPro, isPro: () => store.pro);

    try {
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(Brightness.light),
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
      await tester.scrollUntilVisible(
        unlock,
        120,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text(r'NT$130.00'), findsOneWidget);
      await tester.tap(unlock);
      await tester.pump();
      expect(ps.buying.value, isTrue);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(unlock);
      expect(backend.buyCalls, 1);

      gate.complete();
      await tester.pumpAndSettle();
      expect(backend.boughtProductId, _productId);
      expect(store.pro, isTrue);
      expect(backend.completed, [purchase]);
      expect(ps.buying.value, isFalse);
      expect(find.byType(PaywallScreen), findsNothing);
      expect(find.text('Open paywall'), findsOneWidget);
    } finally {
      if (!gate.isCompleted) gate.complete();
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('reports cancellation from both store status and billing code', () async {
    await init();
    await _flushEvents();
    for (final purchase in [
      _purchase(PurchaseStatus.canceled, needsCompletion: false),
      _purchase(
        PurchaseStatus.error,
        needsCompletion: false,
        error: IAPError(source: 'test', code: 'user_cancelled', message: ''),
      ),
    ]) {
      ps.notice.value = null;
      backend.emit(purchase);
      await _flushEvents();
      expect(ps.notice.value, 'Purchase canceled');
      expect(unlocks, 0);
    }
  });

  test('pending does not complete or unlock until purchased', () async {
    await init();
    await _flushEvents();
    backend.emit(_purchase(PurchaseStatus.pending));
    await _flushEvents();
    expect(ps.notice.value, 'Waiting for payment confirmation…');
    expect(backend.completed, isEmpty);
    expect(unlocks, 0);

    final purchase = _purchase(PurchaseStatus.purchased);
    backend.emit(purchase);
    await _flushEvents();
    expect(backend.completed, [purchase]);
    expect(unlocks, 1);
    expect(ps.notice.value, 'Pro unlocked — thank you!');
  });

  test('Android startup recovers Pro after a reinstall', () async {
    final priorPurchase = _purchase(PurchaseStatus.restored);
    backend.restoreResults = [priorPurchase];
    await init();
    await _flushEvents();
    expect(backend.restoreCalls, 1);
    expect(backend.completed, [priorPurchase]);
    expect(unlocks, 1);
    expect(ps.restoring.value, isFalse);
  });

  test('Android startup suppresses repeated notices for an existing Pro user',
      () async {
    unlocks = 1;
    backend.restoreResults = [_purchase(PurchaseStatus.restored)];
    await init();
    await _flushEvents();
    expect(backend.restoreCalls, 1);
    expect(ps.notice.value, isNull);
  });

  test('manual restore reports an empty account', () async {
    await init();
    await _flushEvents();
    expect(ps.notice.value, isNull);
    await ps.restore();
    expect(backend.restoreCalls, 2);
    expect(ps.notice.value, 'No previous purchase was found for this store account');
    expect(ps.restoring.value, isFalse);
  });

  test('manual restore preserves a pending payment message', () async {
    await init();
    await _flushEvents();
    backend.restoreResults = [_purchase(PurchaseStatus.pending)];
    await ps.restore();
    expect(ps.notice.value, 'Waiting for payment confirmation…');
    expect(backend.completed, isEmpty);
    expect(unlocks, 0);
  });

  test('already-owned purchase automatically restores Pro', () async {
    await init();
    await _flushEvents();
    backend.restoreResults = [_purchase(PurchaseStatus.restored)];
    backend.buyResults = [
      _purchase(
        PurchaseStatus.error,
        needsCompletion: false,
        error: IAPError(
          source: 'test',
          code: 'purchase_error',
          message: 'BillingResponse.itemAlreadyOwned',
        ),
      ),
    ];
    await ps.buyPro();
    await _flushEvents();
    expect(backend.restoreCalls, 2);
    expect(unlocks, 1);
    expect(ps.notice.value, 'Pro restored — welcome back!');
  });

  test('Android terms retain each Apple disclaimer verbatim', () {
    try {
      for (final language in AppLanguage.choices) {
        AppLanguage.override.value = language;
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final apple = termsText().split('\n\n');
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final play = termsText().split('\n\n');
        expect(play, hasLength(3));
        expect(apple, hasLength(3));
        expect(play.first, contains('https://play.google.com/intl/en_us/about/play-terms/'));
        expect(play[1], contains('Google Play'));
        expect(play.last, contains('dBFS'));
        expect(play.last, apple.last);
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('iOS uses Apple terms and skips startup restore', () async {
    try {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await init();
      await _flushEvents();
      expect(backend.restoreCalls, 0);
      expect(termsText(), contains('stdeula'));
      expect(termsText(), contains('not a medical diagnosis'));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

