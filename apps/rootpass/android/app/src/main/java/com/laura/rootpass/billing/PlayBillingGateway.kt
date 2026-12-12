package com.laura.rootpass.billing

import android.app.Activity
import com.android.billingclient.api.*
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlin.coroutines.resume

class PlayBillingGateway(private val activity: Activity) : BillingGateway {
    override var updates: (Reply) -> Unit = {}
    private var product: ProductDetails? = null
    private val connection = Mutex()
    private val client = BillingClient.newBuilder(activity.applicationContext)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .setListener { result, purchases -> updates(Reply(result.outcome(), purchases.orEmpty().map { it.receipt() })) }
        .build()

    private suspend fun ready(): Boolean = connection.withLock {
        if (client.isReady) return@withLock true
        suspendCancellableCoroutine { continuation ->
            client.startConnection(object : BillingClientStateListener {
                override fun onBillingSetupFinished(result: BillingResult) {
                    if (continuation.isActive) continuation.resume(result.outcome() == Outcome.OK)
                }
                override fun onBillingServiceDisconnected() {
                    if (continuation.isActive) continuation.resume(false)
                }
            })
        }
    }
    override suspend fun price(): String? {
        if (!ready()) return null
        val item = QueryProductDetailsParams.Product.newBuilder().setProductId(PRO_ID)
            .setProductType(BillingClient.ProductType.INAPP).build()
        val query = QueryProductDetailsParams.newBuilder().setProductList(listOf(item)).build()
        return suspendCancellableCoroutine { c ->
            client.queryProductDetailsAsync(query) { result, response ->
                if (c.isActive) {
                    product = response.productDetailsList.firstOrNull { it.productId == PRO_ID && result.outcome() == Outcome.OK }
                    c.resume(product?.unlockOffer?.formattedPrice)
                }
            }
        }
    }
    override fun launch(): Outcome {
        val details = product ?: return Outcome.ERROR
        val offer = details.unlockOffer ?: return Outcome.ERROR
        val params = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(details)
            .apply {
                val token = offer.offerToken
                if (!token.isNullOrEmpty()) setOfferToken(token)
            }
            .build()
        return client.launchBillingFlow(activity, BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(listOf(params)).build()).outcome()
    }
    override suspend fun purchases(): Reply {
        if (!ready()) return Reply(Outcome.ERROR)
        return suspendCancellableCoroutine { c ->
            val query = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
            client.queryPurchasesAsync(query) { result, purchases ->
                if (c.isActive) c.resume(Reply(result.outcome(), purchases.map { it.receipt() }))
            }
        }
    }
    override suspend fun acknowledge(token: String): Boolean {
        if (!ready()) return false
        return suspendCancellableCoroutine { c ->
            client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build()) {
                if (c.isActive) c.resume(it.outcome() == Outcome.OK)
            }
        }
    }
    fun close() = client.endConnection()
    private fun Purchase.receipt() = Receipt(products, purchaseToken, purchaseState == Purchase.PurchaseState.PURCHASED,
        purchaseState == Purchase.PurchaseState.PENDING, isAcknowledged)
    private fun BillingResult.outcome() = when (responseCode) {
        BillingClient.BillingResponseCode.OK -> Outcome.OK
        BillingClient.BillingResponseCode.USER_CANCELED -> Outcome.CANCELED
        BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> Outcome.OWNED
        else -> Outcome.ERROR
    }
}

private val ProductDetails.unlockOffer: ProductDetails.OneTimePurchaseOfferDetails?
    get() = oneTimePurchaseOfferDetailsList?.firstOrNull { it.purchaseOptionId == "buy" }
        ?: oneTimePurchaseOfferDetails
        ?: oneTimePurchaseOfferDetailsList?.firstOrNull()
