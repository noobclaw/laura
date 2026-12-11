package com.laura.lathewise

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.*
import com.google.android.play.core.review.ReviewManagerFactory

@Composable fun Paywall(repo: ProBillingRepository,demo: String?,back: ()->Unit,privacy: ()->Unit) {
    val t=LocalWords.current
    val ctx=LocalContext.current
    val price by repo.formattedPrice.collectAsState()
    val buying by repo.isPurchasing.collectAsState()
    val retrying by repo.isRetrying.collectAsState()
    val restoring by repo.isRestoring.collectAsState()
    val pro by repo.isPro.collectAsState()
    val pending by repo.hasPendingPurchase.collectAsState()
    Column(Modifier.fillMaxSize()) {
        Bar("Pro edition",back)
        LazyColumn(Modifier.weight(1f),contentPadding=PaddingValues(horizontal=16.dp,vertical=5.dp)) {
            item {
                Surface(shape=RoundedCornerShape(14.dp),color=Color(0xff113832),contentColor=Chalk) {
                    Row(Modifier.fillMaxWidth().heightIn(min=174.dp).padding(16.dp),verticalAlignment=Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text("LATHEWISE   /   PRO",fontFamily=Mono,fontSize=12.sp,color=Color(0xffa2d9c8),fontWeight=FontWeight.Bold)
                            Spacer(Modifier.height(17.dp))
                            Text(t("Lathewise Pro"),fontSize=33.sp,lineHeight=38.sp,fontWeight=FontWeight.Bold)
                            Spacer(Modifier.height(8.dp))
                            Text(t("Single purchase · No subscription"),fontSize=17.sp,fontWeight=FontWeight.Bold)
                            Spacer(Modifier.height(7.dp));Text(t("Offline calculation and programming"),fontSize=13.sp,color=Color(0xffbce0d3))
                        }
                        InsertDrawing()
                    }
                }
                Spacer(Modifier.height(18.dp))
                Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                    Text(t("Purchase price"),fontWeight=FontWeight.Bold,fontSize=17.sp);Spacer(Modifier.weight(1f))
                    Text("▷ Google Play",fontFamily=Mono,fontSize=12.sp,color=cs.onSurfaceVariant)
                }
                val display=demo ?: price
                if(display==null) Text(t("Google Play unavailable"),Modifier.padding(vertical=12.dp),fontSize=23.sp,fontWeight=FontWeight.Bold)
                else Price(display)
                Text(t("Local Google Play pricing applies"),fontSize=13.sp,color=cs.onSurfaceVariant)
                Spacer(Modifier.height(12.dp));HorizontalDivider();Spacer(Modifier.height(12.dp));Heading("Pro benefits")
            }
            item {
                val benefits=listOf("Profiles of any length" to "Flexible lines, chamfers and arcs",
                    "Nose radius compensation for the whole profile" to "Offset every tangent point",
                    "Generate ready-to-run programs" to "G71 / G70 / G92 / G75 programs",
                    "Thread passes and limits" to "6g external, 6H internal and pass depths")
                benefits.forEachIndexed { i,(k,sub) ->
                    Row(Modifier.fillMaxWidth().heightIn(min=57.dp).padding(vertical=5.dp),verticalAlignment=Alignment.CenterVertically) {
                        Box(Modifier.size(37.dp).background(cs.primary.copy(alpha=0.09f),Shape),contentAlignment=Alignment.Center) { Glyph(listOf(0,0,4,1)[i],cs.primary) }
                        Column(Modifier.weight(1f).padding(horizontal=12.dp)) {
                            Text(t(k),fontSize=17.sp,fontWeight=FontWeight.Bold);Text(t(sub),fontSize=12.sp,color=cs.onSurfaceVariant)
                        }
                        Text("✓",color=cs.primary)
                    }
                    HorizontalDivider(color=cs.outlineVariant)
                }
            }
        }
        Column(Modifier.fillMaxWidth().background(cs.surfaceVariant.copy(alpha=0.55f)).padding(horizontal=16.dp,vertical=8.dp),horizontalAlignment=Alignment.CenterHorizontally) {
            val busy=buying || retrying
            Primary(t(when { pro -> "Lathewise Pro is unlocked";busy -> "Connecting to Google Play";pending -> "Waiting for payment confirmation…"
                price==null && demo==null -> "Retry";else -> "Unlock Pro" }),
                { if(demo==null) { if(price==null) repo.retryPrice() else repo.buy() } },!pro && !pending && !busy && !restoring,busy,arrow=!pro && !pending)
            TextButton({repo.restore()},enabled=!buying && !restoring) {
                if(restoring) CircularProgressIndicator(Modifier.size(18.dp),strokeWidth=2.dp) else Text("↶   "+t("Restore Purchases"),fontWeight=FontWeight.Bold)
            }
            Row(verticalAlignment=Alignment.CenterVertically) {
                TextButton(privacy) { Text(t("Privacy policy"),fontSize=12.sp) };Text("·")
                TextButton({ctx.web("https://play.google.com/about/play-terms/")}) {Text(t("Google Play terms"),fontSize=12.sp)}
            }
        }
    }
}
@Composable private fun Price(value: String) {
    val measure=rememberTextMeasurer()
    val density=LocalDensity.current
    BoxWithConstraints(Modifier.fillMaxWidth().padding(vertical=5.dp)) {
        val width=with(density) { maxWidth.coerceAtMost(374.dp).toPx() }
        val style=TextStyle(fontSize=49.sp,fontWeight=FontWeight.Bold,fontFamily=Mono)
        val measured=measure.measure(value,style,softWrap=false).size.width.coerceAtLeast(1)
        Text(value,style=style.copy(fontSize=(49*(width/measured).coerceAtMost(1f)).coerceAtLeast(12f).sp),softWrap=true)
    }
}
@Composable fun Settings(activity: ComponentActivity,pro: Boolean,back: ()->Unit,pay: ()->Unit,privacy: ()->Unit) {
    val shop=LocalShop.current;val t=LocalWords.current
    Column(Modifier.fillMaxSize()) {
        Bar("Settings",back)
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement=Arrangement.spacedBy(8.dp)) {
            Pick("Language",languages.values.toList(),languages[shop["language","zh"]] ?: "简体中文") { name -> shop.set("language",languages.entries.first { it.value==name }.key) }
            OutlinedButton(privacy,Modifier.fillMaxWidth()) {Text(t("Privacy policy"))}
            Primary(t(if(pro) "Lathewise Pro is unlocked" else "Lathewise Pro"),pay)
            Pick("Control",dialects,shop["dialect",dialects.first()]) {shop.set("dialect",it)}
            Pick("Decimal places",listOf("2","3","4"),shop["places","3"]) {shop.set("places",it)}
            NumericEdit("Default nose R",shop["nose","0.8"].toDouble()) { if(it>=0) shop.set("nose",it.toString()) }
            Pick("Tip numbers",(0..9).map(Int::toString),shop["tip",if(shop.profile.bore) "2" else "3"]) {shop.set("tip",it)}
            OutlinedButton({
                val manager=ReviewManagerFactory.create(activity)
                manager.requestReviewFlow().addOnCompleteListener { task ->
                    if(task.isSuccessful) manager.launchReviewFlow(activity,task.result)
                    else Toast.makeText(activity,t("Google Play unavailable"),Toast.LENGTH_SHORT).show()
                }
            },Modifier.fillMaxWidth()) {Text(t("Rate Lathewise"))}
            Heading("About the data");Text(t("Dry-run before cutting. Verify tooling and coordinates."))
            Text("Lathewise   /   1.0",fontFamily=Mono)
        }
    }
}
private const val privacyUrl="https://256btc.com/privacy/lathewise/"
@Composable fun Privacy(back: ()->Unit) {
    val ctx=LocalContext.current;val t=LocalWords.current
    Column { Bar("Privacy policy",back)
        Column(Modifier.padding(16.dp),verticalArrangement=Arrangement.spacedBy(14.dp)) {
            Heading("Lathewise");Text(t("Lathewise collects no data and works fully offline."));Text(t("Privacy detail"))
            OutlinedButton({ctx.web(privacyUrl)}) {Text(privacyUrl)}
        }
    }
}

