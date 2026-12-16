package com.laura.quiltcut

import android.app.Activity
import androidx.compose.runtime.*
import com.android.billingclient.api.*
import com.android.billingclient.api.BillingClient.BillingResponseCode as Code

private const val SKU="com.laura.quiltcut.pro_unlock"

class Store(private val activity:Activity) : PurchasesUpdatedListener {
    private val prefs=activity.getSharedPreferences("store",0)
    var pro by mutableStateOf(prefs.getBoolean(SKU,false))
        private set
    var price by mutableStateOf("$14.99")
    var status by mutableStateOf("")
    var busy by mutableStateOf(false)
    private val client=BillingClient.newBuilder(activity).setListener(this)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build()).build()
    private var connecting=false
    private var waiting=""
    private var closed=false

    fun connect(action:String="") {
        if(closed) return
        if(action.isNotEmpty()) { waiting=action; busy=true; status="" }
        if(client.isReady) { refresh(); return }
        if(connecting) return
        connecting=true
        client.startConnection(object:BillingClientStateListener {
            override fun onBillingSetupFinished(result:BillingResult) {
                connecting=false
                if(result.responseCode==Code.OK) refresh() else fail()
            }
            override fun onBillingServiceDisconnected() { connecting=false; fail() }
        })
    }
    private fun fail() {
        if(busy) status="error"
        waiting=""
        busy=false
    }
    private fun refresh() {
        val action=waiting
        waiting=""
        if(action!="unlock") {
            val query=QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
            client.queryPurchasesAsync(query) { result,purchases ->
                activity.runOnUiThread {
                    if(result.responseCode==Code.OK) accept(purchases,true,action=="restore")
                    else if(action=="restore") fail()
                }
            }
        }
        val item=QueryProductDetailsParams.Product.newBuilder().setProductId(SKU)
            .setProductType(BillingClient.ProductType.INAPP).build()
        client.loadItem(QueryProductDetailsParams.newBuilder().setProductList(listOf(item)).build()) { details ->
            activity.runOnUiThread {
                if(closed) return@runOnUiThread
                details?.oneTimePurchaseOfferDetails?.formattedPrice?.let { price=it }
                if(action=="unlock") {
                    if(details==null) { fail(); return@runOnUiThread }
                    val offer=BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(details).build()
                    val response=client.launchBillingFlow(activity,BillingFlowParams.newBuilder()
                        .setProductDetailsParamsList(listOf(offer)).build())
                    when(response.responseCode) {
                        Code.OK -> Unit
                        Code.ITEM_ALREADY_OWNED -> connect("restore")
                        else -> fail()
                    }
                }
            }
        }
    }
    override fun onPurchasesUpdated(result:BillingResult,purchases:MutableList<Purchase>?) {
        when(result.responseCode) {
            Code.OK -> accept(purchases.orEmpty(),false,true)
            Code.USER_CANCELED -> { busy=false; status="" }
            Code.ITEM_ALREADY_OWNED -> connect("restore")
            else -> fail()
        }
    }
    private fun accept(items:List<Purchase>,authoritative:Boolean,notify:Boolean) {
        if(closed) return
        val owned=items.filter { SKU in it.products }
        val purchase=owned.firstOrNull { it.purchaseState==Purchase.PurchaseState.PURCHASED }
        if(purchase!=null || authoritative) {
            pro=purchase!=null
            prefs.edit().putBoolean(SKU,pro).apply()
        }
        if(notify) {
            busy=false
            status=when {
                pro -> "done"
                owned.any { it.purchaseState==Purchase.PurchaseState.PENDING } -> "pending"
                else -> "none"
            }
        }
        if(purchase!=null && !purchase.isAcknowledged) {
            val ack=AcknowledgePurchaseParams.newBuilder().setPurchaseToken(purchase.purchaseToken).build()
            client.acknowledgePurchase(ack) { result ->
                if(result.responseCode!=Code.OK) activity.runOnUiThread { status="error" }
            }
        }
    }
    fun close() { closed=true; client.endConnection() }
}
