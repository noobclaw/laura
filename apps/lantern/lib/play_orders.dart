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
