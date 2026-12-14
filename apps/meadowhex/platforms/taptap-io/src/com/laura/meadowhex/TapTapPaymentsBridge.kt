package com.laura.meadowhex

import com.taptap.sdk.core.TapTapSdk
import com.taptap.sdk.core.TapTapSdkOptions
import com.taptap.sdk.core.TapTapRegion
import com.taptap.payment.iap.api.*
import com.taptap.payment.iap.api.bean.ProductDetails
import com.taptap.payment.iap.api.bean.Purchase
import com.taptap.payment.protocol.bean.TapPaymentResponseCode as Code

typealias BillingBridge = TapTapPaymentsBridge

class TapTapPaymentsBridge(private val activity:MainActivity) {
    private val details=mutableMapOf<String,ProductDetails>()
    private val pending=mutableMapOf<String,Purchase>()
    private val iap:TapTapIAP? = if(BuildConfig.TAP_ID.isBlank()||BuildConfig.TAP_TOKEN.isBlank()) null else {
        TapTapSdk.init(activity.applicationContext,
            TapTapSdkOptions(BuildConfig.TAP_ID,BuildConfig.TAP_TOKEN,TapTapRegion.GLOBAL))
        TapTapIAP.newBuilder().build()
    }

    fun fetch(){
        val api=iap ?: return activity.prices(emptyMap())
        val query=QueryProductDetailsParams.newBuilder().setProductList(products.map {
            QueryProductDetailsParams.Product.newBuilder().setProductId(it)
                .setProductType(ITapIAP.ProductType.INAPP).build()
        }).build()
        PaymentCallbacks.query(api,query){ rows ->
            activity.runOnUiThread {
                details.clear()
                rows.forEach { details[it.productId]=it }
                activity.prices(details.mapNotNull { (key,item) ->
                    PaymentCallbacks.price(item)?.let { key to it }
                }.toMap())
            }
        }
    }

    fun buy(id:String){
        val item=details[id] ?: return fetch()
        val single=BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(item).build()
        val params=BillingFlowParams.newBuilder().setProductDetailsParams(single).build()
        PaymentCallbacks.launch(iap ?: return,activity,params){ code,purchase ->
            activity.runOnUiThread {
                when(code){
                    Code.OK -> purchase?.let(::deliver)
                    Code.ITEM_ALREADY_OWNED -> {
                        if(id in products.take(2))activity.grant(id,"owned:"+id)
                        restore()
                    }
                    Code.USER_CANCELED -> Unit
                    else -> activity.failure()
                }
            }
        }
    }

    private fun deliver(p:Purchase){
        if(p.purchaseState!=Purchase.PurchaseState.PURCHASED)return
        val token=p.purchaseToken
        if(token.isNullOrBlank() || p.productId !in products)return
        pending[token]=p
        activity.grant(p.productId,token)
    }

    // Called on ready and onResume. A lost callback is safe to replay.
    fun restore(){
        PaymentCallbacks.recover(iap ?: return){ purchases ->
            activity.runOnUiThread { purchases.forEach(::deliver) }
        }
    }
    fun finish(token:String){
        val p=pending.remove(token) ?: return
        val params=FinishPurchaseParams.newBuilder().setId(p.orderId).setPurchaseToken(token).build()
        PaymentCallbacks.finish(iap ?: return,params){ ok -> if(!ok)activity.failure() }
    }
    fun review(){ activity.failure() } // Listing URL is supplied by TAPTAP_IO_REVIEW_URL.
    fun close(){ pending.clear() }
}
