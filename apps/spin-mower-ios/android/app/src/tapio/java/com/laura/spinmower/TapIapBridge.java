// TapTap international (taptap.io) Android build only: compiled when Gradle gets -Ptapio=true
// (android/app/build.gradle.kts). Bridges TapTap Payments (TapTapIAP 4.10.1, TapTapRegion.GLOBAL) to lib/main.dart
// over the MethodChannel com.laura.spinmower/tapiap. Java so the SDK's single-method listeners take lambdas.
//
// Dart -> native: init {clientId, clientToken} -> bool
//                 products {ids} -> [{id, price}]          (price = the SDK's localized price text)
//                 buy {id} -> "started" | "owned" | error   ("owned": a non-consumable this account already bought)
//                 finish {orderId, purchaseToken} -> bool
//                 unfinished -> count                       (each unfinished purchase is re-sent as a 'purchase' event)
// native -> Dart: purchase {state: purchased|pending|cancelled|owned|failed, productId?, orderId?, purchaseToken?}
package com.laura.spinmower;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;

import com.taptap.payment.iap.api.BillingFlowParams;
import com.taptap.payment.iap.api.FinishPurchaseParams;
import com.taptap.payment.iap.api.ITapIAP;
import com.taptap.payment.iap.api.QueryProductDetailsParams;
import com.taptap.payment.iap.api.TapTapIAP;
import com.taptap.payment.iap.api.bean.ProductDetails;
import com.taptap.payment.iap.api.bean.Purchase;
import com.taptap.payment.protocol.bean.TapPaymentResult;
import com.taptap.sdk.core.TapTapRegion;
import com.taptap.sdk.core.TapTapSdk;
import com.taptap.sdk.core.TapTapSdkOptions;

