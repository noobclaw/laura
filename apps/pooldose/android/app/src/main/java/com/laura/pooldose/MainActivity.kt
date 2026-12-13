package com.laura.pooldose

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.*
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.*
import kotlin.math.*
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.*
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.saveable.rememberSaveable
import java.time.*
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlinx.coroutines.*

class MainActivity: ComponentActivity() {
    private lateinit var store:Store
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        store=Store(this)
        setContent {
            MaterialTheme(colorScheme=lightColorScheme(primary=teal,surface=white,background=soft)) { store.App() }
        }
    }
    override fun onResume() { super.onResume(); store.connect() }
    override fun onDestroy() { store.close(); super.onDestroy() }
}

@Composable fun Store.App() {
    var page by rememberSaveable { mutableStateOf("dose") }
    var previous by rememberSaveable { mutableStateOf("dose") }
    var productIndex by rememberSaveable { mutableIntStateOf(0) }
    var info by remember { mutableStateOf(false) }
    var pay by rememberSaveable { mutableStateOf(false) }
    val tabs=listOf("dose","calc","logbook","Pro")
    val dark=pay || page=="dose"
    val w=pool
    fun go(dest:String) {
        if(dest=="Pro" || (dest=="addlog" && !pro && logs>=10) || (dest=="addpool" && !pro)) { pay=true; return }
        if(page in tabs) previous=page
        page=dest
    }
    fun close() { if(pay) pay=false else page=if(page in tabs) "dose" else previous }
    BackHandler(pay || page!="dose") { close() }
    SideEffect {
        androidx.core.view.WindowCompat.getInsetsController(host.window,host.window.decorView).isAppearanceLightStatusBars=!dark
    }
    if(info) AlertDialog(onDismissRequest={info=false},title={Txt("LSI",22)},text={Txt(t("info")+"\n\n"+t("safety"),15,muted,false)},
        confirmButton={TextButton(onClick={info=false}) { Txt("OK",15,teal) }})
    Box(Modifier.fillMaxSize().background(if(dark) navy else soft)) {
        Column(Modifier.fillMaxSize().safeDrawingPadding().imePadding().background(soft),horizontalAlignment=Alignment.CenterHorizontally) {
            key(page,w.id) {
                Column(Modifier.weight(1f).widthIn(max=620.dp).fillMaxWidth().verticalScroll(rememberScrollState())) {
                    when(page) {
                        "dose" -> Home(w,::go,{info=true}) { productIndex=it; go("calc") }
                        "calc" -> Calculator(w,productIndex,{productIndex=it},::go,{info=true})
                        "logbook" -> History(w,::go)
                        else -> Column(Modifier.padX()) {
                            Gap()
                            Line { Txt(t(page),25,mod=Modifier.weight(1f)); RoundIcon(R.drawable.ic_close,t("cancel")) { close() } }
                            Gap(20)
                            when(page) {
                                "settings" -> Settings(w,::go)
                                "pools" -> Pools(w,::go)
                                else -> Editor(w,page,::go)
                            }
                        }
                    }
                    Gap(24)
                }
            }
            if(page in tabs) Line(Modifier.background(white).navigationBarsPadding().padding(vertical=8.dp)) {
                tabs.forEachIndexed { i,name ->
                    val c=if(page==name) teal else muted
                    Column(Modifier.weight(1f).clickable { go(name) },horizontalAlignment=Alignment.CenterHorizontally) {
                        Pic(listOf(R.drawable.ic_drop,R.drawable.ic_calc,R.drawable.ic_log,R.drawable.ic_crown)[i],24,c)
                        Gap(4)
                        Txt(t(name),11,c,center=true)
                    }
                }
            }
        }
        if(pay) Paywall { pay=false }
    }
}

