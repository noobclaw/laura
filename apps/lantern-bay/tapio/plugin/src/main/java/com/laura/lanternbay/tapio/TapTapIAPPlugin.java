// taptap.io Android build only. A Godot 4 Android plugin (v2) that speaks the same request()/response contract as
// the iOS StoreKit plugin (hrk4649 IOSInAppPurchase), so code/commerce_gateway.gd handles both stores alike.
//
// GDScript -> plugin: request(name, data)
//   init {clientId, clientToken}           TapTapSdk.init(GLOBAL) + TapTapIAP; answers "init" {result}
//   products {productIDs}                  answers "products" {result, products:[{id, displayPrice}]}
//   purchase {productID}                   answers "purchase" {result: success|pending|userCancelled|error, productID,
//                                          transactionID (TapTap order id), purchaseToken}
//   finish {transactionID, purchaseToken}  finishPurchaseAsync after the game has saved the reward; answers "finish"
//   proceedUnfinishedTransactions          re-sends every unfinished purchase as "purchase" success (TapTap refunds
//                                          orders not finished within 3 days); also runs on every resume
//   purchasedProducts / appStoreSync       answers "purchasedProducts" {productIDs: []} (all tips are consumable)
//   startUpdateTask                        no-op (TapTap reports through the purchase callback)
package com.laura.lanternbay.tapio;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;

import androidx.annotation.NonNull;
import androidx.collection.ArraySet;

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

import org.godotengine.godot.Dictionary;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

public class TapTapIAPPlugin extends GodotPlugin {
    private final Handler main = new Handler(Looper.getMainLooper());
    private TapTapIAP iap;
    private final Map<String, ProductDetails> details = new HashMap<>();

    public TapTapIAPPlugin(Godot godot) { super(godot); }

    @NonNull @Override public String getPluginName() { return "TapTapIAP"; }

