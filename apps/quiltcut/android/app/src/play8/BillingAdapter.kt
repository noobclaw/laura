package com.laura.quiltcut

import com.android.billingclient.api.*

fun BillingClient.loadItem(query:QueryProductDetailsParams, receive:(ProductDetails?)->Unit) {
    queryProductDetailsAsync(query) { result, products ->
        receive(if(result.responseCode==BillingClient.BillingResponseCode.OK)
            products.productDetailsList.firstOrNull() else null)
    }
}
