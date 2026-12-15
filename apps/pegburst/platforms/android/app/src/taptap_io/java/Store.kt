package com.laura.pegburst

import com.taptap.sdk.core.TapTapSdk
import com.taptap.sdk.core.TapTapRegion
import com.taptap.sdk.core.TapTapSdkOptions
import com.taptap.payment.iap.api.*
import com.taptap.payment.iap.api.bean.ProductDetails
import com.taptap.payment.iap.api.bean.Purchase
import com.taptap.payment.protocol.bean.TapPaymentResponseCode as Code

class Store(private val host: MainActivity){
    private val items=mutableMapOf<String,ProductDetails>()
    private val pending=mutableMapOf<String,Purchase>()
    private val client:TapTapIAP? = run {
        val id=BuildConfig.TAPTAP_CLIENT_ID
        val token=BuildConfig.TAPTAP_CLIENT_TOKEN
        if(id.isEmpty() || token.isEmpty())null else {
            TapTapSdk.init(host.applicationContext,TapTapSdkOptions(id,token,TapTapRegion.GLOBAL))
            TapTapIAP.newBuilder().build()
        }
    }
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
        val api=client?:return host.prices(emptyMap())
        val list=ids.map{sku ->
            QueryProductDetailsParams.Product.newBuilder().setProductType(ITapIAP.ProductType.INAPP)
                .setProductId(sku).build()
        }
        api.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(list).build()){r,rows,_->
            items.clear()
            if(r.responseCode==Code.OK)rows?.forEach{items[it.productId]=it}
            host.prices(items.mapNotNull{(id,item)->item.oneTimePurchaseOfferDetails?.formatterPrice?.let{id to it}}.toMap())
        }
        recover()
    }
    fun buy(id:String){
        val api=client?:return host.failure()
        val item=items[id]?:return host.failure()
        val params=BillingFlowParams.newBuilder().setProductDetailsParams(
            BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(item).build()).build()
        val result=api.launchBillingFlow(host,params){r,p->
            if(r.responseCode==Code.ITEM_ALREADY_OWNED)recover()
            else if(r.responseCode==Code.OK && p!=null)deliver(p)
            else host.failure()
        }
        if(result.responseCode==Code.ITEM_ALREADY_OWNED)recover()
        else if(result.responseCode!=Code.OK)host.failure()
    }
    private fun deliver(p:Purchase){
        if(p.purchaseState!=Purchase.PurchaseState.PURCHASED)return
        val token=p.purchaseToken
        if(token.isNullOrBlank()||p.productId !in catalogIds)return
        pending[token]=p
        host.grant(p.productId,token)
    }
    fun recover(){
        val api=client?:return host.failure()
        api.queryUnfinishedPurchaseAsync{r,items->
            if(r.responseCode==Code.OK)items?.forEach(::deliver) else host.failure()
        }
    }
    fun finish(token:String){
        val p=pending.remove(token)?:return
        val request=FinishPurchaseParams.newBuilder().setPurchaseToken(token).setId(p.orderId).build()
        client?.finishPurchaseAsync(request){r,_-> if(r.responseCode!=Code.OK)host.failure()}
    }
    fun review()=Unit
    fun close()=Unit
}
