package com.laura.framecut

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.*
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.text.style.TextOverflow

val ink=Color(0xff14191f)
val paper=Color(0xfffaf8f4)
val gray=Color(0xff62686f)
val amber=Color(0xfff68a29)
val rust=Color(0xffb95009)
val edge=Color(0xffdfded9)
val white=Color.White
private val inter=FontFamily(Font(R.font.inter500,FontWeight.Medium),Font(R.font.inter700,FontWeight.Bold))
@Composable fun Txt(text: String, size: Int=16, bold: Boolean=true, color: Color=ink, mod: Modifier=Modifier, lines: Int=Int.MAX_VALUE) {
    Text(text,mod,color=color,fontSize=size.sp,lineHeight=(size*1.24).sp,fontFamily=inter,
        fontWeight=if(bold) FontWeight.Bold else FontWeight.Medium,letterSpacing=(-0.026*size).sp,
        maxLines=lines,overflow=TextOverflow.Ellipsis)
}
@Composable fun Glyph(key: String,size: Int=22,tint: Color=ink,description: String?=null) {
    Icon(painterResource(glyphs.getValue(key)),description,Modifier.size(size.dp),tint)
}
fun Modifier.panel(bg: Color=white,line: Color=edge,r: Int=15): Modifier {
    val shape=RoundedCornerShape(r.dp)
    return clip(shape).background(bg).border(1.dp,line,shape)
}
@Composable fun Action(label: String,icon: String,click: ()->Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min=55.dp).clip(RoundedCornerShape(14.dp)).background(amber)
        .clickable(onClick=click).padding(10.dp),horizontalArrangement=Arrangement.Center,verticalAlignment=Alignment.CenterVertically) {
        Glyph(icon)
        Spacer(Modifier.width(10.dp))
        Txt(label,17)
    }
}
@Composable fun Tool(icon: String,desc: String,tint: Color=ink,click: ()->Unit) {
    Box(Modifier.size(40.dp).clip(CircleShape).clickable(onClick=click),contentAlignment=Alignment.Center) { Glyph(icon,22,tint,desc) }
}
class MainActivity : ComponentActivity() {
    private lateinit var store: Store
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        store=Store(this)
        savedInstanceState?.let { state ->
            val data=store.layout
            val kind=state.getString("kind",data.kind)
            store.layout=Layout(kind,state.getString("mode",data.mode),
                defaults.mapValues { (key,value) -> state.getDouble("input.$key",value) })
            store.page=state.getString("page",kind)
            store.selected=state.getString("chosen","")
            store.title=state.getString("title","")
            store.pay=state.getBoolean("offer")
        }
        setContent {
            MaterialTheme(colorScheme=lightColorScheme(primary=rust,background=paper,surface=white)) { Root(store) }
        }
    }
    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString("kind",store.layout.kind)
        outState.putString("mode",store.layout.mode)
        store.layout.values.forEach { (key,value) -> outState.putDouble("input.$key",value) }
        outState.putString("page",store.page)
        outState.putString("chosen",store.selected)
        outState.putString("title",store.title)
        outState.putBoolean("offer",store.pay)
    }
    override fun onResume() { super.onResume(); store.connect() }
    override fun onDestroy() { store.close(); super.onDestroy() }
}

@Composable private fun Root(s: Store) {
    var settings by remember { mutableStateOf(false) }
    BackHandler(s.pay || settings || s.page!="stair") {
        when {
            s.pay -> s.pay=false
            settings -> settings=false
            else -> { if(!s.layout.stair) s.title=""; s.layout=s.layout.copy(kind="stair"); s.page="stair" }
        }
    }
    Column(Modifier.fillMaxSize().background(if(s.pay) ink else paper).safeDrawingPadding(),horizontalAlignment=Alignment.CenterHorizontally) {
        if(s.pay) Offer(s)
        else if(settings) Settings(s) { settings=false }
        else {
            key(s.page) {
                Column(Modifier.weight(1f).widthIn(max=650.dp).fillMaxWidth().verticalScroll(rememberScrollState())
                    .padding(horizontal=20.dp,vertical=8.dp),verticalArrangement=Arrangement.spacedBy(15.dp)) {
                    if(s.page=="projects") Projects(s) else Calculator(s) { settings=true }
                    Spacer(Modifier.height(16.dp))
                }
            }
            HorizontalDivider(color=edge)
            Row(Modifier.fillMaxWidth().background(white)) {
                listOf("stair" to "stairs","roof" to "rafters","projects" to "projects","pro" to "pro").forEach { (p,g) ->
                    val active=s.page==p
                    Column(Modifier.weight(1f).clickable {
                        if(p=="pro") s.pay=true else {
                            if(p!="projects" && s.layout.kind!=p) { s.layout=s.layout.copy(kind=p); s.title="" }
                            s.page=p
                        }
                    }.padding(vertical=10.dp),horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(5.dp)) {
                        Glyph(g,25,if(active) amber else gray)
                        Txt(if(p=="pro") "Pro" else s.t(g),12,active,if(active) rust else gray,lines=1)
                    }
                }
            }
        }
    }
}

