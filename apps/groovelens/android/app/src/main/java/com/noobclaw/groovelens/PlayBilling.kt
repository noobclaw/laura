package com.noobclaw.groovelens

import android.app.Activity
import com.android.billingclient.api.*
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlin.coroutines.resume

class PlayBilling(private val activity: Activity) : BillingGateway {
    override var update: (Checkout) -> Unit = {}
    var disconnected: () -> Unit = {}
    private val connectLock = Mutex()
    private var details: ProductDetails? = null
    private val client = BillingClient.newBuilder(activity.applicationContext)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .setListener { result, purchases -> update(Checkout(code(result), purchases.orEmpty().map(::order))) }
        .build()

    private fun order(p: Purchase) = Order(p.products, p.purchaseToken,
        p.purchaseState == Purchase.PurchaseState.PURCHASED, p.purchaseState == Purchase.PurchaseState.PENDING, p.isAcknowledged)
    private fun code(r: BillingResult) = when (r.responseCode) {
        BillingClient.BillingResponseCode.OK -> StoreCode.Ok
        BillingClient.BillingResponseCode.USER_CANCELED -> StoreCode.Canceled
        BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> StoreCode.Owned
        else -> StoreCode.Error
    }
    private suspend fun connect() = connectLock.withLock {
        if (!client.isReady) {
            val ok = suspendCancellableCoroutine<Boolean> { cont ->
                client.startConnection(object : BillingClientStateListener {
                    override fun onBillingSetupFinished(result: BillingResult) { if (cont.isActive) cont.resume(code(result) == StoreCode.Ok) }
                    override fun onBillingServiceDisconnected() { details = null; disconnected() }
                })
            }
            check(ok)
        }
    }
    override suspend fun price(): String? {
        connect()
        val product = QueryProductDetailsParams.Product.newBuilder().setProductId(PRO_ID)
            .setProductType(BillingClient.ProductType.INAPP).build()
        val params = QueryProductDetailsParams.newBuilder().setProductList(listOf(product)).build()
        return suspendCancellableCoroutine { cont ->
            client.queryProductDetailsAsync(params) { r, response ->
                if (cont.isActive) {
                    details = response.productDetailsList.firstOrNull { code(r) == StoreCode.Ok && it.productId == PRO_ID }
                    cont.resume(details?.unlockOffer?.formattedPrice)
                }
            }
        }
    }
    override suspend fun inventory(): List<Order> {
        connect()
        val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
        val reply = suspendCancellableCoroutine<Checkout> { cont ->
            client.queryPurchasesAsync(params) { r, purchases ->
                if (cont.isActive) cont.resume(Checkout(code(r), purchases.map(::order)))
            }
        }
        check(reply.code == StoreCode.Ok)
        return reply.orders
    }
    override suspend fun acknowledge(token: String): Boolean = suspendCancellableCoroutine { cont ->
        client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build()) {
            if (cont.isActive) cont.resume(code(it) == StoreCode.Ok)
        }
    }
    override fun launch(): StoreCode {
        val current = details ?: return StoreCode.Error
        val offer = current.unlockOffer ?: return StoreCode.Error
        val product = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(current)
            .apply {
                val token = offer.offerToken
                if (!token.isNullOrEmpty()) setOfferToken(token)
            }
            .build()
        return code(client.launchBillingFlow(activity, BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(product)).build()))
    }
    fun close() { disconnected = {}; client.endConnection() }
}

private val ProductDetails.unlockOffer: ProductDetails.OneTimePurchaseOfferDetails?
    get() = oneTimePurchaseOfferDetailsList?.firstOrNull { it.purchaseOptionId == "buy" }
        ?: oneTimePurchaseOfferDetails
        ?: oneTimePurchaseOfferDetailsList?.firstOrNull()
