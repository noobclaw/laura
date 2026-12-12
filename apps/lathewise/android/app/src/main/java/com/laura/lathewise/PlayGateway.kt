package com.laura.lathewise

import android.app.Activity
import android.app.Application
import android.content.Context
import android.os.SystemClock
import com.android.billingclient.api.*
import kotlinx.coroutines.*
import java.lang.ref.WeakReference
import kotlin.coroutines.resume

class LathewiseApp : Application() {
    val workshop by lazy { WorkshopStore(this) }
    lateinit var play: PlayGateway
    lateinit var billing: ProBillingRepository
    private var running = false
    private var owners = 0

    fun openBilling() {
        owners++
        if (running) return
        running = true
        play = PlayGateway(this)
        val prefs = getSharedPreferences("license", MODE_PRIVATE)
        val store = object : Entitlements {
            override var pro: Boolean
                get() = prefs.getBoolean("pro", false)
                set(value) { prefs.edit().putBoolean("pro", value).commit() }
            override var pending: Boolean
                get() = prefs.getBoolean("pending", false)
                set(value) { prefs.edit().putBoolean("pending", value).commit() }
            override var needsAck: Boolean
                get() = prefs.getBoolean("ack", false)
                set(value) { prefs.edit().putBoolean("ack", value).commit() }
        }
        billing = ProBillingRepository(play, store, CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate), SystemClock::elapsedRealtime)
        billing.reconnect()
    }

    fun release(activity: Activity) {
        if (play.activity.get() === activity) play.activity.clear()
        owners--
        if (running && owners == 0 && !activity.isChangingConfigurations && !billing.needsAcknowledgement) {
            billing.close()
            running = false
        }
    }
}

class PlayGateway(context: Context) : BillingGateway {
    var activity = WeakReference<Activity>(null)
    override var onUpdate: (Update) -> Unit = {}
    override var onDisconnect: () -> Unit = {}
    private var details: ProductDetails? = null
    private val client = BillingClient.newBuilder(context.applicationContext)
        .setListener { result, orders -> onUpdate(Update(result.code(), orders.orEmpty().map { it.order() })) }
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .build()

    private fun BillingResult.code() = when (responseCode) {
        BillingClient.BillingResponseCode.OK -> ResultCode.OK
        BillingClient.BillingResponseCode.USER_CANCELED -> ResultCode.CANCELED
        BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> ResultCode.OWNED
        else -> ResultCode.ERROR
    }

    private fun Purchase.order() = Order(products, purchaseToken, when (purchaseState) {
        Purchase.PurchaseState.PURCHASED -> Payment.PURCHASED
        Purchase.PurchaseState.PENDING -> Payment.PENDING
        else -> Payment.UNKNOWN
    }, isAcknowledged)

    override suspend fun connect(): Boolean {
        if (client.isReady) return true
        return suspendCancellableCoroutine { cont ->
            client.startConnection(object : BillingClientStateListener {
                override fun onBillingSetupFinished(result: BillingResult) {
                    if (cont.isActive) cont.resume(result.code() == ResultCode.OK)
                }
                override fun onBillingServiceDisconnected() {
                    details = null
                    if (cont.isActive) cont.resume(false)
                    onDisconnect()
                }
            })
        }
    }

    override suspend fun price(product: String): String? = suspendCancellableCoroutine { cont ->
        val item = QueryProductDetailsParams.Product.newBuilder().setProductId(product)
            .setProductType(BillingClient.ProductType.INAPP).build()
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(listOf(item)).build()) { result, response ->
            if (cont.isActive) {
                details = response.productDetailsList.firstOrNull { result.code() == ResultCode.OK && it.productId == product }
                cont.resume(details?.unlockOffer?.formattedPrice)
            }
        }
    }

    override fun launch(product: String): ResultCode {
        val host = activity.get() ?: return ResultCode.ERROR
        val item = details?.takeIf { it.productId == product } ?: return ResultCode.ERROR
        val offer = item.unlockOffer ?: return ResultCode.ERROR
        val params = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(item)
            .apply {
                val token = offer.offerToken
                if (!token.isNullOrEmpty()) setOfferToken(token)
            }
            .build()
        return client.launchBillingFlow(host, BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(params)).build()).code()
    }

    override suspend fun purchases(): Update = suspendCancellableCoroutine { cont ->
        val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
        client.queryPurchasesAsync(params) { result, list ->
            if (cont.isActive) cont.resume(Update(result.code(), list.map { it.order() }))
        }
    }

    override fun close() {
        activity.clear()
        client.endConnection()
    }

    override suspend fun acknowledge(token: String): Boolean = suspendCancellableCoroutine { cont ->
        client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build()) {
            if (cont.isActive) cont.resume(it.code() == ResultCode.OK)
        }
    }
}

private val ProductDetails.unlockOffer: ProductDetails.OneTimePurchaseOfferDetails?
    get() = oneTimePurchaseOfferDetailsList?.firstOrNull { it.purchaseOptionId == "buy" }
        ?: oneTimePurchaseOfferDetails
        ?: oneTimePurchaseOfferDetailsList?.firstOrNull()
