import 'dart:io';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// Called only after the game confirms it has delivered the transaction.
Future<void> finishDelivered(PurchaseDetails purchase, {required bool consumable}) {
  return settleOrder(
    playConsumable: Platform.isAndroid && consumable,
    pendingCompletion: purchase.pendingCompletePurchase,
    consume: () async {
      final play = InAppPurchase.instance.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      final result = await play.consumePurchase(purchase);
      if (result.responseCode != BillingResponse.ok) throw StateError('Play consumption failed: ${result.responseCode}');
    },
    complete: () => InAppPurchase.instance.completePurchase(purchase),
  );
}

Future<void> settleOrder({
  required bool playConsumable,
  required bool pendingCompletion,
  required Future<void> Function() consume,
  required Future<void> Function() complete,
}) async {
  if (playConsumable) {
    // Play consumption acknowledges the purchase and enables repurchase.
    await consume();
  } else if (pendingCompletion) {
    await complete();
  }
}

class PlayConsumables {
  static const ids = {
    'com.noobclaw.lantern.hints10', 'com.noobclaw.lantern.blasts5',
    'com.noobclaw.lantern.bundle_s', 'com.noobclaw.lantern.bundle_m',
    'com.noobclaw.lantern.bundle_l',
  };
  final _paid = <String, PurchaseDetails>{};
  final _finishing = <String>{};

  void receive(PurchaseDetails order, void Function(String, String) deliver) {
    if (order.status != PurchaseStatus.purchased && order.status != PurchaseStatus.restored) return;
    final token = order.verificationData.serverVerificationData;
    if (token.isEmpty || !ids.contains(order.productID)) return;
    _paid[token] = order;
    deliver(order.productID, token);
  }

  Future<void> finish(String token, Object? state, Future<void> Function(Map) persist,
      Future<void> Function(PurchaseDetails) consume) async {
    final order = _paid[token];
    if (order == null || state is! Map || state['hints'] is! int || state['blasts'] is! int) return;
    final receipts = state['done'];
    if (receipts is! List || !receipts.contains(token) || !_finishing.add(token)) return;
    try {
      await persist(state);
      await consume(order);
      _paid.remove(token);
    } finally {
      _finishing.remove(token);
    }
  }
}
