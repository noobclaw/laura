package com.laura.meadowhex

import com.android.billingclient.api.*
import com.android.billingclient.api.BillingClient.BillingResponseCode as Code
import com.android.billingclient.api.BillingClient.ProductType.INAPP
import com.google.android.play.core.review.ReviewManagerFactory

class BillingBridge(private val activity:MainActivity): PurchasesUpdatedListener, BillingClientStateListener {
    private val client = BillingClient.newBuilder(activity).setListener(this)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build()).build()
    private var connecting=false
    private val details=mutableMapOf<String,ProductDetails>()
    private val pending=mutableMapOf<String,Purchase>()
    private fun connected():Boolean {
        if(client.isReady)return true
        if(!connecting){ connecting=true;client.startConnection(this) }
        return false
    }
    override fun onBillingServiceDisconnected(){ connecting=false }
    override fun onBillingSetupFinished(result:BillingResult){
        connecting=false
        if(result.responseCode==Code.OK){ fetch();restore() } else activity.prices(emptyMap())
    }
    fun fetch(){
        if(!connected())return
        val query=QueryProductDetailsParams.newBuilder().setProductList(products.map {
            QueryProductDetailsParams.Product.newBuilder().setProductId(it).setProductType(INAPP).build()
        }).build()
        client.queryProductDetailsAsync(query){ result,list ->
            details.clear()
            if(result.responseCode==Code.OK)list.forEach { details[it.productId]=it }
            activity.prices(details.mapNotNull { (id,p) -> p.oneTimePurchaseOfferDetails?.formattedPrice?.let { id to it } }.toMap())
        }
    }
    fun buy(id:String){
        val detail=details[id] ?: return fetch()
        val entry=BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(detail).build()
        val result=client.launchBillingFlow(activity,BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(entry)).build())
        when(result.responseCode){
            Code.ITEM_ALREADY_OWNED -> restore()
            Code.OK,Code.USER_CANCELED -> Unit
            else -> activity.failure()
        }
    }
    override fun onPurchasesUpdated(result:BillingResult,list:MutableList<Purchase>?){
        when(result.responseCode){
            Code.OK -> list?.forEach(::deliver)
            Code.ITEM_ALREADY_OWNED -> restore()
            Code.USER_CANCELED -> Unit
            else -> activity.failure()
        }
    }
    private fun deliver(p:Purchase){
        if(p.purchaseState!=Purchase.PurchaseState.PURCHASED)return
        val sku=p.products.singleOrNull() ?: return
        if(sku !in products)return
        pending[p.purchaseToken]=p
        activity.grant(sku,p.purchaseToken)
    }
    fun finish(token:String){
        val p=pending.remove(token) ?: return
        if(p.products.first() in consumables){
            client.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build()){ result,_ ->
                if(result.responseCode!=Code.OK)activity.failure()
            }
        } else if(!p.isAcknowledged){
            client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build()){
                if(it.responseCode!=Code.OK)activity.failure()
            }
        }
    }
    fun restore(){
        if(!connected())return
        client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(INAPP).build()){ result,list ->
            if(result.responseCode==Code.OK)list.forEach(::deliver)
        }
    }
    fun review(){
        val manager=ReviewManagerFactory.create(activity)
        manager.requestReviewFlow().addOnSuccessListener { manager.launchReviewFlow(activity,it) }
    }
    fun close(){ client.endConnection() }
}
