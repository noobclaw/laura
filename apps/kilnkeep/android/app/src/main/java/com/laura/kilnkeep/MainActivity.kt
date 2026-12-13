package com.laura.kilnkeep

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.*
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.*
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.util.Locale

class MainActivity : ComponentActivity() {
    private lateinit var store: Store
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        store = Store(this)
        setContent {
            MaterialTheme(colorScheme=lightColorScheme(primary=Clay,background=Paper,surface=Milk,onSurface=Ink)) {
                CompositionLocalProvider(LocalTextStyle provides type(15), LocalContentColor provides Ink) {
                    Box(Modifier.fillMaxSize()) { store.App() }
                }
            }
        }
    }
    override fun onResume() { super.onResume(); store.connect() }
    override fun onDestroy() { store.close(); super.onDestroy() }
}

val Paper = Color(0xfffaf6ee)
val Milk = Color(0xfffffdf9)
val Clay = Color(0xffac492d)
val Leaf = Color(0xff35645b)
val Ink = Color(0xff2c2621)
val Dust = Color(0xff6e645b)
val Line = Color(0xffe7ded2)
val Peach = Color(0xfff6e4d9)
val Cream = Color(0xfffff6e8)
val Charcoal = Color(0xff201f1d)
val Soft = RoundedCornerShape(20.dp)
val serif = FontFamily(Font(R.font.fraunces))
val sans = FontFamily(Font(R.font.dmsans),Font(R.font.dmbold,FontWeight.Bold))
fun type(size: Int, title: Boolean=false, bold: Boolean=false) = TextStyle(
    fontFamily=if(title) serif else sans, fontSize=size.sp, lineHeight=(size * if(title) 1.13 else 1.32).sp,
    letterSpacing=if(title) (-size*.035).sp else 0.sp, fontFeatureSettings="tnum, lnum",
    fontWeight=if(bold) FontWeight.Bold else FontWeight.Normal)
fun num(n: Double, digits: Int=2, groups: Boolean=false): String {
    val pattern = (if(groups) "#,##0" else "0") + if(digits>0) "."+"#".repeat(digits) else ""
    return DecimalFormat(pattern,DecimalFormatSymbols(Locale.US)).format(n)
}
fun String.number() = trim().replace(',','.').toDoubleOrNull()?.takeIf { it.isFinite() && it in 0.0..1e9 }
@Composable fun Glyph(id: Int, color: Color, size: Int=22, label: String?=null) {
    Icon(painterResource(id),label,Modifier.size(size.dp),tint=color)
}
@Composable fun Round(id: Int, label: String, click: () -> Unit) {
    IconButton(onClick=click) {
        Box(Modifier.size(38.dp).border(1.dp,Line,CircleShape),contentAlignment=Alignment.Center) { Glyph(id,Ink,21,label) }
    }
}
@Composable fun Action(title: String, bg: Color=Clay, fg: Color=Color.White, icon: Int?=null, click: () -> Unit) {
    Button(onClick=click,modifier=Modifier.fillMaxWidth().heightIn(min=52.dp),shape=RoundedCornerShape(15.dp),
        colors=ButtonDefaults.buttonColors(containerColor=bg,contentColor=fg),
        contentPadding=PaddingValues(10.dp),border=if(bg==Color.Transparent) BorderStroke(1.dp,Leaf) else null) {
        if(icon!=null) { Glyph(icon,fg); Spacer(Modifier.width(8.dp)) }
        Text(title,style=type(16,bold=true),textAlign=TextAlign.Center)
    }
}
@Composable fun Panel(background: Color=Milk, body: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().shadow(2.dp,Soft).background(background,Soft)
        .border(1.dp,if(background==Milk) Line else Color(0xffd2e1d7),Soft).padding(18.dp),
        verticalArrangement=Arrangement.spacedBy(12.dp),content=body)
}
@Composable fun Chips(values: List<String>, selected: String, label: (String)->String={it}, choose: (String)->Unit) {
    Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(6.dp)) {
        values.forEach { value ->
            val active = value==selected
            TextButton(onClick={choose(value)},contentPadding=PaddingValues(horizontal=14.dp,vertical=7.dp),
                border=if(active) null else BorderStroke(1.dp,Line),
                colors=ButtonDefaults.textButtonColors(containerColor=if(active) Clay else Milk.copy(.4f),
                    contentColor=if(active) Color.White else Dust)) {
                Text(label(value),style=type(13,bold=active))
            }
        }
    }
}
val tabs = linkedMapOf("pieces" to R.drawable.art_pieces,"glazes" to R.drawable.art_glazes,
    "tools" to R.drawable.art_tools,"pro" to R.drawable.art_pro)
