package com.laura.meadowhex;

import android.app.Activity;
import com.taptap.payment.iap.api.*;
import com.taptap.payment.iap.api.bean.ProductDetails;
import com.taptap.payment.iap.api.bean.Purchase;
import com.taptap.payment.protocol.bean.TapPaymentResponseCode;
import java.util.Collections;
import java.util.List;
import java.util.function.Consumer;
import java.util.function.BiConsumer;

final class PaymentCallbacks {
    static String price(ProductDetails product) {
        if (product.getOneTimePurchaseOfferDetails() == null) return null;
        return product.getOneTimePurchaseOfferDetails().getFormatterPrice();
    }

    static void query(TapTapIAP api, QueryProductDetailsParams params, Consumer<List<ProductDetails>> callback) {
        api.queryProductDetailsAsync(params, (result, items, missing) -> {
            if (result.getResponseCode() == TapPaymentResponseCode.OK && items != null)
                callback.accept(items);
            else callback.accept(Collections.emptyList());
        });
    }

    static void launch(TapTapIAP api, Activity activity, BillingFlowParams params,
                       BiConsumer<TapPaymentResponseCode,Purchase> callback) {
        TapPaymentResponseCode started = api.launchBillingFlow(activity,params,
            (result,purchase) -> callback.accept(result.getResponseCode(),purchase)).getResponseCode();
        if (started != TapPaymentResponseCode.OK) callback.accept(started,null);
    }

    static void recover(TapTapIAP api, Consumer<List<Purchase>> callback) {
        api.queryUnfinishedPurchaseAsync((result,items) -> {
            if (result.getResponseCode() == TapPaymentResponseCode.OK && items != null)
                callback.accept(items);
        });
    }

    static void finish(TapTapIAP api, FinishPurchaseParams params, Consumer<Boolean> callback) {
        api.finishPurchaseAsync(params, (result,purchase) ->
            callback.accept(result.getResponseCode() == TapPaymentResponseCode.OK));
    }
}
