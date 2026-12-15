package com.laura.pegburst

import com.android.billingclient.api.*
import com.android.billingclient.api.BillingClient.BillingResponseCode as RC
import com.google.android.play.core.review.ReviewManagerFactory

class Store(private val host: MainActivity) {
    private val details=mutableMapOf<String,ProductDetails>()
    private val pending=mutableMapOf<String,Purchase>()
    private val billing=BillingClient.newBuilder(host)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .setListener{ result, list ->
            when(result.responseCode){
                RC.OK -> list?.forEach(::deliver)
                RC.ITEM_ALREADY_OWNED -> recover()
                RC.USER_CANCELED -> Unit
                else -> host.failure()
            }
        }.build()
    private val catalogIds = listOf(
        "com.laura.pegburst.starter_pack",
        "com.laura.pegburst.full_unlock",
        "com.laura.pegburst.table_pack_1",
        "com.laura.pegburst.reroll_pack_s",
        "com.laura.pegburst.multiball_pack",
        "com.laura.pegburst.reroll_pack_m",
        "com.laura.pegburst.reroll_pack_l"
    )
    fun catalog(ids:List<String>){
        if(ids.toSet()!=catalogIds.toSet())return host.failure()
        if(!billing.isReady){
            billing.startConnection(object:BillingClientStateListener{
                override fun onBillingServiceDisconnected(){host.prices(emptyMap())}
                override fun onBillingSetupFinished(r:BillingResult){
                    if(r.responseCode==RC.OK)catalog(ids) else host.prices(emptyMap())
                }
            })
            return
        }
        val query=QueryProductDetailsParams.newBuilder().setProductList(ids.map{
            QueryProductDetailsParams.Product.newBuilder().setProductId(it)
                .setProductType(BillingClient.ProductType.INAPP).build()
        }).build()
        billing.queryProductDetailsAsync(query){_,items->
            details.clear()
            items.forEach { details[it.productId]=it }
            host.prices(details.mapNotNull{(key,v)->v.oneTimePurchaseOfferDetails?.formattedPrice?.let{key to it}}.toMap())
        }
        recover()
    }
    fun recover(){
        if(!billing.isReady)return host.failure()
        val q=QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
        billing.queryPurchasesAsync(q){r,list->
            if(r.responseCode==RC.OK)list.forEach(::deliver) else host.failure()
        }
    }
    private fun deliver(p:Purchase){
        if(p.purchaseState!=Purchase.PurchaseState.PURCHASED)return
        val id=p.products.singleOrNull()?:return
        if(id !in catalogIds)return
        pending[p.purchaseToken]=p
        host.grant(id,p.purchaseToken)
    }
    fun buy(id:String){
        val product=details[id]?:return host.failure()
        val item=BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(product).build()
        val params=BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(item)).build()
        when(billing.launchBillingFlow(host,params).responseCode){
            RC.ITEM_ALREADY_OWNED->recover()
            RC.OK->Unit
            else->host.failure()
        }
    }
    fun finish(token:String){
        val p=pending.remove(token)?:return
        if(p.products.first() in catalogIds.drop(3)){
            billing.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build()){r,_->
                if(r.responseCode!=RC.OK) host.failure()
            }
        }else if(!p.isAcknowledged){
            billing.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build()){
                if(it.responseCode!=RC.OK) host.failure()
            }
        }
    }
    fun review(){
        val manager=ReviewManagerFactory.create(host)
        manager.requestReviewFlow().addOnSuccessListener { manager.launchReviewFlow(host,it) }
    }
    fun close()=billing.endConnection()
}