@Composable fun Store.App() {
    val row = editing
    val back = { if(pay) pay=false else if(editing!=null) editing=null else page="pieces" }
    BackHandler(enabled=pay || row!=null || page!="pieces" || working) { if(!working) back() }
    Column(Modifier.fillMaxSize().background(Paper).safeDrawingPadding().imePadding(),
        horizontalAlignment=Alignment.CenterHorizontally) {
        val scroll = key(page,row?.id) { rememberScrollState() }
        val body = Modifier.weight(1f).widthIn(max=690.dp).fillMaxWidth()
        if(row==null && page=="pieces") {
            Gallery(body)
        } else {
            Column(body.verticalScroll(scroll).padding(horizontal=20.dp,vertical=12.dp),
                verticalArrangement=Arrangement.spacedBy(16.dp)) {
                when {
                    row!=null -> Editor(row)
                    page=="settings" -> Settings()
                    page=="glazes" -> Glazes()
                    else -> { Header(); Tools() }
                }
                Spacer(Modifier.height(8.dp))
            }
        }
        if(row==null && page in tabs) {
            HorizontalDivider(color=Line)
            Row(Modifier.fillMaxWidth().background(Milk)) {
                tabs.forEach { (key,id) ->
                    val color = if(page==key) Clay else Dust
                    Column(Modifier.weight(1f).clickable { if(key=="pro") pay=true else page=key }
                        .padding(vertical=9.dp),horizontalAlignment=Alignment.CenterHorizontally) {
                        Glyph(id,color,25)
                        Text(t(key),style=type(12,bold=key==page),color=color)
                    }
                }
            }
        }
    }
    if(pay) androidx.compose.ui.window.Dialog(
        onDismissRequest={ pay=false },
        properties=androidx.compose.ui.window.DialogProperties(usePlatformDefaultWidth=false,decorFitsSystemWindows=false)
    ) {
        Column(Modifier.fillMaxSize().background(Charcoal).safeDrawingPadding(),
            horizontalAlignment=Alignment.CenterHorizontally) {
            Column(Modifier.widthIn(max=620.dp).fillMaxWidth().verticalScroll(rememberScrollState()).padding(20.dp),
                verticalArrangement=Arrangement.spacedBy(16.dp)) { Pro() }
        }
    }
    if(working) androidx.compose.ui.window.Dialog(onDismissRequest={}) { CircularProgressIndicator() }
}
@Composable fun Store.Header() {
    Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
        Glyph(R.drawable.art_brand,Clay,33)
        Text("KilnKeep",Modifier.weight(1f).padding(start=7.dp),style=type(24,true))
        Round(R.drawable.art_settings,t("settings")) { page="settings" }
    }
    if(damaged) Text(t("fileerror"),color=Clay)
}
@Composable fun Store.Settings() {
    Row(verticalAlignment=Alignment.CenterVertically) {
        Round(R.drawable.art_back,t("back")) { page="pieces" }
        Text(t("settings"),style=type(32,true))
    }
    var expanded by remember { mutableStateOf(false) }
    Panel {
        Box {
            Row(Modifier.fillMaxWidth().clickable { expanded=true }.padding(vertical=14.dp)) {
                Text(t("language"),Modifier.weight(1f))
                Text(languageNames[languages.indexOf(lang)]+"  ▾",color=Clay)
            }
            DropdownMenu(expanded,{expanded=false}) {
                languages.forEachIndexed { n,tag ->
                    DropdownMenuItem(text={Text(languageNames[n])},onClick={settings(tag); expanded=false})
                }
            }
        }
        HorizontalDivider(color=Line)
        TextButton(onClick={privacy()}) { Text(t("privacy")+"  ↗") }
        HorizontalDivider(color=Line)
        TextButton(onClick={openLink("https://256btc.com/support/")}) { Text(t("support")+"  ↗") }
        TextButton(onClick={connect(true)}) { Text(t("restorebuy")) }
    }
    Action(if(pro) t("forever") else "KilnKeep Pro") { pay=true }
    Text("KilnKeep  1.0.0",color=Dust)
}
@Composable fun Store.Pro() {
    Box(Modifier.fillMaxWidth()) {
        Image(painterResource(R.drawable.art_hero),null,Modifier.fillMaxWidth().heightIn(max=278.dp))
        IconButton({pay=false},Modifier.align(Alignment.TopEnd)) { Glyph(R.drawable.art_close,Cream,20,t("back")) }
    }
    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.Center) {
        Text("KilnKeep ",style=type(42,true),color=Cream)
        Text("Pro",style=type(42,true).copy(fontFamily=FontFamily(Font(R.font.italic))),color=Color(0xfff4a17c))
    }
    listOf("unlimited" to R.drawable.art_pieces,"fullres" to R.drawable.art_photo,"logs" to R.drawable.art_fire).forEach { (key,id) ->
        Row(Modifier.heightIn(min=44.dp),verticalAlignment=Alignment.CenterVertically) {
            Glyph(id,Color(0xffa5cec1),27)
            Text(t(key),Modifier.padding(start=14.dp),color=Cream,style=type(16))
        }
        HorizontalDivider(color=Color.White.copy(.09f))
    }
    Text(if(pro) t("forever") else product?.oneTimePurchaseOfferDetails?.formattedPrice ?: "$19.99",
        Modifier.fillMaxWidth(),color=Cream,style=type(40,bold=true),textAlign=TextAlign.Center)
    Text(t("once"),Modifier.fillMaxWidth(),color=Cream,textAlign=TextAlign.Center)
    if(!pro) Action(t("unlock"),Color(0xffed895e),Ink,R.drawable.art_unlock) { buy() }
    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceEvenly) {
        TextButton({connect(true)},Modifier.weight(1f)) { Text(t("restorebuy"),color=Cream) }
        TextButton({privacy()},Modifier.weight(1f)) { Text(t("privacy"),color=Cream) }
    }
}