@Composable private fun Settings(s: Store,close: ()->Unit) {
    var menu by remember { mutableStateOf(false) }
    Column(Modifier.widthIn(max=650.dp).fillMaxWidth().verticalScroll(rememberScrollState()).padding(20.dp),verticalArrangement=Arrangement.spacedBy(16.dp)) {
        Row(verticalAlignment=Alignment.CenterVertically) {
            Tool("back",s.t("cancel"),click=close)
            Txt(s.t("settings"),26)
        }
        Column(Modifier.panel()) {
            Row(Modifier.fillMaxWidth().clickable { menu=true }.padding(16.dp)) {
                Txt(s.t("language"),mod=Modifier.weight(1f))
                Txt(languageNames[languages.indexOf(s.lang)],15,false,rust)
                DropdownMenu(expanded=menu,onDismissRequest={menu=false}) {
                    languages.forEachIndexed { i,l ->
                        DropdownMenuItem(text={ Txt(languageNames[i]) },onClick={ s.settings(l); menu=false })
                    }
                }
            }
            HorizontalDivider()
            Txt(s.t("privacy"),16,false,rust,Modifier.fillMaxWidth().clickable { s.privacy() }.padding(16.dp))
        }
        Metric(s)
        TextButton(onClick={ s.layout=Layout(s.layout.kind); s.title=""; close() }) { Txt(s.t("reset")) }
        TextButton(onClick={ s.openLink("https://256btc.com/support/") }) { Txt(s.t("support")) }
    }
}
@Composable fun Metric(s: Store) {
    Row(verticalAlignment=Alignment.CenterVertically) {
        Txt(s.t("metric"),mod=Modifier.weight(1f))
        Switch(checked=s.metric,onCheckedChange={ s.settings(metricUnits=it) })
    }
}

@Composable private fun Offer(s: Store) {
    Column(Modifier.widthIn(max=520.dp).fillMaxWidth().verticalScroll(rememberScrollState()),horizontalAlignment=Alignment.CenterHorizontally) {
        Box {
            Image(painterResource(R.drawable.hero),null,Modifier.fillMaxWidth().aspectRatio(404f/338).background(Color(0xff202d39)),contentScale=ContentScale.FillWidth)
            Box(Modifier.matchParentSize().background(Brush.verticalGradient(0.6f to Color.Transparent,1f to ink)))
            Box(Modifier.align(Alignment.TopEnd).padding(14.dp).background(white.copy(alpha=0.1f),CircleShape)) {
                Tool("close",s.t("cancel"),white) { s.pay=false }
            }
        }
        Row(Modifier.offset(y=(-18).dp)) { Txt("FrameCut ",40,true,white); Txt("Pro",40,true,amber) }
        Column(Modifier.padding(horizontal=24.dp,vertical=10.dp),verticalArrangement=Arrangement.spacedBy(18.dp),horizontalAlignment=Alignment.CenterHorizontally) {
            listOf("rafters" to "featureRoof","projects" to "featureJobs","file" to "featurePrint","lumber" to "featureWood").forEach { (g,k) ->
                Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(14.dp),verticalAlignment=Alignment.CenterVertically) {
                    Glyph(g,24,amber)
                    Txt(s.t(k),16,true,white)
                }
            }
            HorizontalDivider(color=white.copy(alpha=0.15f))
            if(!s.pro) {
                Txt(s.product?.oneTimePurchaseOfferDetails?.formattedPrice ?: "$19.99",48,true,white)
                Txt(s.t("once"),16,false,white)
                Action(s.t("unlock"),"lock") { s.buy() }
            }
            Txt(s.t("forever"),15,true,white)
            Row(horizontalArrangement=Arrangement.spacedBy(16.dp)) {
                Txt(s.t("restore"),14,false,white,Modifier.weight(1f).clickable { s.connect(true) }.padding(vertical=10.dp))
                Txt(s.t("privacy"),14,false,white,Modifier.weight(1f).clickable { s.privacy() }.padding(vertical=10.dp))
            }
        }
    }
}
