package com.laura.decktakeoff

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
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Locale

const val sku = "com.laura.decktakeoff.pro_unlock"
val languages = listOf("en","zh-Hans","zh-Hant","es","de","fr","ja","ko","pt","it")
val languageNames = listOf("English","简体中文","繁體中文","Español","Deutsch","Français","日本語","한국어","Português (Brasil)","Italiano")
private fun initialLanguage(): String {
    val l = Locale.getDefault()
    return when(l.language) {
        "zh" -> if(l.script=="Hant" || l.country in setOf("TW","HK","MO")) languages[2] else languages[1]
        "pt" -> "pt"
        else -> languages.firstOrNull { it==l.language } ?: "en"
    }
}
class Store(val host: Activity) : PurchasesUpdatedListener {
    private val prefs = host.getSharedPreferences("decktakeoff",Context.MODE_PRIVATE)
    var lang by mutableStateOf(prefs.getString("lang",null) ?: initialLanguage())
    var metric by mutableStateOf(prefs.getBoolean("metric",false))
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
    fun settings(language: String = lang, metricUnits: Boolean = metric) {
        lang=language
        metric=metricUnits
        prefs.edit().putString("lang",lang).putBoolean("metric",metric).apply()
    }
    fun openLink(url: String) {
        runCatching { host.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(url))) }.onFailure { notifyUser("fileerror") }
    }
    fun privacy() = openLink("https://256btc.com/privacy/decktakeoff/?lang=$lang")

    private val file = AtomicFile(File(host.noBackupFilesDir,"projects.json"))
    private var damaged = false
    var history by mutableStateOf(try {
        if(file.baseFile.exists() || File(file.baseFile.path+".bak").exists()) {
            val data=JSONArray(String(file.readFully(),Charsets.UTF_8))
            List(data.length()) { decodeRevision(data.getJSONObject(it)) }
        } else emptyList()
    } catch(_:Exception) {
        damaged=true
        notifyUser("fileerror")
        emptyList()
    })
        private set
    var current by mutableStateOf(history.firstOrNull())
    var draft by mutableStateOf(history.firstOrNull()?.deck ?: Deck(metric=metric))
    var page by mutableIntStateOf(0)
    var editing by mutableStateOf(false)
    var client by mutableStateOf(current?.name.orEmpty())
    // Preserve an unfinished estimate separately from the append-only quote archive.
    init {
        prefs.getString("workspace",null)?.let { stored ->
            runCatching {
                val obj=JSONObject(stored)
                val pending=decodeRevision(obj.getJSONObject("draft"))
                current=history.find { it.name==obj.optString("job") && it.number==obj.optInt("number") }
                draft=pending.deck
                client=obj.getString("client")
            }.onFailure { notifyUser("fileerror") }
        }
    }
    fun rememberWorkspace() {
        val obj=JSONObject().put("draft",encodeRevision(DeckRevision("draft",1,draft)))
            .put("job",current?.name).put("number",current?.number).put("client",client)
        prefs.edit().putString("workspace",obj.toString()).apply()
    }
    fun open(rev:DeckRevision) {
        draft=rev.deck
        current=rev
        client=rev.name
        editing=false
        page=0
    }
    fun save() {
        if(!pro) { page=3; return }
        if(damaged) { notifyUser("fileerror"); return }
        val name=client.trim()
        if(name.isEmpty()) { notifyUser("client"); return }
        val number=(history.firstOrNull { it.name==name }?.number ?: 0)+1
        val snap=DeckRevision(name,number,draft.copy(inputs=draft.inputs.toMap()))
        val next=listOf(snap)+history
        try {
            val bytes=JSONArray(next.map(::encodeRevision)).toString().toByteArray()
            val out=file.startWrite()
            try { out.write(bytes); file.finishWrite(out) }
            catch(e:Exception) { file.failWrite(out); throw e }
            history=next
            current=snap
            client=name
            editing=false
            rememberWorkspace()
        } catch(_:Exception) { notifyUser("fileerror") }
    }
    private val billing=BillingClient.newBuilder(host).setListener(this)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .build()
    private var connecting=false
    fun connect(restore: Boolean=false) {
        if(billing.isReady) { query(restore); return }
        if(connecting) { if(restore) notifyUser("pending"); return }
        connecting=true
        billing.startConnection(object : BillingClientStateListener {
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
        billing.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(listOf(item)).build()) { result,data ->
            if(result.responseCode==OK) product=data.firstOrNull { it.productId==sku }
        }
        billing.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(type).build()) { result,items ->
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
            billing.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(owned.purchaseToken).build()) {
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
        if(details==null || !billing.isReady) { connect(); notifyUser("storeerror"); return }
        val builder=BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(details)
        val params=builder.build()
        busy=true
        val result=billing.launchBillingFlow(host,BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(params)).build())
        if(result.responseCode!=OK) {
            busy=false
            if(result.responseCode==ITEM_ALREADY_OWNED) connect(true) else notifyUser("storeerror")
        }
    }
    fun close() = billing.endConnection()
}