@Composable fun Store.Home(w:Water,go:(String)->Unit,help:()->Unit,dose:(Int)->Unit) {
    Ocean(Modifier.fillMaxWidth()) {
        Column(Modifier.padX().padding(top=7.dp)) {
            Line {
                Row(Modifier.weight(1f).clickable { go("pools") },verticalAlignment=Alignment.CenterVertically) {
                    Box(Modifier.size(45.dp).panel(15,Color(0xFF154660),Color(0xFF3D6C80)),contentAlignment=Alignment.Center) { Pic(R.drawable.ic_pool,28,aqua) }
                    Gap()
                    Column {
                        Txt(w.name+" ⌄",21,white)
                        val tag=if(w.spa) t("spa") else if(w.swg) "SWG" else "FC"
                        Txt("%,.0f".format(Locale.US,display(9,w.gal,metric))+" "+unit(9,metric)+" • "+tag,14,Color(0xFFC1D8E6),false)
                    }
                }
                RoundIcon(R.drawable.ic_gear,t("settings"),white.copy(alpha=.12f),white) { go("settings") }
            }
            Gap(10)
            Box(Modifier.clickable(onClick=help)) { Gauge(w) }
        }
    }
    Column(Modifier.padX()) {
        if(w.sample) { Gap(10); Txt(t("sample"),13,teal) }
        Line(Modifier.heightIn(min=56.dp)) {
            Txt(t("readings"),20,mod=Modifier.weight(1f))
            Row(Modifier.clickable { go("edit") }.padding(vertical=10.dp)) { Pic(R.drawable.ic_pencil,16); Gap(5); Txt(t("edit"),14,teal) }
        }
        repeat(2) { r ->
            if(r==1) Gap(9)
            Row(horizontalArrangement=Arrangement.spacedBy(9.dp)) {
                repeat(3) { col ->
                    val i=r*3+col
                    val state=w.level(i)
                    Column(Modifier.weight(1f).panel(15).clickable { go("edit") }.heightIn(min=77.dp).padding(10.dp),verticalArrangement=Arrangement.SpaceBetween) {
                        Line {
                            Txt(if(i==5) t("saltreading") else label(i),14,muted)
                            Box(Modifier.size(17.dp).clip(CircleShape).background(if(state==0) tint else Color(0xFFFFF0D8)),contentAlignment=Alignment.Center) {
                                Pic(listOf(R.drawable.ic_low,R.drawable.ic_check,R.drawable.ic_up)[state+1],13,if(state==0) teal else Color(0xFFA54B09))
                            }
                        }
                        Text(buildAnnotatedString {
                            withStyle(SpanStyle(fontSize=(if(w.v[i]>=1000) 20 else 23).sp,fontWeight=FontWeight.Bold)) {
                                append(if(i==0) "%.1f".format(Locale.US,w.v[i]) else if(w.v[i]>=1000) "%,.0f".format(Locale.US,w.v[i]) else num(w.v[i]))
                            }
                            if(i!=1) append(" ppm")
                        },fontSize=11.sp,color=ink,fontFamily=fonts)
                    }
                }
            }
        }
        Gap(18)
        Row(Modifier.clickable(onClick=help),verticalAlignment=Alignment.CenterVertically) { Txt(t("exact"),20); Gap(7); Pic(R.drawable.ic_info,17,muted) }
        Gap(10)
        Column(Modifier.panel().padding(horizontal=13.dp)) {
            listOf(0,if(w.v[1]>=7.6) 4 else 9).forEachIndexed { j,i ->
                if(j>0) HorizontalDivider(color=edge)
                Line(Modifier.clickable { dose(i) }.heightIn(min=65.dp)) {
                    Image(painterResource(if(j==0) R.drawable.bottle0 else R.drawable.bottle1),null,Modifier.size(33.dp,42.dp))
                    Gap(9)
                    Column(Modifier.weight(1f)) {
                        Txt(t(productKeys[i]),15)
                        Txt(strengths[i]+" · "+label(j)+" → "+num(w.goal(i)),12,muted,false)
                    }
                    Txt(w.amount(i,w.v[j],w.goal(i),metric),19,mod=Modifier.widthIn(max=145.dp))
                }
            }
        }
        Gap(15)
        Action(t("addlog"),R.drawable.ic_plus) { go("addlog") }
        Gap()
        Txt(t("safety"),12,muted,false)
    }
}