import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public class TapIapBridge implements MethodChannel.MethodCallHandler {
    private final Activity activity;
    private final MethodChannel channel;
    private final Handler main = new Handler(Looper.getMainLooper());
    private TapTapIAP iap;
    private final Map<String, ProductDetails> details = new HashMap<>();
    // productId of the purchase flow in progress, so an "already owned" answer can name the product.
    private String buying;

    public TapIapBridge(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        this.channel = new MethodChannel(messenger, "com.laura.spinmower/tapiap");
        channel.setMethodCallHandler(this);
    }

    private static String code(TapPaymentResult r) { return r == null ? "" : String.valueOf(r.getResponseCode()); }
    private static boolean ok(TapPaymentResult r) { return "OK".equals(code(r)); }
    private static boolean owned(TapPaymentResult r) { return code(r).toUpperCase().contains("ALREADY_OWNED"); }

    @Override
    public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        try {
            switch (call.method) {
                case "init": {
                    if (iap == null) {
                        String id = call.argument("clientId"), token = call.argument("clientToken");
                        if (id == null || id.isEmpty() || token == null || token.isEmpty()) { result.success(false); return; }
                        TapTapSdk.init(activity, new TapTapSdkOptions(id, token, TapTapRegion.GLOBAL));
                        iap = TapTapIAP.newBuilder().build();
                    }
                    result.success(true);
                    return;
                }
                case "products": {
                    if (iap == null) { result.success(new ArrayList<>()); return; }
                    List<String> ids = call.argument("ids");
                    List<QueryProductDetailsParams.Product> list = new ArrayList<>();
                    if (ids != null) for (String id : ids) list.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(ITapIAP.ProductType.INAPP).build());
                    iap.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(list).build(), (r, products, unavailable) -> {
                        List<Map<String, String>> out = new ArrayList<>();
                        if (products != null) for (ProductDetails p : products) {
                            details.put(p.getProductId(), p);
                            Map<String, String> m = new HashMap<>();
                            m.put("id", p.getProductId());
                            m.put("price", priceOf(p));
                            out.add(m);
                        }
                        main.post(() -> result.success(out));
                    });
                    return;
                }
                case "buy": {
                    if (iap == null) { result.error("unavailable", null, null); return; }
                    String id = call.argument("id");
                    ProductDetails p = details.get(id);
                    if (p == null) { result.error("unknownProduct", null, null); return; }
                    BillingFlowParams params = BillingFlowParams.newBuilder()
                            .setProductDetailsParams(BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(p).build())
                            .build();
                    buying = id;
                    TapPaymentResult started = iap.launchBillingFlow(activity, params, (r, purchase) -> send(r, purchase));
                    if (ok(started)) result.success("started");
                    else if (owned(started)) { buying = null; result.success("owned"); }
                    else { buying = null; result.error(code(started).isEmpty() ? "failed" : code(started), started == null ? null : started.getDebugMessage(), null); }
                    return;
                }
                case "finish": {
                    if (iap == null) { result.success(false); return; }
                    String orderId = call.argument("orderId"), token = call.argument("purchaseToken");
                    FinishPurchaseParams params = FinishPurchaseParams.newBuilder()
                            .setId(orderId == null ? "" : orderId)
                            .setPurchaseToken(token == null ? "" : token)
                            .build();
                    iap.finishPurchaseAsync(params, (r, purchase) -> main.post(() -> result.success(ok(r))));
                    return;
                }
                case "unfinished": {
                    if (iap == null) { result.success(0); return; }
                    iap.queryUnfinishedPurchaseAsync((r, purchases) -> {
                        int n = 0;
                        if (purchases != null) for (Purchase p : purchases) { sendPurchase("purchased", p); n++; }
                        final int count = n;
                        main.post(() -> result.success(count));
                    });
                    return;
                }
                default:
                    result.notImplemented();
            }
        } catch (Throwable e) {
            result.error("failed", e.getMessage(), null);
        }
    }

    private void send(TapPaymentResult r, Purchase p) {
        String c = code(r).toUpperCase();
        String state;
        if (ok(r) && p != null && p.getPurchaseState() == pendingState()) state = "pending";
        else if (ok(r) && p != null) state = "purchased";
        else if (owned(r)) state = "owned";
        else if (c.contains("CANCEL")) state = "cancelled";
        else state = "failed";
        if ("owned".equals(state) && p == null && buying != null) {
            Map<String, Object> msg = new HashMap<>();
            msg.put("state", state);
            msg.put("productId", buying);
            buying = null;
            main.post(() -> channel.invokeMethod("purchase", msg));
            return;
        }
        buying = null;
        sendPurchase(state, p);
    }

    // Purchase.getPurchaseState() is an int; read the PENDING constant from the SDK if it has one
    // (Google Billing convention: 1 purchased, 2 pending).
    private static Integer pending;
    private static int pendingState() {
        if (pending != null) return pending;
        int v = 2;
        for (String cls : new String[]{"com.taptap.payment.iap.api.bean.Purchase$PurchaseState", "com.taptap.payment.iap.api.bean.PurchaseState", "com.taptap.payment.iap.api.Purchase$PurchaseState"}) {
            try { v = Class.forName(cls).getField("PENDING").getInt(null); break; } catch (Throwable ignored) { }
        }
        pending = v;
        return v;
    }

    private void sendPurchase(String state, Purchase p) {
        Map<String, Object> msg = new HashMap<>();
        msg.put("state", state);
        if (p != null) { msg.put("productId", p.getProductId()); msg.put("orderId", p.getOrderId()); msg.put("purchaseToken", p.getPurchaseToken()); }
        main.post(() -> channel.invokeMethod("purchase", msg));
    }

    // The localized price text, whatever this SDK version names it.
    private static String priceOf(ProductDetails p) {
        Object offer;
        try { offer = p.getOneTimePurchaseOfferDetails(); } catch (Throwable e) { return ""; }
        if (offer == null) return "";
        // 4.10.1 names it getFormatterPrice (javap, CI 2026-12-04); the others are guesses for later versions.
        for (String name : new String[]{"getFormatterPrice", "getFormattedPrice", "getPriceText", "getDisplayPrice"}) {
            try {
                Method m = offer.getClass().getMethod(name);
                Object v = m.invoke(offer);
                if (v != null && !v.toString().isEmpty()) return v.toString();
            } catch (Throwable ignored) { }
        }
        return "";
    }
}
