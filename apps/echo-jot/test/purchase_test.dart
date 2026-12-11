import 'dart:async';
import 'dart:io';

import 'package:echo_jot/core/l10n.dart';
import 'package:echo_jot/core/purchase.dart';
import 'package:echo_jot/tool/note.dart';
import 'package:echo_jot/tool/ui/paywall_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

const _productId = 'com.noobclaw.echojot.pro_unlock';

class _FakeBackend implements PurchaseBackend {
  final updates = StreamController<List<PurchaseDetails>>.broadcast();
  final queries = <Set<String>>[];
  final bought = <String>[];
  final completed = <PurchaseDetails>[];
  int restoreCalls = 0;
  int missedQueries = 0;
  PurchaseDetails? restoreResult;
  Completer<bool>? buyGate;
  Completer<void>? restoreGate;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => updates.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    queries.add(identifiers);
    if (queries.length <= missedQueries) {
      return ProductDetailsResponse(
        productDetails: [],
        notFoundIDs: identifiers.toList(),
      );
    }
    return ProductDetailsResponse(
      productDetails: [
        ProductDetails(
          id: _productId,
          title: 'EchoJot Pro',
          description: 'One-time purchase',
          price: r'NT$170.00',
          rawPrice: 170,
          currencyCode: 'TWD',
          currencySymbol: r'NT$',
        ),
      ],
      notFoundIDs: [],
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    bought.add(purchaseParam.productDetails.id);
    final gate = buyGate;
    if (gate != null) return gate.future;
    return true;
  }

  @override
  Future<void> restorePurchases() async {
    restoreCalls++;
    final result = restoreResult;
    if (result != null) updates.add([result]);
    await restoreGate?.future;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase);
  }
}

