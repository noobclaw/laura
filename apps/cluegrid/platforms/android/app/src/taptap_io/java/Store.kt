package com.laura.cluegrid

import com.taptap.sdk.core.TapTapRegion
import com.taptap.sdk.core.TapTapSdk
import com.taptap.sdk.core.TapTapSdkOptions
import com.taptap.payment.iap.api.*
import com.taptap.payment.iap.api.bean.ProductDetails
import com.taptap.payment.iap.api.bean.Purchase
import com.taptap.payment.protocol.bean.TapPaymentResponseCode as Status
import java.util.concurrent.ConcurrentHashMap

class Store(private val activity: MainActivity) {
    private val offers = ConcurrentHashMap<String,ProductDetails>()
    private val orders = ConcurrentHashMap<String,Purchase>()
    private val api: TapTapIAP? = if (BuildConfig.TAPTAP_CLIENT_ID.isBlank() ||
        BuildConfig.TAPTAP_CLIENT_TOKEN.isBlank()) null else {
        val options = TapTapSdkOptions(BuildConfig.TAPTAP_CLIENT_ID,BuildConfig.TAPTAP_CLIENT_TOKEN,TapTapRegion.GLOBAL)
        TapTapSdk.init(activity.applicationContext,options)
        TapTapIAP.newBuilder().build()
    }

    fun catalog() {
        val client = api ?: return activity.prices(emptyMap())
        val products = catalogIDs.map {
            QueryProductDetailsParams.Product.newBuilder()
                .setProductId(it).setProductType(ITapIAP.ProductType.INAPP).build()
        }
        val request = QueryProductDetailsParams.newBuilder().setProductList(products).build()
        client.queryProductDetailsAsync(request) { result, details, _ ->
            offers.clear()
            if (result.responseCode==Status.OK) details?.forEach { offers[it.productId]=it }
            activity.prices(offers.mapNotNull { (id, product) ->
                product.oneTimePurchaseOfferDetails?.formatterPrice?.let { id to it }
            }.toMap())
        }
        restore()
    }

    fun buy(id: String) {
        val item = offers[id] ?: return activity.error()
        val details = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(item).build()
        val flow = BillingFlowParams.newBuilder().setProductDetailsParams(details).build()
        val result = api?.launchBillingFlow(activity,flow) { status,purchase ->
            if (status.responseCode==Status.OK && purchase!=null) deliver(purchase)
            else if (status.responseCode==Status.ITEM_ALREADY_OWNED) restore()
            else activity.error()
        }
        if (result?.responseCode==Status.ITEM_ALREADY_OWNED) restore()
        else if (result?.responseCode!=Status.OK) activity.error()
    }

    private fun deliver(order: Purchase) {
        if (order.purchaseState!=Purchase.PurchaseState.PURCHASED) return
        val token = order.purchaseToken
        if (token.isNullOrBlank() || order.productId !in catalogIDs) return
        orders[token]=order
        activity.grant(order.productId, token)
    }

    fun restore() {
        api?.queryUnfinishedPurchaseAsync { result, list ->
            if (result.responseCode==Status.OK) list?.forEach(::deliver) else activity.error()
        }
    }

    fun finish(token: String) {
        val order = orders.remove(token) ?: return
        val request = FinishPurchaseParams.newBuilder().setId(order.orderId).setPurchaseToken(token).build()
        api?.finishPurchaseAsync(request) { result,_ -> if (result.responseCode!=Status.OK) activity.error() }
    }
    fun review() = Unit
    fun close() = Unit
}
