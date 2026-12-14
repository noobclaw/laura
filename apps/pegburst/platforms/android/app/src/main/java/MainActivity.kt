package com.laura.pegburst

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.util.Base64
import android.view.HapticFeedbackConstants
import android.webkit.*
import androidx.core.content.FileProvider
import androidx.webkit.WebViewAssetLoader
import org.json.JSONObject
import java.io.File

class MainActivity : Activity() {
    private lateinit var web: WebView
    private lateinit var store: Store
    private var ready = false
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        web = WebView(this)
        setContentView(web)
        web.setOnApplyWindowInsetsListener { v,i ->
            v.setPadding(i.systemWindowInsetLeft,i.systemWindowInsetTop,i.systemWindowInsetRight,i.systemWindowInsetBottom)
            i
        }
        val assets = WebViewAssetLoader.Builder()
            .addPathHandler("/assets/",WebViewAssetLoader.AssetsPathHandler(this)).build()
        web.settings.apply {
            javaScriptEnabled=true
            domStorageEnabled=true
            allowFileAccess=false
            allowContentAccess=false
        }
        web.webViewClient=object:WebViewClient(){
            override fun shouldInterceptRequest(view:WebView,r:WebResourceRequest) =
                assets.shouldInterceptRequest(r.url) ?: WebResourceResponse("text/plain","UTF-8",null)
            override fun shouldOverrideUrlLoading(view:WebView,r:WebResourceRequest)=true
        }
        store=Store(this)
        web.addJavascriptInterface(this,"Arcade")
        web.loadUrl("https://appassets.androidplatform.net/assets/index.html")
    }

    @JavascriptInterface fun postMessage(json:String){
        val m=runCatching { JSONObject(json) }.getOrNull() ?: return
        runOnUiThread {
            when(m.optString("action")){
                "products" -> {
                    ready=true
                    val ids=m.getJSONArray("products")
                    store.catalog((0 until ids.length()).map{ids.getString(it)})
                }
                "buy" -> store.buy(m.optString("product"))
                "finish" -> store.finish(m.optString("token"))
                "restore" -> store.recover()
                "review" -> store.review()
                "haptic" -> web.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                "external" -> {
                    val uri=Uri.parse(m.optString("url"))
                    if(uri.scheme in listOf("https","mailto"))runCatching{
                        startActivity(Intent(Intent.ACTION_VIEW,uri))
                    }.onFailure{failure()}
                }
                "share" -> runCatching{
                    val folder=File(cacheDir,"cards").apply{mkdirs()}
                    val file=File(folder,"PegBurst.png")
                    file.writeBytes(Base64.decode(m.getString("png").substringAfter(","),Base64.DEFAULT))
                    val uri=FileProvider.getUriForFile(this,"$packageName.cards",file)
                    val intent=Intent(Intent.ACTION_SEND).apply{
                        type="image/png"
                        putExtra(Intent.EXTRA_STREAM,uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(intent,null))
                }.onFailure{failure()}
            }
        }
    }
    fun emit(m:JSONObject)=runOnUiThread{
        web.evaluateJavascript("window.arcadeEvent?.("+m.toString()+")",null)
    }
    fun prices(values:Map<String,String>)=emit(JSONObject().put("action","prices").put("prices",JSONObject(values)))
    fun grant(id:String,token:String)=emit(JSONObject().put("action","purchase").put("product",id).put("token",token))
    fun failure()=emit(JSONObject().put("action","error"))
    override fun onResume(){
        super.onResume()
        web.onResume()
        if(ready)store.recover()
    }
    override fun onPause(){web.onPause();super.onPause()}
    override fun onDestroy(){store.close();web.destroy();super.onDestroy()}
}
