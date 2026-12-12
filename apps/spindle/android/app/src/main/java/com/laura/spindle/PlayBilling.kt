package com.laura.spindle

import android.app.Activity
import android.content.Context
import com.android.billingclient.api.*
import java.io.IOException
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlin.coroutines.suspendCoroutine

class PlayBilling(ctx: Context, val update: (PurchaseResult, List<OwnedItem>) -> Unit) : BillingGateway {
    private val client = BillingClient.newBuilder(ctx.applicationContext)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .setListener { result, purchases -> update(result.outcome(), purchases.orEmpty().flatMap { it.items() }) }.build()
    private var details: ProductDetails? = null

    private fun BillingResult.outcome() = when (responseCode) {
        BillingClient.BillingResponseCode.OK -> PurchaseResult.OK
        BillingClient.BillingResponseCode.USER_CANCELED -> PurchaseResult.CANCELLED
        BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> PurchaseResult.ALREADY_OWNED
        else -> PurchaseResult.ERROR
    }
    private fun Purchase.items() = products.map {
        OwnedItem(it, purchaseToken, purchaseState == Purchase.PurchaseState.PURCHASED,
            purchaseState == Purchase.PurchaseState.PENDING, isAcknowledged)
    }
    private suspend fun <T> query(call: ((BillingResult, T) -> Unit) -> Unit): T = suspendCoroutine { continuation ->
        call { result, value ->
            if (result.outcome() == PurchaseResult.OK) continuation.resume(value)
            else continuation.resumeWithException(IOException("Google Play ${result.responseCode}"))
        }
    }
    override suspend fun connect() {
        if (client.isReady) return
        query<Unit> { done ->
            client.startConnection(object : BillingClientStateListener {
                override fun onBillingSetupFinished(result: BillingResult) = done(result, Unit)
                override fun onBillingServiceDisconnected() { update(PurchaseResult.ERROR, emptyList()) }
            })
        }
    }
    override suspend fun price(): String? {
        val item = QueryProductDetailsParams.Product.newBuilder().setProductId(PRO_PRODUCT)
            .setProductType(BillingClient.ProductType.INAPP).build()
        val params = QueryProductDetailsParams.newBuilder().setProductList(listOf(item)).build()
        val products = query<List<ProductDetails>> { done ->
            client.queryProductDetailsAsync(params) { result, response -> done(result, response.productDetailsList) }
        }
        details = products.singleOrNull { it.productId == PRO_PRODUCT }
        return details?.unlockOffer?.formattedPrice
    }
    override suspend fun purchases(): List<OwnedItem> {
        val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
        val owned = query<List<Purchase>> { done -> client.queryPurchasesAsync(params) { result, list -> done(result, list) } }
        return owned.flatMap { it.items() }
    }
    override suspend fun acknowledge(token: String) {
        val params = AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build()
        query<Unit> { done -> client.acknowledgePurchase(params) { done(it, Unit) } }
    }
    fun launch(activity: Activity): PurchaseResult {
        val item = details ?: return PurchaseResult.ERROR
        val offer = item.unlockOffer ?: return PurchaseResult.ERROR
        val params = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(item)
            .apply {
                val token = offer.offerToken
                if (!token.isNullOrEmpty()) setOfferToken(token)
            }
            .build()
        return client.launchBillingFlow(activity, BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(listOf(params)).build()).outcome()
    }
}

private val ProductDetails.unlockOffer: ProductDetails.OneTimePurchaseOfferDetails?
    get() = oneTimePurchaseOfferDetailsList?.firstOrNull { it.purchaseOptionId == "buy" }
        ?: oneTimePurchaseOfferDetails
        ?: oneTimePurchaseOfferDetailsList?.firstOrNull()
