package com.laura.piperule

import android.app.Activity
import android.content.SharedPreferences
import androidx.compose.runtime.*
import com.android.billingclient.api.*
import com.android.billingclient.api.BillingClient.BillingResponseCode.*
import com.laura.piperule.R.string as S

class BillingManager(private val activity: Activity,private val prefs:SharedPreferences) : PurchasesUpdatedListener {
    companion object { const val ID="com.laura.piperule.pro_unlock" }
    var pro by mutableStateOf(prefs.getBoolean(ID,false))
        private set
    var price by mutableStateOf("$14.99")
    var status by mutableIntStateOf(0)
    private var product: ProductDetails?=null
    private var connecting=false
    private val client=BillingClient.newBuilder(activity.applicationContext)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .enableAutoServiceReconnection().setListener(this).build()

    fun refresh(manual:Boolean=false) {
        if (client.isReady) { query(manual);return }
        if(connecting) return
        connecting=true
        client.startConnection(object:BillingClientStateListener {
            override fun onBillingSetupFinished(result:BillingResult) {
                connecting=false
                if(result.responseCode==OK) query(manual) else if(manual) status=S.failed
            }
            override fun onBillingServiceDisconnected() { connecting=false }
        })
    }
    private fun query(manual:Boolean) {
        val item=QueryProductDetailsParams.Product.newBuilder().setProductId(ID)
            .setProductType(BillingClient.ProductType.INAPP).build()
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(listOf(item)).build()) { result, data ->
            if(result.responseCode==OK) {
                product=data.productDetailsList.firstOrNull { it.productId==ID }
                product?.oneTimePurchaseOfferDetails?.formattedPrice?.let { price=it }
            }
        }
        client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()) { r,list ->
            if(r.responseCode==OK) {
                val own=list.firstOrNull { ID in it.products }
                if(own!=null) process(own,manual)
                else if(manual) { grant(false);status=S.none_found }
            } else if(manual) status=S.failed
        }
    }
    private fun grant(value:Boolean) {
        pro=value
        prefs.edit().putBoolean(ID,value).apply()
    }
    private fun process(p:Purchase,manual:Boolean) {
        if(ID !in p.products) return
        when(p.purchaseState) {
            Purchase.PurchaseState.PURCHASED -> {
                grant(true)
                status=if(manual) S.active else 0
                if(!p.isAcknowledged) {
                    val params=AcknowledgePurchaseParams.newBuilder().setPurchaseToken(p.purchaseToken).build()
                    client.acknowledgePurchase(params) { if(it.responseCode!=OK) status=S.failed }
                }
            }
            Purchase.PurchaseState.PENDING -> status=S.pending
        }
    }
    fun buy() {
        val p=product
        if(p==null || !client.isReady) {refresh(); status=S.failed;return}
        val item=BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(p).build()
        val params=BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(item)).build()
        val result=client.launchBillingFlow(activity,params)
        if(result.responseCode==ITEM_ALREADY_OWNED) refresh(true)
        else if(result.responseCode!=OK && result.responseCode!=USER_CANCELED) status=S.failed
    }
    override fun onPurchasesUpdated(result:BillingResult,purchases:MutableList<Purchase>?) {
        when(result.responseCode) {
            OK -> purchases?.forEach { process(it,false) }
            USER_CANCELED -> status=0
            ITEM_ALREADY_OWNED -> refresh(true)
            else -> status=S.failed
        }
    }
    fun close() = client.endConnection()
}