    @NonNull @Override public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new ArraySet<>();
        s.add(new SignalInfo("response", String.class, Dictionary.class));
        return s;
    }

    private static String code(TapPaymentResult r) { return r == null ? "" : String.valueOf(r.getResponseCode()); }
    private static boolean ok(TapPaymentResult r) { return "OK".equals(code(r)); }

    private void answer(String name, Dictionary data) { main.post(() -> emitSignal("response", name, data)); }

    private static String str(Dictionary d, String key) { Object v = d == null ? null : d.get(key); return v == null ? "" : v.toString(); }

    @UsedByGodot
    public void request(String name, Dictionary data) {
        Activity activity = getActivity();
        if (activity == null) return;
        activity.runOnUiThread(() -> {
            try { handle(activity, name, data); }
            catch (Throwable e) {
                Dictionary d = new Dictionary(); d.put("result", "error"); d.put("error", String.valueOf(e.getMessage())); answer(name, d);
            }
        });
    }

    private void handle(Activity activity, String name, Dictionary data) {
        switch (name) {
            case "init": {
                Dictionary d = new Dictionary();
                if (iap == null) {
                    String id = str(data, "clientId"), token = str(data, "clientToken");
                    if (id.isEmpty() || token.isEmpty()) { d.put("result", "error"); d.put("error", "no_client"); answer(name, d); return; }
                    TapTapSdk.init(activity, new TapTapSdkOptions(id, token, TapTapRegion.GLOBAL));
                    iap = TapTapIAP.newBuilder().build();
                }
                d.put("result", "success");
                answer(name, d);
                return;
            }
            case "products": {
                List<QueryProductDetailsParams.Product> list = new ArrayList<>();
                Object ids = data == null ? null : data.get("productIDs");
                if (ids instanceof Object[]) for (Object id : (Object[]) ids)
                    list.add(QueryProductDetailsParams.Product.newBuilder().setProductId(String.valueOf(id)).setProductType(ITapIAP.ProductType.INAPP).build());
                if (iap == null || list.isEmpty()) { Dictionary d = new Dictionary(); d.put("result", "error"); d.put("error", iap == null ? "not_initialized" : "no_products"); answer(name, d); return; }
                iap.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(list).build(), (r, products, unavailable) -> {
                    Dictionary d = new Dictionary();
                    List<Dictionary> out = new ArrayList<>();
                    if (products != null) for (ProductDetails p : products) {
                        details.put(p.getProductId(), p);
                        Dictionary item = new Dictionary();
                        item.put("id", p.getProductId());
                        item.put("displayPrice", priceOf(p));
                        out.add(item);
                    }
                    d.put("result", ok(r) || !out.isEmpty() ? "success" : "error");
                    if (!ok(r)) d.put("error", code(r));
                    d.put("products", out.toArray());
                    answer(name, d);
                });
                return;
            }
            case "purchase": {
                String id = str(data, "productID");
                ProductDetails p = details.get(id);
                if (iap == null || p == null) { Dictionary d = new Dictionary(); d.put("result", "error"); d.put("productID", id); d.put("error", iap == null ? "not_initialized" : "unknown_product"); answer(name, d); return; }
                BillingFlowParams params = BillingFlowParams.newBuilder()
                        .setProductDetailsParams(BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(p).build())
                        .build();
                TapPaymentResult started = iap.launchBillingFlow(activity, params, (r, purchase) -> sendPurchase(r, purchase, id));
                if (!ok(started)) sendPurchase(started, null, id);
                return;
            }
            case "finish": {
                if (iap == null) return;
                FinishPurchaseParams params = FinishPurchaseParams.newBuilder()
                        .setId(str(data, "transactionID"))
                        .setPurchaseToken(str(data, "purchaseToken"))
                        .build();
                iap.finishPurchaseAsync(params, (r, purchase) -> {
                    Dictionary d = new Dictionary(); d.put("result", ok(r) ? "success" : "error"); d.put("transactionID", str(data, "transactionID")); answer("finish", d);
                });
                return;
            }
            case "proceedUnfinishedTransactions":
                unfinished();
                return;
            case "purchasedProducts":
            case "appStoreSync": {
                unfinished();
                if ("purchasedProducts".equals(name)) { Dictionary d = new Dictionary(); d.put("result", "success"); d.put("productIDs", new Object[0]); answer(name, d); }
                return;
            }
            default:
                // startUpdateTask and anything else the iOS plugin knows: nothing to do here.
        }
    }

    private void unfinished() {
        if (iap == null) return;
        iap.queryUnfinishedPurchaseAsync((r, purchases) -> {
            if (purchases != null) for (Purchase p : purchases) sendPurchase(null, p, p.getProductId());
        });
    }

    // r == null: an unfinished purchase found by the query, already paid.
    private void sendPurchase(TapPaymentResult r, Purchase p, String productId) {
        Dictionary d = new Dictionary();
        String c = code(r).toUpperCase();
        String result;
        if ((r == null || ok(r)) && p != null && p.getPurchaseState() == pendingState()) result = "pending";
        else if ((r == null || ok(r)) && p != null) result = "success";
        else if (c.contains("CANCEL")) result = "userCancelled";
        else { result = "error"; d.put("error", c.isEmpty() ? "failed" : c); }
        d.put("result", result);
        d.put("productID", p != null ? p.getProductId() : productId);
        if (p != null) { d.put("transactionID", p.getOrderId()); d.put("purchaseToken", p.getPurchaseToken()); d.put("productType", "consumable"); }
        answer("purchase", d);
    }

    @Override public void onMainResume() { unfinished(); }

    // Purchase.getPurchaseState() is an int (Google Billing convention: 1 purchased, 2 pending).
    private static Integer pending;
    private static int pendingState() {
        if (pending != null) return pending;
        int v = 2;
        for (String cls : new String[]{"com.taptap.payment.iap.api.bean.Purchase$PurchaseState", "com.taptap.payment.iap.api.bean.PurchaseState"}) {
            try { v = Class.forName(cls).getField("PENDING").getInt(null); break; } catch (Throwable ignored) { }
        }
        pending = v;
        return v;
    }

    // 4.10.1 names the localized price getFormatterPrice (javap, 2026-12-04).
    private static String priceOf(ProductDetails p) {
        Object offer;
        try { offer = p.getOneTimePurchaseOfferDetails(); } catch (Throwable e) { return ""; }
        if (offer == null) return "";
        for (String n : new String[]{"getFormatterPrice", "getFormattedPrice"}) {
            try { Method m = offer.getClass().getMethod(n); Object v = m.invoke(offer); if (v != null && !v.toString().isEmpty()) return v.toString(); } catch (Throwable ignored) { }
        }
        return "";
    }
}
