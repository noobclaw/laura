package com.laura.cluegrid

import com.android.billingclient.api.*
import com.android.billingclient.api.BillingClient.BillingResponseCode.OK
import com.android.billingclient.api.BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED
import com.android.billingclient.api.BillingClient.ProductType.INAPP
import com.google.android.play.core.review.ReviewManagerFactory
import java.util.concurrent.ConcurrentHashMap

class Store(private val activity: MainActivity) {
    private val offers = ConcurrentHashMap<String,ProductDetails>()
    private val pending = ConcurrentHashMap<String,Purchase>()
    private val client = BillingClient.newBuilder(activity)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .setListener { result, orders ->
            when (result.responseCode) {
                OK -> orders?.forEach(::handle)
                ITEM_ALREADY_OWNED -> restore()
                BillingClient.BillingResponseCode.USER_CANCELED -> Unit
                else -> activity.error()
            }
        }.build()

    fun catalog() {
        if (!client.isReady) {
            client.startConnection(object : BillingClientStateListener {
                override fun onBillingSetupFinished(result: BillingResult) {
                    if (result.responseCode==OK) { catalog(); restore() }
                    else activity.prices(emptyMap())
                }
                override fun onBillingServiceDisconnected() { activity.prices(emptyMap()) }
            })
            return
        }
        val rows = catalogIDs.map {
            QueryProductDetailsParams.Product.newBuilder().setProductType(INAPP).setProductId(it).build()
        }
        val params = QueryProductDetailsParams.newBuilder().setProductList(rows).build()
        client.queryProductDetailsAsync(params) { result, items ->
            offers.clear()
            if (result.responseCode==OK) items.forEach { offers[it.productId]=it }
            activity.prices(offers.mapNotNull { (key,item) ->
                item.oneTimePurchaseOfferDetails?.formattedPrice?.let { key to it }
            }.toMap())
        }
    }

    fun buy(id: String) {
        val offer = offers[id] ?: return activity.error()
        val item = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(offer).build()
        val flow = BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(item)).build()
        when (client.launchBillingFlow(activity,flow).responseCode) {
            ITEM_ALREADY_OWNED -> restore()
            OK -> Unit
            else -> activity.error()
        }
    }

    fun restore() {
        if (!client.isReady) return catalog()
        val q = QueryPurchasesParams.newBuilder().setProductType(INAPP).build()
        client.queryPurchasesAsync(q) { result, items ->
            if (result.responseCode==OK) items.forEach(::handle) else activity.error()
        }
    }

    private fun handle(order: Purchase) {
        if (order.purchaseState!=Purchase.PurchaseState.PURCHASED) return
        val id = order.products.singleOrNull() ?: return
        if (id in catalogIDs) {
            pending[order.purchaseToken]=order
            activity.grant(id,order.purchaseToken)
        }
    }

    fun finish(token: String) {
        val purchase = pending.remove(token) ?: return
        if (purchase.products.single() in consumables) {
            val params = ConsumeParams.newBuilder().setPurchaseToken(token).build()
            client.consumeAsync(params) { r,_ -> if (r.responseCode!=OK) activity.error() }
        } else if (!purchase.isAcknowledged) {
            val params = AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build()
            client.acknowledgePurchase(params) { if (it.responseCode!=OK) activity.error() }
        }
    }

    fun review() {
        val review = ReviewManagerFactory.create(activity)
        review.requestReviewFlow().addOnSuccessListener { review.launchReviewFlow(activity,it) }
    }
    fun close() = client.endConnection()
}
