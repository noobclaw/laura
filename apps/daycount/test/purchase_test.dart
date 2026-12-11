import 'dart:async';

import 'package:daycount/core/l10n.dart';
import 'package:daycount/core/purchase.dart';
import 'package:daycount/tool/app_theme.dart';
import 'package:daycount/tool/models.dart';
import 'package:daycount/tool/store.dart';
import 'package:daycount/tool/ui/ds_widgets.dart';
import 'package:daycount/tool/ui/paywall_screen.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:intl/date_symbol_data_local.dart';

class FakePlayBillingBackend implements PurchaseBackend {
  final _purchases = StreamController<List<PurchaseDetails>>.broadcast();
  final queries = <Set<String>>[];
  final completed = <PurchaseDetails>[];
  int restoreCalls = 0;
  int buyCalls = 0;
  String price = '€1,99';
  List<PurchaseDetails> owned = [];
  PurchaseDetails? buyResult;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _purchases.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) async {
    queries.add(identifiers);
    return ProductDetailsResponse(
      productDetails: [
        ProductDetails(
          id: kProProductId,
          title: 'Daybird Pro',
          description: 'Permanent unlock',
          price: price,
          rawPrice: 1.99,
          currencyCode: price.startsWith('NT') ? 'TWD' : 'EUR',
        ),
      ],
      notFoundIDs: [],
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    buyCalls++;
    expect(purchaseParam.productDetails.id, kProProductId);
    final result = buyResult;
    if (result != null) emit(result);
    return true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase);
  }

  @override
  Future<void> restorePurchases() async {
    restoreCalls++;
    _purchases.add(owned);
  }

  void emit(PurchaseDetails purchase) => _purchases.add([purchase]);

  Future<void> close() => _purchases.close();
}

PurchaseDetails transaction(
  PurchaseStatus status, {
  bool needsCompletion = false,
  String productId = kProProductId,
  IAPError? error,
}) =>
    PurchaseDetails(
      purchaseID: 'order-1',
      productID: productId,
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: 'play-token',
        source: 'google_play',
      ),
      transactionDate: null,
      status: status,
    )
      ..pendingCompletePurchase = needsCompletion
      ..error = error;