PurchaseDetails _purchase(
  PurchaseStatus status, {
  bool needsCompletion = false,
  IAPError? error,
}) => PurchaseDetails(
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

Future<void> _settleUpdates() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

Future<void> _withPlatform(
  TargetPlatform platform,
  Future<void> Function() body,
) async {
  try {
    debugDefaultTargetPlatformOverride = platform;
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ps = PurchaseService.instance;
  late _FakeBackend backend;
  late int grants;
  late List<String> notices;
  late VoidCallback collectNotice;

  Future<void> init() async {
    await ps.init(onUnlocked: () => grants++, isPro: () => grants > 0);
    await _settleUpdates();
  }

  setUp(() {
    AppLanguage.override.value = 'en';
    backend = _FakeBackend();
    grants = 0;
    notices = [];
    collectNotice = () {
      final message = ps.notice.value;
      if (message != null) notices.add(message);
    };
    ps.notice.addListener(collectNotice);
    ps.backendOverride = backend;
    ps.retryDelaysSeconds = [];
    ps.restoreSettleDelay = Duration.zero;
    ps.restoreTimeout = const Duration(seconds: 1);
  });

  tearDown(() async {
    ps.notice.removeListener(collectNotice);
    ps.dispose();
    AppLanguage.override.value = null;
    await backend.updates.close();
  });

  test('queries the Pro SKU and exposes the store price', () async {
    await init();

    expect(backend.queries, [
      {_productId},
    ]);
    expect(ps.price.value, r'NT$170.00');
    expect(termsText(), contains('play-terms/'));

    ps.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await _settleUpdates();
    expect(backend.restoreCalls, 1);
  });

  testWidgets('the first price retry runs after init returns', (tester) async {
    backend.missedQueries = 1;
    ps.retryDelaysSeconds = [2];
    await ps.init(onUnlocked: () => grants++);
    expect(backend.queries, hasLength(1));
    expect(ps.price.value, isNull);

    await tester.pump(const Duration(seconds: 2));
    expect(backend.queries, hasLength(2));
    expect(ps.price.value, r'NT$170.00');
  });

  testWidgets('localized price, purchase, acknowledgement and paywall close', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('echojot_purchase_'),
    ))!;
    final store = NoteStore.forTest(File('${directory.path}/notes.json'), []);
    Future<void>? save;
    backend.buyGate = Completer<bool>();
    try {
      await ps.init(
        onUnlocked: () {
          save = Zone.root.run(store.unlockPro);
        },
        isPro: () => store.pro,
      );
      await tester.pumpWidget(MaterialApp(
        builder: (_, child) => PurchaseNotices(child: child),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPaywall(context, store: store),
              child: const Text('Show paywall'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Show paywall'));
      await tester.pumpAndSettle();
      final unlock = find.text('Unlock Pro');
      await tester.scrollUntilVisible(unlock, 160);
      expect(find.text(r'NT$170.00'), findsOneWidget);

      await tester.tap(unlock);
      await tester.pump();
      expect(ps.buying.value, isTrue);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(backend.bought, [_productId]);
      backend.buyGate!.complete(true);
      await tester.pump();
      expect(ps.buying.value, isFalse);

      final purchase = _purchase(
        PurchaseStatus.purchased,
        needsCompletion: true,
      );
      backend.updates.add([purchase]);
      await tester.pumpAndSettle();
      expect(store.pro, isTrue);
      expect(backend.completed, [purchase]);
      expect(find.byType(PaywallScreen), findsNothing);
      expect(find.text('Show paywall'), findsOneWidget);
      expect(notices, contains('Pro unlocked — thank you!'));
    } finally {
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      await tester.runAsync(() async {
        await save;
        await directory.delete(recursive: true);
      });
    }
  });

  test('purchase cancellation surfaces a localized notice', () async {
    await init();
    await ps.buyPro();
    backend.updates.add([_purchase(PurchaseStatus.canceled)]);
    await _settleUpdates();

    expect(ps.notice.value, 'Purchase canceled');
    expect(ps.buying.value, isFalse);
    expect(grants, 0);

    ps.notice.value = null;
    backend.updates.add([
      _purchase(
        PurchaseStatus.error,
        error: IAPError(source: 'test', code: 'user_cancelled', message: ''),
      ),
    ]);
    await _settleUpdates();
    expect(ps.notice.value, 'Purchase canceled');
  });

  test('pending payment only unlocks and completes after purchase', () async {
    await init();
    final pending = _purchase(PurchaseStatus.pending, needsCompletion: true);
    backend.updates.add([pending]);
    await _settleUpdates();

    expect(ps.notice.value, 'Waiting for payment confirmation…');
    expect(grants, 0);
    expect(backend.completed, isEmpty);

    final paid = _purchase(PurchaseStatus.purchased, needsCompletion: true);
    backend.updates.add([paid]);
    await _settleUpdates();

    expect(grants, 1);
    expect(backend.completed, [paid]);
  });

  test('Android restores Pro on startup after a reinstall', () async {
    final restored = _purchase(PurchaseStatus.restored, needsCompletion: true);
    backend.restoreResult = restored;
    await init();

    expect(backend.restoreCalls, 1);
    expect(grants, 1);
    expect(backend.completed, [restored]);
    expect(notices, ['Pro restored — welcome back!']);
    ps.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await _settleUpdates();
    expect(backend.restoreCalls, 1);
  });

  test('silent Android restore suppresses duplicate Pro notices', () async {
    grants = 1;
    backend.restoreResult = _purchase(PurchaseStatus.restored);
    await init();

    expect(backend.restoreCalls, 1);
    expect(grants, 2);
    expect(notices, isEmpty);
  });

  test('manual restore reports an empty account', () async {
    await init();
    await ps.restore();

    expect(backend.restoreCalls, 2);
    expect(ps.restoring.value, isFalse);
    expect(
      ps.notice.value,
      'No previous purchase was found for this store account',
    );
  });

  test('manual restore reports pending payment instead of an empty account',
      () async {
    await init();
    backend.restoreResult = _purchase(
      PurchaseStatus.pending,
      needsCompletion: true,
    );
    await ps.restore();

    expect(ps.notice.value, 'Waiting for payment confirmation…');
    expect(backend.completed, isEmpty);
    expect(grants, 0);
  });

  test('manual restore releases the controls on timeout', () async {
    await init();
    backend.restoreGate = Completer<void>();
    ps.restoreTimeout = const Duration(milliseconds: 20);
    final restore = ps.restore();

    expect(ps.restoring.value, isTrue);
    await ps.restore();
    await restore;

    expect(backend.restoreCalls, 2);
    expect(ps.restoring.value, isFalse);
    expect(ps.notice.value, 'Could not restore purchases');
    backend.restoreGate!.complete();
  });

  test('BillingResponse.itemAlreadyOwned starts a restore', () async {
    await init();
    backend.restoreResult = _purchase(PurchaseStatus.restored);
    backend.updates.add([
      _purchase(
        PurchaseStatus.error,
        error: IAPError(
          source: 'test',
          code: 'purchase_error',
          message: 'BillingResponse.itemAlreadyOwned',
        ),
      ),
    ]);
    await _settleUpdates();

    expect(backend.restoreCalls, 2);
    expect(grants, 1);
    expect(ps.notice.value, 'Pro restored — welcome back!');
  });

  test('iOS skips silent restore and keeps the Apple EULA', () async {
    await _withPlatform(TargetPlatform.iOS, () async {
      await init();

      expect(backend.restoreCalls, 0);
      expect(termsText(), contains('stdeula'));
    });
  });
}
