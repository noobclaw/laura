package com.laura.meadowhex

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.view.HapticFeedbackConstants
import android.view.View
import android.webkit.*
import android.widget.FrameLayout
import android.widget.ProgressBar
import androidx.webkit.WebViewAssetLoader
import org.json.JSONObject

// Shared by the Play and TapTap variants. Ownership never depends on list order.
private const val productPrefix = "com.laura.meadowhex."
val entitlements = listOf("starter_pack","full_unlock","biome_sakura").map { productPrefix + it }
val consumables = listOf("hint_pack_s","wild_pack","hint_pack_m","hint_pack_l").map { productPrefix + it }
val products = entitlements + consumables

class MainActivity : Activity() {
    private lateinit var web: WebView
    private lateinit var store: BillingBridge
    private val origin = "https://appassets.androidplatform.net/assets/"
    private var ready = false
    private lateinit var spinner: ProgressBar
    private val retry = object : Runnable {
        override fun run() {
            if (!ready) {
                web.reload()
                web.postDelayed(this,25000)
            }
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val loader = WebViewAssetLoader.Builder()
            .addPathHandler("/assets/",WebViewAssetLoader.AssetsPathHandler(this)).build()
        web = WebView(this)
        web.setBackgroundColor(0xfff5e5c4.toInt())
        web.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = false
            mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
        }
        web.webViewClient = object : WebViewClient() {
            override fun shouldInterceptRequest(v:WebView,r:WebResourceRequest):WebResourceResponse =
                loader.shouldInterceptRequest(r.url) ?: WebResourceResponse("text/plain","UTF-8",403,"Blocked",emptyMap(),null)
            override fun shouldOverrideUrlLoading(v:WebView,r:WebResourceRequest) = r.url.toString()!=origin+"index.html"
            override fun onRenderProcessGone(v:WebView,detail:RenderProcessGoneDetail):Boolean {
                recreate()
                return true
            }
        }
        store = BillingBridge(this)
        web.addJavascriptInterface(object {
            @JavascriptInterface fun postMessage(raw:String) {
                val json=runCatching { JSONObject(raw) }.getOrNull() ?: return
                runOnUiThread {
                    if (web.url==origin+"index.html") handle(json.optString("type"),json.optString("data"))
                }
            }
        },"MeadowNative")
        spinner=ProgressBar(this)
        setContentView(FrameLayout(this).apply {
            addView(web,FrameLayout.LayoutParams(-1,-1))
            addView(spinner,FrameLayout.LayoutParams(-2,-2,17))
        })
        web.loadUrl(origin+"index.html")
        web.postDelayed(retry,25000)
    }

    private fun handle(type:String,data:String) {
        when(type) {
            "ready" -> {
                ready=true
                spinner.visibility=View.GONE
                web.removeCallbacks(retry)
                store.restore()
            }
            "open" -> {
                val uri=Uri.parse(data)
                if (uri.scheme in listOf("https","mailto")) runCatching {
                    startActivity(Intent(Intent.ACTION_VIEW,uri))
                }.onFailure { failure() }
            }
            "share" -> runCatching { ShareBridge.send(this,data) }.onFailure { failure() }
            "haptic" -> web.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
            "review" -> store.review()
            "products" -> store.fetch()
            "buy" -> if (data in products) store.buy(data)
            "restore" -> store.restore()
            "finish" -> store.finish(data)
        }
    }
    fun send(payload:JSONObject) = runOnUiThread {
        if (ready && !isDestroyed) web.evaluateJavascript("window.meadowReceive?.("+payload.toString()+")",null)
    }
    fun prices(items:Map<String,String>) = send(JSONObject().put("type","products").put("items",JSONObject(items)))
    fun failure() = send(JSONObject().put("type","error"))
    fun grant(sku:String,transaction:String) {
        if (sku in products && transaction.isNotBlank()) send(JSONObject().put("type","grant")
            .put("sku",sku).put("transaction",transaction))
    }
    override fun onResume() { super.onResume(); web.onResume(); if(ready)store.restore() }
    override fun onPause() { web.onPause(); super.onPause() }
    @Deprecated("Web navigation")
    override fun onBackPressed() { send(JSONObject().put("type","back")) }
    override fun onDestroy() {
        web.removeCallbacks(retry)
        store.close()
        web.destroy()
        super.onDestroy()
    }
}