Future<void> flushPurchases() => Future<void>.delayed(Duration.zero);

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
  late FakePlayBillingBackend backend;
  late bool pro;

  Future<void> init() => ps.init(
    onUnlocked: () => pro = true,
    isPro: () => pro,
  );

  setUp(() {
    backend = FakePlayBillingBackend();
    pro = false;
    AppLanguage.override.value = 'en';
    ps.backendOverride = backend;
    ps.retryDelaysSeconds = [];
    ps.restoreSettleDelay = Duration.zero;
    ps.restoreTimeout = const Duration(seconds: 1);
  });

  tearDown(() async {
    AppLanguage.override.value = null;
    ps.dispose();
    await backend.close();
  });

  test(
    'Android queries the Pro product and reconciles purchases on startup',
    () => _withPlatform(TargetPlatform.android, () async {
      await init();
      expect(backend.queries, [
        {'com.noobclaw.daycount.pro_unlock'},
      ]);
      expect(ps.price.value, '€1,99');
      expect(backend.restoreCalls, 1);
      expect(ps.notice.value, isNull);

      // Play launches the sheet but never reports its result.
      await ps.buyPro();
      expect(ps.buying.value, isTrue);
      ps.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await flushPurchases();
      expect(ps.buying.value, isFalse);
      expect(backend.restoreCalls, 1);
      await ps.restore();
      expect(backend.restoreCalls, 2);
    }),
  );

  testWidgets(
    'Android paywall buys Pro at the localized Play price',
    (tester) => _withPlatform(TargetPlatform.android, () async {
      await initializeDateFormatting();
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final store = EventStore()..loaded = true;
      addTearDown(store.dispose);
      store.events.addAll(
        List.generate(
          EventStore.freeLimit,
          (i) => CountdownEvent(
            id: 'day-$i',
            title: 'Day $i',
            date: DateTime.now().add(Duration(days: i + 1)),
          ),
        ),
      );
      expect(store.atLimit, isTrue);
      backend.price = r'NT$70.00';
      await ps.init(onUnlocked: store.unlockPro, isPro: () => store.pro);
      try {
        await tester.pumpWidget(MaterialApp(
          theme: buildAppTheme(Brightness.light),
          builder: (_, child) => PurchaseNotices(child: child),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showPaywall(ctx, store),
                child: const Text('See Pro'),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('See Pro'));
        await tester.pumpAndSettle();

        final unlock = find.text('Unlock Pro');
        await tester.scrollUntilVisible(unlock, 120);
        expect(find.text(r'NT$70.00'), findsOneWidget);
        expect(termsText(), contains('Google Play'));
        expect(termsText(), isNot(contains('stdeula')));
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(find.text('Restore purchases'), 60);

        await tester.tap(unlock);
        await tester.pump();
        expect(ps.buying.value, isTrue);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        final restoreLink = tester.widget<DsLink>(
          find.widgetWithText(DsLink, 'Restore purchases', skipOffstage: false),
        );
        expect(restoreLink.onPressed, isNull);
        await ps.buyPro();
        expect(backend.buyCalls, 1);

        backend.emit(transaction(PurchaseStatus.purchased, needsCompletion: true));
        await tester.pumpAndSettle();
        expect(ps.buying.value, isFalse);
        expect(store.pro, isTrue);
        expect(store.atLimit, isFalse);
        expect(backend.completed, hasLength(1));
        expect(backend.buyCalls, 1);
        expect(backend.queries, hasLength(1));
        expect(find.byType(PaywallScreen), findsNothing);
        expect(find.text('Pro unlocked — thank you!'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox());
      }
    }),
  );

  test(
    'canceling the Play purchase leaves Pro locked',
    () => _withPlatform(TargetPlatform.android, () async {
      await init();
      backend.buyResult = transaction(PurchaseStatus.canceled, productId: '');
      await ps.buyPro();
      await flushPurchases();
      expect(pro, isFalse);
      expect(ps.buying.value, isFalse);
      expect(ps.notice.value, 'Purchase canceled');
      expect(backend.completed, isEmpty);

      backend.emit(transaction(
        PurchaseStatus.error,
        productId: '',
        error: IAPError(source: 'google_play', code: 'USER_CANCELLED', message: ''),
      ));
      await flushPurchases();
      expect(ps.notice.value, 'Purchase canceled');
      expect(backend.completed, isEmpty);
    }),
  );

  test(
    'pending payment stays unacknowledged until it clears',
    () => _withPlatform(TargetPlatform.android, () async {
      await init();
      final pending = transaction(PurchaseStatus.pending, needsCompletion: true);
      backend.emit(pending);
      await flushPurchases();
      expect(pro, isFalse);
      expect(backend.completed, isEmpty);
      expect(ps.notice.value, 'Waiting for payment confirmation…');

      await ps.restore();
      expect(ps.notice.value, 'Waiting for payment confirmation…');
      backend.owned = [pending];
      await ps.restore();
      expect(ps.notice.value, 'Waiting for payment confirmation…');
      expect(backend.completed, isEmpty);

      final purchase = transaction(PurchaseStatus.purchased, needsCompletion: true);
      backend.emit(purchase);
      await flushPurchases();
      expect(pro, isTrue);
      expect(backend.completed, [purchase]);
      expect(ps.notice.value, 'Pro unlocked — thank you!');
    }),
  );

  test(
    'Android handles reinstall, an empty account and already-owned recovery',
    () => _withPlatform(TargetPlatform.android, () async {
      final restored = transaction(PurchaseStatus.restored, needsCompletion: true);
      backend.owned = [restored];
      await init();
      await flushPurchases();
      expect(backend.restoreCalls, 1);
      expect(pro, isTrue);
      expect(backend.completed, [restored]);
      expect(ps.notice.value, 'Pro restored — welcome back!');

      // A fresh local install with its Play account already reconciled to empty.
      pro = false;
      backend.owned = [];
      await ps.restore();
      expect(ps.notice.value, 'No previous purchase was found for this store account');
      expect(backend.restoreCalls, 2);

      backend
        ..owned = [restored]
        ..buyResult = transaction(
          PurchaseStatus.error,
          productId: '',
          error: IAPError(
            source: 'google_play',
            code: 'purchase_error',
            message: 'BillingResponse.itemAlreadyOwned',
          ),
        );
      await ps.buyPro();
      await flushPurchases();
      expect(backend.restoreCalls, 3);
      expect(pro, isTrue);
      expect(backend.completed, [restored, restored]);
      expect(ps.notice.value, 'Pro restored — welcome back!');
    }),
  );

  test(
    'iOS starts without asking StoreKit to restore purchases',
    () => _withPlatform(TargetPlatform.iOS, () async {
      await init();
      ps.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await flushPurchases();
      expect(backend.restoreCalls, 0);
      expect(termsText(), contains('stdeula'));
    }),
  );
}