@Composable fun Store.Editor(base:Water,page:String,go:(String)->Unit) {
    val w=remember { if(page=="addpool") Water(name="",swg=false,v=defaults.mapIndexed { i,n -> if(i==5) 0.0 else if(i==7) 700.0 else n }) else base }
    var name by rememberSaveable { mutableStateOf(w.name) }
    var spa by rememberSaveable { mutableStateOf(w.spa) }
    var swg by rememberSaveable { mutableStateOf(w.swg) }
    var inputs by rememberSaveable { mutableStateOf(w.v.mapIndexed { i,n -> num(display(i,n,metric),5) }) }
    fun update(i:Int,value:String) { inputs=inputs.toMutableList().apply { set(i,value) } }
    if(w.sample) { Txt(t("sample"),14,teal); Gap() }
    Input(t("poolname"),name,numeric=false) { name=it }
    Line {
        Txt("SWG")
        Switch(swg,{swg=it})
        Txt(t("spa"))
        Switch(spa,{ spa=it; update(6,num(display(6,if(it) 102.0 else 80.0,metric),4)) })
    }
    keys.indices.chunked(2).forEach { pair ->
        Row(horizontalArrangement=Arrangement.spacedBy(12.dp)) {
            pair.forEach { i -> Box(Modifier.weight(1f)) { Input(label(i),inputs[i],unit(i,metric)) { update(i,it) } } }
        }
        Gap()
    }
    Action(t(if(page=="addlog") "addlog" else "save")) {
        val values=inputs.mapIndexed { i,s -> parse(s)?.let { raw(i,it,metric) } ?: -1.0 }
        val next=w.copy(sample=false,name=name.trim(),spa=spa,swg=swg,v=values)
        if(page=="addlog" && logs>=10 && !pro) go("Pro")
        else if(save(next,page=="addlog")) go(if(page=="addlog") "logbook" else "dose")
    }
}
@Composable fun Store.Pools(w:Water,go:(String)->Unit) {
    rows.filter { it.at==0L }.ifEmpty { listOf(w) }.forEach { p ->
        Action(p.name+if(p.id==w.id) " ✓" else "",R.drawable.ic_pool,white,teal) {
            if(p.id==w.id || pro) { choose(p); go("dose") } else go("Pro")
        }
        Gap()
    }
    Action(t("edit")) { go("edit") }
    Gap()
    Action(t("addpool"),R.drawable.ic_plus) { go("addpool") }
}
@Composable fun Store.Settings(w:Water,go:(String)->Unit) {
    var menu by remember { mutableStateOf(false) }
    Column(Modifier.panel().padding(horizontal=15.dp)) {
        Box {
            Line(Modifier.clickable { menu=true }.heightIn(min=58.dp)) {
                Txt(t("language")); Txt(languageNames[languages.indexOf(lang)]+" ⌄",14,teal)
            }
            DropdownMenu(menu,{ menu=false }) {
                languageNames.forEachIndexed { i,s -> DropdownMenuItem(text={Txt(s)},onClick={settings(languages[i]);menu=false}) }
            }
        }
        HorizontalDivider(color=edge)
        Line(Modifier.clickable { privacy() }.heightIn(min=58.dp)) { Txt(t("privacy")); Pic(R.drawable.ic_next,18) }
        HorizontalDivider(color=edge)
        Line { Txt(t("metric")); Switch(metric,{ settings(metricUnits=it) }) }
    }
    Gap()
    Action(w.name,R.drawable.ic_pool,white,teal) { go("pools") }
    Gap()
    Action("PoolDose Pro",R.drawable.ic_crown) { go("Pro") }
    Gap()
    Action(t("support"),null,white,teal) { openLink("https://256btc.com/support/") }
}
@Composable fun Store.Paywall(close:()->Unit) {
    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(navy,Color(0xFF093554),navy))).safeDrawingPadding(),contentAlignment=Alignment.TopCenter) {
        Column(Modifier.widthIn(max=520.dp).fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom=25.dp),horizontalAlignment=Alignment.CenterHorizontally) {
            Image(painterResource(R.drawable.gem),null,Modifier.fillMaxWidth().aspectRatio(398f/222))
            Row { Txt("PoolDose ",36,white); Txt("Pro",36,aqua) }
            Txt(t("forever"),16,white,false,center=true)
            Column(Modifier.padding(26.dp),verticalArrangement=Arrangement.spacedBy(20.dp)) {
                listOf("unlimited","spa","backuprestore").forEachIndexed { i,key ->
                    Line {
                        Box(Modifier.size(48.dp).panel(15,Color(0xFF11495D),Color(0xFF226071)),contentAlignment=Alignment.Center) {
                            Pic(listOf(R.drawable.ic_infinity,R.drawable.ic_hot,R.drawable.ic_restore)[i],27,aqua)
                        }
                        Gap(15)
                        Column(Modifier.weight(1f)) {
                            Txt(t(key)+if(i==1) " & SWG" else "",17,white)
                            Txt(t(listOf("history","multiple","offline")[i]),13,Color(0xFFC2D7E6),false)
                        }
                    }
                }
                HorizontalDivider(color=white.copy(alpha=.16f))
                if(!pro) {
                    Column(Modifier.fillMaxWidth(),horizontalAlignment=Alignment.CenterHorizontally) {
                        Txt(product?.oneTimePurchaseOfferDetails?.formattedPrice ?: "$14.99",42,white)
                        Txt(t("once"),15,white,false,center=true)
                    }
                    Action(if(busy) "…" else t("unlock"),R.drawable.ic_unlock,aqua,navy) { buy() }
                } else Action("✓ PoolDose Pro",null,aqua,navy,close)
                Line {
                    Txt(t("restore"),13,white,false,Modifier.weight(1f).clickable {connect(true)}.padding(8.dp),true)
                    Txt(t("privacy"),13,white,false,Modifier.weight(1f).clickable {privacy()}.padding(8.dp),true)
                }
            }
        }
        Box(Modifier.align(Alignment.TopEnd).padding(12.dp)) { RoundIcon(R.drawable.ic_close,t("cancel"),white.copy(alpha=.1f),white,close) }
    }
}

