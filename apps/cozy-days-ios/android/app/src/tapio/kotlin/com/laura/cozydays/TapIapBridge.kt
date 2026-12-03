// TapTap international (taptap.io) Android build only: compiled when Gradle gets -Ptapio=true
// (see android/app/build.gradle.kts). Bridges TapTap Payments (TapTapIAP 4.x) to lib/main.dart over the
// MethodChannel com.laura.cozydays/tapiap. The App Store / Google Play builds never compile or ship this file.
//
// Dart -> native: init {clientId, clientToken}, products {ids} -> [{id, price}], buy {id} -> "started"|error,
//                 finish {orderId, purchaseToken} -> bool, unfinished -> re-sends unfinished purchases.
// native -> Dart: purchase {state: purchased|pending|cancelled|failed, productId?, orderId?, purchaseToken?}
package com.laura.cozydays

import android.app.Activity
import android.os.Handler
import android.os.Looper
import com.taptap.payment.iap.api.BillingFlowParams
import com.taptap.payment.iap.api.FinishPurchaseParams
import com.taptap.payment.iap.api.ITapIAP
import com.taptap.payment.iap.api.QueryProductDetailsParams
import com.taptap.payment.iap.api.TapTapIAP
import com.taptap.payment.iap.api.bean.ProductDetails
import com.taptap.payment.iap.api.bean.Purchase
import com.taptap.payment.protocol.bean.TapPaymentResult
import com.taptap.sdk.core.TapTapRegion
import com.taptap.sdk.core.TapTapSdk
import com.taptap.sdk.core.TapTapSdkOptions
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class TapIapBridge(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "com.laura.cozydays/tapiap")
    private val main = Handler(Looper.getMainLooper())
    private var iap: TapTapIAP? = null
    private val details = HashMap<String, ProductDetails>()

    init { channel.setMethodCallHandler(this) }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "init" -> {
                    if (iap == null) {
                        val id = call.argument<String>("clientId") ?: ""
                        val token = call.argument<String>("clientToken") ?: ""
                        if (id.isEmpty() || token.isEmpty()) { result.success(false); return }
                        TapTapSdk.init(activity, TapTapSdkOptions(id, token, TapTapRegion.GLOBAL))
                        iap = TapTapIAP.newBuilder().build()
                    }
                    result.success(true)
                }
                "products" -> {
                    val store = iap ?: return result.success(emptyList<Any>())
                    val ids = call.argument<List<String>>("ids") ?: emptyList()
                    val list = ids.map { QueryProductDetailsParams.Product.newBuilder().setProductId(it).setProductType(ITapIAP.ProductType.INAPP).build() }
                    store.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(list).build()) { _, products, _ ->
                        val out = ArrayList<Map<String, String>>()
                        for (p in products ?: emptyList()) { details[p.productId] = p; out.add(mapOf("id" to p.productId, "price" to priceOf(p))) }
                        main.post { result.success(out) }
                    }
                }
                "buy" -> {
                    val store = iap ?: return result.error("unavailable", null, null)
                    val p = details[call.argument<String>("id")] ?: return result.error("unknownProduct", null, null)
                    val params = BillingFlowParams.newBuilder()
                        .setProductDetailsParams(BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(p).build())
                        .build()
                    val started = store.launchBillingFlow(activity, params) { r, purchase -> send(r, purchase) }
                    if (started.responseCode.toString() == "OK") result.success("started") else result.error(started.responseCode.toString(), started.debugMessage, null)
                }
                "finish" -> {
                    val store = iap ?: return result.success(false)
                    val params = FinishPurchaseParams.newBuilder()
                        .setId(call.argument<String>("orderId") ?: "")
                        .setPurchaseToken(call.argument<String>("purchaseToken") ?: "")
                        .build()
                    store.finishPurchaseAsync(params) { r, _ -> main.post { result.success(r.responseCode.toString() == "OK") } }
                }
                "unfinished" -> {
                    val store = iap ?: return result.success(0)
                    store.queryUnfinishedPurchaseAsync { r, purchases ->
                        val list = purchases ?: emptyList()
                        for (p in list) send(r, p)
                        main.post { result.success(list.size) }
                    }
                }
                else -> result.notImplemented()
            }
        } catch (e: Throwable) {
            result.error("failed", e.message, null)
        }
    }

    private fun send(r: TapPaymentResult, p: Purchase?) {
        val code = r.responseCode.toString()
        val state = when {
            code == "OK" && p != null && p.purchaseState.toString().uppercase().contains("PENDING") -> "pending"
            code == "OK" && p != null -> "purchased"
            code.uppercase().contains("CANCEL") -> "cancelled"
            else -> "failed"
        }
        val msg = HashMap<String, Any?>()
        msg["state"] = state
        if (p != null) { msg["productId"] = p.productId; msg["orderId"] = p.orderId; msg["purchaseToken"] = p.purchaseToken }
        main.post { channel.invokeMethod("purchase", msg) }
    }

    // The localized price text, whatever this SDK version calls it (getFormattedPrice / getPrice ...).
    private fun priceOf(p: ProductDetails): String {
        val offer = try { p.oneTimePurchaseOfferDetails } catch (_: Throwable) { null } ?: return ""
        for (name in listOf("getFormattedPrice", "getPriceText", "getDisplayPrice", "getPrice")) {
            try {
                val v = offer.javaClass.getMethod(name).invoke(offer)
                if (v != null && v.toString().isNotEmpty()) return v.toString()
            } catch (_: Throwable) { }
        }
        return ""
    }
}
