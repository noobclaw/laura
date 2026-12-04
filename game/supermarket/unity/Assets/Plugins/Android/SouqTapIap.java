// TapTap international (taptap.io) Android build only: CiBuild.Android() keeps this file only when it builds the
// taptap.io APK (scripting define SOUQ_TAPIO); the iOS build ignores Plugins/Android.
// TapTap Payments 4.10.1 (TapTapRegion.GLOBAL). Results go back to C# with UnitySendMessage("SouqTapio", "OnTap", json):
//   {"ev":"products","items":[{"id","price"}]}   {"ev":"purchase","state":"purchased|pending|cancelled|owned|failed","id","order","token"}
//   {"ev":"finished","order","ok"}   {"ev":"unfinished","n"}
package com.noobclaw.souq.tapio;

import android.app.Activity;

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
import com.unity3d.player.UnityPlayer;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class SouqTapIap {
    private static TapTapIAP iap;
    private static final Map<String, ProductDetails> details = new HashMap<>();
    private static String buying;

    private static void send(JSONObject o) {
        try { UnityPlayer.UnitySendMessage("SouqTapio", "OnTap", o.toString()); } catch (Throwable ignored) { }
    }

    private static String code(TapPaymentResult r) { return r == null ? "" : String.valueOf(r.getResponseCode()); }
    private static boolean ok(TapPaymentResult r) { return "OK".equals(code(r)); }
    private static boolean owned(TapPaymentResult r) { return code(r).toUpperCase().contains("ALREADY_OWNED"); }

    public static boolean init(String clientId, String clientToken) {
        try {
            if (iap != null) return true;
            if (clientId == null || clientId.isEmpty() || clientToken == null || clientToken.isEmpty()) return false;
            Activity a = UnityPlayer.currentActivity;
            TapTapSdk.init(a, new TapTapSdkOptions(clientId, clientToken, TapTapRegion.GLOBAL));
            iap = TapTapIAP.newBuilder().build();
            return true;
        } catch (Throwable e) { return false; }
    }

    public static void products(String idsCsv) {
        if (iap == null) return;
        List<QueryProductDetailsParams.Product> list = new ArrayList<>();
        for (String id : idsCsv.split(",")) if (!id.isEmpty())
            list.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(ITapIAP.ProductType.INAPP).build());
        iap.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(list).build(), (r, products, unavailable) -> {
            try {
                JSONArray items = new JSONArray();
                if (products != null) for (ProductDetails p : products) {
                    details.put(p.getProductId(), p);
                    String price = "";
                    try { if (p.getOneTimePurchaseOfferDetails() != null) price = p.getOneTimePurchaseOfferDetails().getFormatterPrice(); } catch (Throwable ignored) { }
                    items.put(new JSONObject().put("id", p.getProductId()).put("price", price == null ? "" : price));
                }
                send(new JSONObject().put("ev", "products").put("items", items));
            } catch (Throwable ignored) { }
        });
    }

    /** "started", "owned" (non-consumable already bought by this account) or an error code. */
    public static String buy(String id) {
        try {
            if (iap == null) return "unavailable";
            ProductDetails p = details.get(id);
            if (p == null) return "unknownProduct";
            BillingFlowParams params = BillingFlowParams.newBuilder()
                    .setProductDetailsParams(BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(p).build()).build();
            buying = id;
            TapPaymentResult r = iap.launchBillingFlow(UnityPlayer.currentActivity, params, (res, purchase) -> onPurchase(res, purchase));
            if (ok(r)) return "started";
            buying = null;
            return owned(r) ? "owned" : (code(r).isEmpty() ? "failed" : code(r));
        } catch (Throwable e) { buying = null; return "failed"; }
    }

    private static void onPurchase(TapPaymentResult r, Purchase p) {
        String state;
        if (ok(r) && p != null && p.getPurchaseState() == 2 /* Purchase.PurchaseState.PENDING */) state = "pending";
        else if (ok(r) && p != null) state = "purchased";
        else if (owned(r)) state = "owned";
        else if (code(r).toUpperCase().contains("CANCEL")) state = "cancelled";
        else state = "failed";
        sendPurchase(state, p, p == null ? buying : p.getProductId());
        buying = null;
    }

    private static void sendPurchase(String state, Purchase p, String id) {
        try {
            JSONObject o = new JSONObject().put("ev", "purchase").put("state", state).put("id", id == null ? "" : id);
            if (p != null) o.put("order", p.getOrderId()).put("token", p.getPurchaseToken());
            send(o);
        } catch (Throwable ignored) { }
    }

    public static void finish(String orderId, String token) {
        if (iap == null) return;
        FinishPurchaseParams params = FinishPurchaseParams.newBuilder().setId(orderId).setPurchaseToken(token).build();
        iap.finishPurchaseAsync(params, (r, purchase) -> {
            try { send(new JSONObject().put("ev", "finished").put("order", orderId).put("ok", ok(r))); } catch (Throwable ignored) { }
        });
    }

    /** Paid orders that were never finished (TapTap refunds them after 3 days): each comes back as a "purchased" event. */
    public static void unfinished() {
        if (iap == null) return;
        iap.queryUnfinishedPurchaseAsync((r, purchases) -> {
            int n = 0;
            if (purchases != null) for (Purchase p : purchases) { sendPurchase("purchased", p, p.getProductId()); n++; }
            try { send(new JSONObject().put("ev", "unfinished").put("n", n)); } catch (Throwable ignored) { }
        });
    }
}