@Composable fun CodePanel(code: String) {
    val t=LocalWords.current;val ctx=LocalContext.current
    Surface(color=Graphite,contentColor=Chalk,shape=Shape) {
        Text(code,Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(14.dp),fontFamily=Mono,fontSize=13.sp)
    }
    Row {
        TextButton({
            (ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(ClipData.newPlainText("Lathewise",code))
            Toast.makeText(ctx,t("Copied"),Toast.LENGTH_SHORT).show()
        }) {Text(t("Copy"))}
        TextButton({ ctx.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT,code),t("Share"))) }) {Text(t("Share"))}
    }
}
@Composable fun ProgramPage(back: ()->Unit) {
    val shop=LocalShop.current;val t=LocalWords.current
    val p=shop.profile
    val drawing=remember(p) { runCatching { solve(p) }.getOrNull() }
    if(drawing.isNullOrEmpty()) {
        Column { Bar("Program",back);Text(t("Check the values.")) }
        return
    }
    val defaultStock=remember(drawing) { drawing.flatMap { it.samples() }.let { pts -> if(p.bore) (pts.minOf { it.x }-4).coerceAtLeast(1.0) else pts.maxOf { it.x }+4 } }
    val stockKey=if(p.bore) "cut.bore" else "cut.stock"
    val stock=shop[stockKey,defaultStock.toString()]
    val depth=shop["cut.depth","1.5"]
    val dialect=shop["dialect",dialects.first()]
    val radius=if(shop["comp","true"].toBoolean()) shop["nose","0.8"].toDouble() else 0.0
    val cycle=shop["cycle","Auto"]
    val controlComp=shop["controlComp","false"].toBoolean()
    val tip=shop["tip",if(p.bore) "2" else "3"].toInt()
    val output=remember(p,radius,stock,dialect,depth,cycle,controlComp,tip) {
        runCatching { turningProgram(p,radius,tip,dialect,stock.toDouble(),depth.toDouble(),cycle,controlComp) }.getOrNull()
    }
    Column {
        Bar("Program",back)
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement=Arrangement.spacedBy(8.dp)) {
            Pick("Control",dialects,dialect) {shop.set("dialect",it)}
            Pick("Program",listOf("Auto","G71","G72","G73"),cycle) {shop.set("cycle",it)}
            Pick("Nose radius compensation",listOf("Tip coordinates","G41 / G42"),if(controlComp) "G41 / G42" else "Tip coordinates") {
                shop.set("controlComp",(it=="G41 / G42").toString())
            }
            if(controlComp) Text(t("Enter the nose radius and tip number in the tool offset page."))
            else Pick("Tip numbers",(0..9).map(Int::toString),tip.toString()) {shop.set("tip",it)}
            Field(if(p.bore) "Hole Ø" else "Stock Ø",stock) {shop.set(stockKey,it)}
            Field("Depth/pass",depth) {shop.set("cut.depth",it)}
            if(output!=null) {
                Plot(output.path,emptyList(),emptyList(),p.bore,Modifier.fillMaxWidth().height(175.dp).background(Graphite),output.rough)
                if(output.nonMonotonic && cycle in listOf("G71","G72")) Text(t("G71 type I needs a contour that only grows (OD) or only shrinks (ID). Use G73 for this shape."))
                Text(t("Dry-run before cutting. Verify tooling and coordinates."));CodePanel(output.code)
            } else Text(t("Check the values."),color=cs.error)
        }
    }
}
