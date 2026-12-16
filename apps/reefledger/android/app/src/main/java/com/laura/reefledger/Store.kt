package com.laura.reefledger

import android.app.Activity
import androidx.compose.runtime.*
import com.android.billingclient.api.*

const val PRODUCT = "com.laura.reefledger.pro_unlock"
class Store(private val host: Activity, private val message: (String) -> Unit) : PurchasesUpdatedListener {
    private val prefs = host.getSharedPreferences("store", 0)
    var pro by mutableStateOf(prefs.getBoolean("owned", false))
        private set
    var price by mutableStateOf("$12.99")
        private set
    private var product: ProductDetails? = null
    private val client = BillingClient.newBuilder(host.applicationContext)
        .setListener(this)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .build()
    private val ok = BillingClient.BillingResponseCode.OK
    private var connecting = false
    private var action = ""
    private fun show(key: String) = host.runOnUiThread { message(key) }

    fun connect(request: String = "") {
        if (request.isNotEmpty()) action = request
        if (connecting) return
        if (client.isReady) { refresh(); return }
        connecting = true
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                connecting = false
                if (result.responseCode == ok) refresh()
                else { if (action.isNotEmpty()) show("store"); action = "" }
            }
            override fun onBillingServiceDisconnected() { connecting = false }
        })
    }

    private fun refresh() {
        val requested = action
        action = ""
        val type = BillingClient.ProductType.INAPP
        val item = QueryProductDetailsParams.Product.newBuilder().setProductId(PRODUCT).setProductType(type).build()
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(listOf(item)).build()) { r, details ->
            host.runOnUiThread {
                product = details.firstOrNull { it.productId == PRODUCT }
                product?.oneTimePurchaseOfferDetails?.formattedPrice?.let { price = it }
                if (requested == "buy" && !host.isDestroyed && !host.isFinishing) {
                    val p = product
                    if (r.responseCode != ok || p == null) show("store")
                    else {
                        val params = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(p).build()
                        val flow = BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(params)).build()
                        val code = client.launchBillingFlow(host, flow).responseCode
                        if (code == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED) connect("restore")
                        else if (code != ok) show("store")
                    }
                }
            }
        }
        if (requested != "buy") {
            client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(type).build()) { r, purchases ->
                if (r.responseCode == ok) handle(purchases, true, requested == "restore")
                else if (requested == "restore") show("store")
            }
        }
    }

    override fun onPurchasesUpdated(result: BillingResult, purchases: MutableList<Purchase>?) {
        when (result.responseCode) {
            ok -> handle(purchases.orEmpty(), false, true)
            BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> connect("restore")
            BillingClient.BillingResponseCode.USER_CANCELED -> Unit
            else -> show("store")
        }
    }

    private fun handle(list: List<Purchase>, fullQuery: Boolean, feedback: Boolean) {
        val matches = list.filter { PRODUCT in it.products && it.packageName == host.packageName }
        val owned = matches.firstOrNull { it.purchaseState == Purchase.PurchaseState.PURCHASED }
        if (owned != null || fullQuery) {
            pro = owned != null
            prefs.edit().putBoolean("owned", pro).apply()
        }
        if (owned != null && !owned.isAcknowledged) {
            client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(owned.purchaseToken).build()) {
                if (it.responseCode != ok) show("store")
            }
        }
        if (feedback) show(when {
            owned != null -> "✓ Pro"
            matches.any { it.purchaseState == Purchase.PurchaseState.PENDING } -> "pending"
            else -> "none"
        })
    }
    fun close() = client.endConnection()
}
