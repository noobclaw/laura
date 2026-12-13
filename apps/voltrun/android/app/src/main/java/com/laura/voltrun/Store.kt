package com.laura.voltrun

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.util.AtomicFile
import android.widget.Toast
import androidx.compose.runtime.*
import com.android.billingclient.api.*
import com.android.billingclient.api.BillingClient.BillingResponseCode.*
import java.io.File
import java.util.Locale

const val sku = "com.laura.voltrun.pro_unlock"
val languages = listOf("en","zh-Hans","zh-Hant","es","de","fr","ja","ko","pt-BR","it")
val languageNames = listOf("English","简体中文","繁體中文","Español","Deutsch","Français","日本語","한국어","Português (Brasil)","Italiano")
private fun initialLanguage(): String {
    val l = Locale.getDefault()
    return when(l.language) {
        "zh" -> if(l.script=="Hant" || l.country in setOf("TW","HK","MO")) languages[2] else languages[1]
        "pt" -> "pt-BR"
        else -> languages.firstOrNull { it==l.language } ?: "en"
    }
}
class Store(val host: Activity) : PurchasesUpdatedListener {
    private val prefs = host.getSharedPreferences("voltrun",Context.MODE_PRIVATE)
    var lang by mutableStateOf(prefs.getString("lang",null) ?: initialLanguage())
    var pro by mutableStateOf(prefs.getBoolean("pro",false))
        private set
    var product by mutableStateOf<ProductDetails?>(null)
    var busy by mutableStateOf(false)
    private val contexts = mutableMapOf<String,Context>()
    fun t(key: String): String {
        val id = words[key] ?: return key
        val ctx = contexts.getOrPut(lang) {
            val tag = when(lang) { "zh-Hans" -> "zh-CN"; "zh-Hant" -> "zh-TW"; else -> lang }
            host.createConfigurationContext(Configuration(host.resources.configuration).apply { setLocale(Locale.forLanguageTag(tag)) })
        }
        return ctx.getString(id)
    }
    fun notifyUser(key: String) = Toast.makeText(host,t(key),Toast.LENGTH_LONG).show()
    fun settings(language: String = lang) {
        lang=language
        prefs.edit().putString("lang",lang).apply()
    }
    fun openLink(url: String) {
        runCatching { host.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(url))) }.onFailure { notifyUser("fileerror") }
    }
    fun privacy() = openLink("https://256btc.com/privacy/voltrun/?lang=$lang")

    var run by mutableStateOf(Run())
    var tab by mutableIntStateOf(0)
    private val file = AtomicFile(File(host.noBackupFilesDir,"jobs.json"))
    private var damaged = false
    var rows by mutableStateOf(try {
        if(file.baseFile.exists() || File(file.baseFile.path+".bak").exists()) {
            val items = org.json.JSONArray(String(file.readFully(),Charsets.UTF_8))
            List(items.length()) { i ->
                val j = items.getJSONObject(i)
                SheetRecord(j.getString("name"),Run.read(j.getJSONObject("run")))
            }
        } else emptyList()
    } catch (_: Exception) {
        damaged=true
        notifyUser("fileerror")
        emptyList<SheetRecord>()
    })
        private set

    fun write(next: List<SheetRecord>): Boolean {
        if (damaged) { notifyUser("fileerror"); return false }
        return try {
            val array = org.json.JSONArray()
            next.forEach { array.put(org.json.JSONObject().put("name",it.name).put("run",it.run.json())) }
            val data = array.toString().toByteArray()
            val out=file.startWrite()
            try { out.write(data); file.finishWrite(out) } catch (e:Exception) { file.failWrite(out); throw e }
            rows=next
            true
        } catch (_:Exception) { notifyUser("fileerror"); false }
    }
    private val client=BillingClient.newBuilder(host).setListener(this)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .enableAutoServiceReconnection().build()
    private var connecting=false
    fun connect(restore: Boolean=false) {
        if(client.isReady) { query(restore); return }
        if(connecting) { if(restore) notifyUser("pending"); return }
        connecting=true
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                connecting=false
                if(result.responseCode==OK) query(restore) else if(restore) notifyUser("storeerror")
            }
            override fun onBillingServiceDisconnected() { connecting=false }
        })
    }
    private fun query(restore: Boolean) {
        val type=BillingClient.ProductType.INAPP
        val item=QueryProductDetailsParams.Product.newBuilder().setProductId(sku).setProductType(type).build()
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(listOf(item)).build()) { result,data ->
            if(result.responseCode==OK) product=data.productDetailsList.firstOrNull { it.productId==sku }
        }
        client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(type).build()) { result,items ->
            if(result.responseCode==OK) process(items,restore,true) else if(restore) notifyUser("storeerror")
        }
    }
    private fun process(items: List<Purchase>,feedback: Boolean,full: Boolean) {
        val matching=items.filter { sku in it.products && it.packageName==host.packageName }
        val owned=matching.firstOrNull { it.purchaseState==Purchase.PurchaseState.PURCHASED }
        if(owned==null && matching.any { it.purchaseState==Purchase.PurchaseState.PENDING }) {
            if(feedback) notifyUser("pending")
            return
        }
        if(owned!=null || full) {
            pro=owned!=null
            prefs.edit().putBoolean("pro",pro).apply()
            if(feedback) notifyUser(if(pro) "forever" else "notfound")
        }
        if(owned!=null && !owned.isAcknowledged) {
            client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(owned.purchaseToken).build()) {
                if(it.responseCode!=OK) notifyUser("storeerror")
            }
        }
    }
    override fun onPurchasesUpdated(result: BillingResult, purchases: MutableList<Purchase>?) {
        busy=false
        when(result.responseCode) {
            OK -> process(purchases.orEmpty(),true,false)
            ITEM_ALREADY_OWNED -> connect(true)
            USER_CANCELED -> Unit
            else -> notifyUser("storeerror")
        }
    }
    fun buy() {
        if(busy || pro) return
        val details=product
        if(details==null || !client.isReady) { connect(); notifyUser("storeerror"); return }
        val params=BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(details).build()
        busy=true
        val result=client.launchBillingFlow(host,BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(params)).build())
        if(result.responseCode!=OK) {
            busy=false
            if(result.responseCode==ITEM_ALREADY_OWNED) connect(true) else notifyUser("storeerror")
        }
    }
    fun close() = client.endConnection()
}

data class SheetRecord(val name:String, val run:Run)
