package com.noobclaw.accord

import android.app.Activity
import com.android.billingclient.api.*
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlin.coroutines.resume

class PlayBillingGateway(private val activity: Activity) : BillingGateway {
    override var updates: (Purchases) -> Unit = {}
    private val connection = Mutex()
    private var details: ProductDetails? = null
    private val client = BillingClient.newBuilder(activity.applicationContext)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .setListener { result, items -> updates(Purchases(result.code(), items.orEmpty().map { it.receipt() })) }
        .build()

    private fun BillingResult.code() = when (responseCode) {
        BillingClient.BillingResponseCode.OK -> PlayResult.OK
        BillingClient.BillingResponseCode.USER_CANCELED -> PlayResult.CANCELED
        BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> PlayResult.OWNED
        else -> PlayResult.ERROR
    }

    private fun Purchase.receipt() = Receipt(products, purchaseToken,
        purchaseState == Purchase.PurchaseState.PURCHASED,
        purchaseState == Purchase.PurchaseState.PENDING, isAcknowledged)

    private suspend fun ready(): Boolean = connection.withLock {
        if (client.isReady) true else suspendCancellableCoroutine { cont ->
            client.startConnection(object : BillingClientStateListener {
                override fun onBillingSetupFinished(result: BillingResult) {
                    if (cont.isActive) cont.resume(result.code() == PlayResult.OK)
                }
                override fun onBillingServiceDisconnected() {
                    if (cont.isActive) cont.resume(false)
                }
            })
        }
    }

    override suspend fun price(): String? {
        if (!ready()) return null
        val product = QueryProductDetailsParams.Product.newBuilder().setProductId(PRO_PRODUCT)
            .setProductType(BillingClient.ProductType.INAPP).build()
        val params = QueryProductDetailsParams.newBuilder().setProductList(listOf(product)).build()
        return suspendCancellableCoroutine { cont ->
            client.queryProductDetailsAsync(params) { result, response ->
                if (cont.isActive) {
                    details = response.productDetailsList.firstOrNull { it.productId == PRO_PRODUCT && result.code() == PlayResult.OK }
                    cont.resume(details?.unlockOffer?.formattedPrice)
                }
            }
        }
    }

    override suspend fun owned(): Purchases {
        if (!ready()) return Purchases(PlayResult.ERROR)
        val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
        return suspendCancellableCoroutine { cont ->
            client.queryPurchasesAsync(params) { result, items ->
                if (cont.isActive) cont.resume(Purchases(result.code(), items.map { it.receipt() }))
            }
        }
    }

    override suspend fun launch(): PlayResult {
        if (!ready()) return PlayResult.ERROR
        val item = details ?: return PlayResult.ERROR
        val offer = item.unlockOffer ?: return PlayResult.ERROR
        val params = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(item)
            .apply {
                val token = offer.offerToken
                if (!token.isNullOrEmpty()) setOfferToken(token)
            }
            .build()
        return client.launchBillingFlow(activity,
            BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(params)).build()).code()
    }

    override suspend fun acknowledge(token: String): Boolean {
        if (!ready()) return false
        val params = AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build()
        return suspendCancellableCoroutine { cont ->
            client.acknowledgePurchase(params) { result ->
                if (cont.isActive) cont.resume(result.code() == PlayResult.OK)
            }
        }
    }

    override fun close() = client.endConnection()
}

private val ProductDetails.unlockOffer: ProductDetails.OneTimePurchaseOfferDetails?
    get() = oneTimePurchaseOfferDetailsList?.firstOrNull { it.purchaseOptionId == "buy" }
        ?: oneTimePurchaseOfferDetails
        ?: oneTimePurchaseOfferDetailsList?.firstOrNull()