@Composable fun Store.Calculator(w:Water,start:Int,select:(Int)->Unit,go:(String)->Unit,help:()->Unit) {
    var volume by rememberSaveable { mutableStateOf(false) }
    Column(Modifier.padX()) {
        Line(Modifier.heightIn(min=62.dp)) {
            Txt(t("calc"),30,mod=Modifier.weight(1f))
            Txt(if(metric) "L ⇄ gal" else "gal ⇄ L",13,teal,mod=Modifier.panel(12)
                .clickable { settings(metricUnits=!metric) }.padding(9.dp))
            Gap(6)
            RoundIcon(R.drawable.ic_info,t("info"),onClick=help)
        }
        Gap(8)
        Row(Modifier.fillMaxWidth().panel(14,Color(0xFFE0EAF0)).padding(4.dp)) {
            listOf("chemical","volume").forEachIndexed { i,k ->
                val active=volume==(i==1)
                Txt(t(k),14,if(active) teal else muted,mod=Modifier.weight(1f).clip(RoundedCornerShape(11.dp))
                    .background(if(active) white else Color.Transparent).clickable {volume=i==1}.padding(10.dp),center=true)
            }
        }
        Gap(16)
        if(volume) Volume(w,go) else Chemical(w,start,select,go)
    }
}
@Composable fun Store.Volume(w:Water,go:(String)->Unit) {
    var spa by rememberSaveable { mutableStateOf(w.spa) }
    var shape by rememberSaveable { mutableIntStateOf(if(spa) 1 else 0) }
    fun initial() = listOf(if(spa) (if(shape==1) 7.0 else 8.0) else if(shape==1) 20.0 else 30.0,if(spa) 6.0 else 15.0,
        if(spa) 3.0 else 4.5,if(spa) 5.0 else 12.0).map { num(if(metric) it*.3048 else it,5) }
    var dims by rememberSaveable { mutableStateOf(initial()) }
    var dimensionMetric by rememberSaveable { mutableStateOf(metric) }
    LaunchedEffect(metric) {
        if (dimensionMetric!=metric) {
            dims=dims.map { field -> parse(field)?.let { num(if(metric) it*.3048 else it/.3048,7) } ?: "" }
            dimensionMetric=metric
        }
    }
    Line {
        Txt(t("shape"),19,mod=Modifier.weight(1f))
        Txt(t("spa"),14); Gap(8)
        Switch(spa,{ spa=it; shape=if(it) 1 else 0; dims=initial() })
    }
    Gap(8)
    Row(horizontalArrangement=Arrangement.spacedBy(7.dp)) {
        Chem.shapes.forEachIndexed { i,key ->
            val active=shape==i
            val c=if(active) teal else muted
            Column(Modifier.weight(1f).panel(14,if(active) tint else white,if(active) teal else edge)
                .clickable {shape=i; dims=initial()}.heightIn(min=78.dp).padding(vertical=10.dp),
                horizontalAlignment=Alignment.CenterHorizontally) {
                Icon(painterResource(listOf(R.drawable.form0,R.drawable.form1,R.drawable.form2,R.drawable.form3)[i]),null,Modifier.size(41.dp,32.dp),tint=c)
                Gap(7)
                Txt(t(key),11,c,center=true)
            }
        }
    }
    Gap(8)
    val u=if(metric) "m" else "ft"
    Diagram(shape,dims,u)
    Gap(10)
    val fields=when(shape) { 1->listOf(0,2); 3->listOf(0,1,3,2); else->listOf(0,1,2) }
    fields.chunked(if(shape==3) 2 else 3).forEach { group ->
        Row(horizontalArrangement=Arrangement.spacedBy(9.dp)) {
            group.forEach { i ->
                val title=when(i) { 0->t(if(shape==1) "diameter" else "lengthval"); 1->t("widthval")+if(shape==3) " A" else ""; 2->t("depth"); else->t("widthval")+" B" }
                Box(Modifier.weight(1f)) { Input(title,dims[i],u) { s->dims=dims.toMutableList().apply { set(i,s) } } }
            }
        }
        Gap()
    }
    val d=dims.map { (parse(it) ?: 0.0)/(if(metric) .3048 else 1.0) }
    val gal=Chem.volume(Chem.shapes[shape],d[0],d[1],d[2],d[3])
    val ok=fields.all { d[it]>0 } && gal in 1.0..limits[9]
    Ocean(Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp))) {
        Column(Modifier.padding(17.dp)) {
            Row { Pic(R.drawable.ic_waves,19,aqua); Gap(7); Txt(t("estimate"),14,white,false) }
            Gap()
            Line(Modifier.clickable { settings(metricUnits=!metric) }) {
                Txt(if(ok) "%,.0f ".format(Locale.US,display(9,gal,metric))+unit(9,metric) else "—",21,white,mod=Modifier.weight(1f))
                Pic(R.drawable.ic_swap,22,aqua)
                Txt(if(ok) "%,.0f ".format(Locale.US,display(9,gal,!metric))+unit(9,!metric) else "—",21,white,mod=Modifier.weight(1f),center=true)
            }
        }
    }
    Gap(16)
    Action(t("usevol"),R.drawable.ic_right) {
        if(!ok) notifyUser("invalid") else {
            val v=w.v.toMutableList()
            v[9]=gal
            if(spa!=w.spa) v[6]=if(spa) 102.0 else 80.0
            val next=w.copy(spa=spa,v=v)
            if(save(next,false)) { completed(); go("dose") }
        }
    }
}
@Composable fun Store.Chemical(w:Water,i:Int,select:(Int)->Unit,go:(String)->Unit) {
    val index=keys.indexOf(Chem.fields[i])
    var menu by remember { mutableStateOf(false) }
    var nextShock by remember { mutableStateOf(false) }
    var current by rememberSaveable(i) { mutableStateOf(num(w.v[index])) }
    var target by rememberSaveable(i) { mutableStateOf(if(nextShock && i==0) w.fc[2].toString() else num(w.goal(i))) }
    LaunchedEffect(i) { nextShock=false }
    var result by rememberSaveable(i) { mutableStateOf(false) }
    fun productName(j:Int)=t(productKeys[j])+" "+strengths[j]+" · "+label(keys.indexOf(Chem.fields[j]))+if(j in 4..7) " ↓" else " ↑"
    Line(Modifier.clickable {go("edit")}.padding(vertical=7.dp)) {
        Txt(w.name+" · "+num(display(9,w.gal,metric),0)+" "+unit(9,metric),15,teal,mod=Modifier.weight(1f))
        Pic(R.drawable.ic_pencil,18)
    }
    if(w.sample) Txt(t("sample"),13,teal)
    Gap()
    Txt(t("product"),14,muted)
    Gap(6)
    Box {
        Line(Modifier.panel().clickable {menu=true}.padding(14.dp)) {
            Txt(productName(i),15,mod=Modifier.weight(1f)); Pic(R.drawable.ic_down)
        }
        DropdownMenu(menu,{ menu=false }) {
            Chem.products.indices.forEach { j ->
                DropdownMenuItem(text={Txt(productName(j)+if(j>=10 && !pro) " · Pro" else "",14)},
                    onClick={menu=false; if(j>=10 && !pro) go("Pro") else select(j)})
            }
        }
    }
    Gap(16)
    Row(horizontalArrangement=Arrangement.spacedBy(12.dp)) {
        Box(Modifier.weight(1f)) { Input(t("currentval"),current,unit(index,metric)) {current=it;result=false} }
        Box(Modifier.weight(1f)) { Input(t("targetval"),target,unit(index,metric)) {target=it;result=false} }
    }
    Gap()
    val a=parse(current)
    val b=parse(target)
    if(i>=10 && !pro) Action("PoolDose Pro") {go("Pro")}
    else {
        Ocean(Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp))) {
            Column(Modifier.padding(18.dp)) {
                Txt(t("exact")+" · TA "+num(w.v[2])+" ppm",14,white,false)
                Txt(if(result && a!=null && b!=null) w.amount(i,a,b,metric) else "—",34,aqua)
            }
        }
        Gap()
        Action(t("calculate"),R.drawable.ic_calc) {
            if(a==null || b==null || a !in 0.0..limits[index] || b !in 0.0..limits[index] ||
                (index==1 && (a==0.0 || b==0.0 || w.v[2]<=0)) || (if(i in 4..7) b > a else b < a)) notifyUser("invalid")
            else { if(!result) completed(); result=true }
        }
    }
    Gap()
    Column(Modifier.fillMaxWidth().panel().padding(15.dp)) {
        if(w.spa) Txt("FC 3–5 ppm · "+t("bromine")+" 4–6 ppm")
        else {
            Txt("FC / CYA "+num(w.v[4])+" ppm"+if(w.swg) " · SWG" else "")
            Gap(6)
            Txt(t("minimum")+" "+w.fc[0]+" · "+t("targetval")+" "+w.fc[1]+" ppm",14,muted,false)
            TextButton(onClick={
                if(!pro) go("Pro") else if(i<=3) { target=w.fc[2].toString();result=false }
                else { nextShock=true; select(0) }
            }) { Txt("SLAM · "+if(pro) w.fc[2].toString()+" ppm" else "Pro",15,teal) }
        }
    }
    Gap()
    Txt(t("safety"),13,muted,false)
}

@Composable fun Store.History(w:Water,go:(String)->Unit) {
    val scope=rememberCoroutineScope()
    var range by rememberSaveable { mutableIntStateOf(7) }
    var filter by rememberSaveable { mutableIntStateOf(0) }
    var limit by rememberSaveable { mutableIntStateOf(10) }
    var expanded by remember { mutableStateOf<Water?>(null) }
    var deleting by remember { mutableStateOf<Water?>(null) }
    var pendingRows by remember { mutableStateOf<List<Water>?>(null) }
    var menu by remember { mutableStateOf(false) }
    val locale=Locale.forLanguageTag(lang)
    val entries=remember(rows,w.id) { rows.filter { it.at>0 && it.id==w.id }.sortedByDescending { it.at } }
    fun date(p:Water,pattern:String="MMM d")=Instant.ofEpochMilli(p.at).atZone(ZoneId.systemDefault()).format(DateTimeFormatter.ofPattern(pattern,locale))
    val recent=if(filter==0) entries else entries.filter { Chem.zone(it.lsi)==filter-2 }
    val trend=entries.takeWhile { it.at>=System.currentTimeMillis()-range*86400000L }.reversed()
    fun share(p:Water) {
        val report=buildString {
            appendLine(p.name+" · "+if(p.at==0L) t("readings") else date(p,"yyyy-MM-dd HH:mm"))
            appendLine("LSI "+p.score+" · "+t(zones[Chem.zone(p.lsi)+1]))
            keys.indices.forEach { appendLine(label(it)+" "+num(display(it,p.v[it],metric))+" "+unit(it,metric)) }
            appendLine(t("safety"))
            append("Made with PoolDose")
        }
        host.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT,report),t("share")))
    }
    fun export(uri:android.net.Uri?,csv:Boolean) {
        if(uri==null) return
        val snapshot=rows.ifEmpty { listOf(w) }
        scope.launch {
            try {
                withContext(Dispatchers.IO) {
                    requireNotNull(host.contentResolver.openOutputStream(uri,"wt")).bufferedWriter().use { it.write(Backup.encode(snapshot,csv)) }
                }
            } catch (_:Exception) { notifyUser("fileerror") }
        }
    }
    val json=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) {export(it,false)}
    val csv=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("text/csv")) {export(it,true)}
    val importer=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if(uri!=null) scope.launch {
            try {
                pendingRows=withContext(Dispatchers.IO) {
                    val text=requireNotNull(host.contentResolver.openInputStream(uri)).bufferedReader().use { input ->
                        val out=StringBuilder()
                        val buf=CharArray(8192)
                        while(true) {
                            val n=input.read(buf)
                            if(n<0) break
                            out.append(buf,0,n)
                            require(out.length<=32*1024*1024)
                        }
                        out.toString()
                    }
                    Backup.decode(text)
                }
            } catch (_:Exception) { notifyUser("fileerror") }
        }
    }
    if(pendingRows!=null || deleting!=null) AlertDialog(onDismissRequest={pendingRows=null;deleting=null},
        title={Txt(t(if(deleting==null) "replaceall" else "confirmdelete"),19)},
        confirmButton={ TextButton(onClick={
            pendingRows?.let { next -> if(pro && write(next,true)) choose(next.first { it.at==0L }) }
            deleting?.let { write(rows-it) }
            pendingRows=null;deleting=null;expanded=null
        }) { Txt(t(if(deleting==null) "importfile" else "removeitem"),14,teal) } },
        dismissButton={TextButton(onClick={pendingRows=null;deleting=null}) {Txt(t("cancel"))}})
    Column(Modifier.padX()) {
        Gap(10)
        Line {
            Txt(t("logbook"),31,mod=Modifier.weight(1f))
            RoundIcon(R.drawable.ic_plus,t("addlog"),teal,white) { go("addlog") }
        }
        Row { Pic(R.drawable.ic_device,17); Gap(6); Txt(t("saved")+if(!pro) " · $logs/10" else "",14,muted,false) }
        Gap(18)
        Column(Modifier.fillMaxWidth().panel().padding(15.dp)) {
            Line {
                Txt(t("trends"),18,mod=Modifier.weight(1f))
                Txt(if(pro) "$range "+t("days")+" ⌄" else "Pro",13,teal,mod=Modifier.panel(10,soft).clickable {
                    if(pro) range=if(range==7) 30 else 7 else go("Pro")
                }.padding(8.dp))
            }
            Gap(8)
            if(pro && trend.isNotEmpty()) {
                val last=trend.last()
                Row { Txt("● FC "+num(last.v[0])+" ppm",14,blue); Gap(15); Txt("● pH "+num(last.v[1]),14,orange) }
                TrendChart(trend)
                Line { Txt(date(trend.first()),12,muted); Txt(date(last),12,muted) }
            } else if(pro) Txt(t("emptylog"),14,muted,false)
            else Txt(t("history"),14,muted,false,Modifier.clickable {go("Pro")})
        }
        Line(Modifier.heightIn(min=58.dp)) {
            Txt(t("recent"),20,mod=Modifier.weight(1f))
            TextButton(onClick={ filter=(filter+1)%4 }) {
                Pic(R.drawable.ic_filter,18); Gap(5)
                Txt(t(if(filter==0) "filter" else zones[filter-1]),13,teal)
            }
        }
        Column(Modifier.fillMaxWidth().panel().padding(horizontal=13.dp)) {
            if(recent.isEmpty()) Txt(t("emptylog"),14,muted,false,Modifier.padding(16.dp))
            recent.take(limit).forEachIndexed { i,e ->
                if(i>0) HorizontalDivider(color=edge)
                Line(Modifier.clickable { expanded=if(expanded==e) null else e }.heightIn(min=72.dp)) {
                    Column { Txt(date(e)); Txt(date(e,"HH:mm"),12,muted,false) }
                    Column { Txt("FC",12,muted,false); Txt(num(e.v[0])) }
                    Column { Txt("pH",12,muted,false); Txt(num(e.v[1])) }
                    Column { Txt("LSI",12,muted,false); Txt(e.score,14,if(Chem.zone(e.lsi)==0) teal else ink,mod=Modifier.panel(7,if(Chem.zone(e.lsi)==0) tint else soft).padding(4.dp)) }
                    Pic(R.drawable.ic_next,18,muted)
                }
                if(expanded==e) {
                    Txt(keys.indices.joinToString(" · ") {label(it)+" "+num(display(it,e.v[it],metric))+" "+unit(it,metric)},13,muted,false)
                    Line {
                        TextButton(onClick={ share(e) }) { Txt(t("share"),14,teal) }
                        TextButton(onClick={ deleting=e }) { Txt(t("removeitem"),14,Color(0xFFA54B09)) }
                    }
                }
            }
            if(limit<recent.size) TextButton(onClick={limit+=20}) {Txt(t("nextpage"),14,teal)}
        }
        Gap(18)
        Box {
            Action(t("backup"),R.drawable.ic_backup) { if(pro) menu=true else go("Pro") }
            DropdownMenu(menu,{menu=false}) {
                DropdownMenuItem(text={Txt("JSON")},onClick={menu=false;json.launch("PoolDose.json")})
                DropdownMenuItem(text={Txt("CSV")},onClick={menu=false;csv.launch("PoolDose.csv")})
                DropdownMenuItem(text={Txt(t("importfile"))},onClick={menu=false;importer.launch(arrayOf("*/*"))})
            }
        }
        Gap(10)
        Action(t("share"),R.drawable.ic_share,white,teal) { share(entries.firstOrNull() ?: w) }
    }
}
