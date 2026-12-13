package com.laura.voltrun

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.SystemBarStyle
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.res.*
import androidx.compose.ui.text.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.*

class MainActivity : ComponentActivity() {
    private lateinit var store: Store
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(statusBarStyle=SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle=SystemBarStyle.dark(android.graphics.Color.TRANSPARENT))
        store = Store(this)
        savedInstanceState?.getString("draft")?.let {
            runCatching { store.run = Run.read(org.json.JSONObject(it)) }
            store.tab = savedInstanceState.getInt("tab")
        }
        setContent {
            MaterialTheme(colorScheme=darkColorScheme(primary=Gold,background=Navy,surface=Panel)) {
                store.App()
            }
        }
    }
    override fun onSaveInstanceState(outState:Bundle) {
        outState.putString("draft",store.run.json().toString())
        outState.putInt("tab",store.tab)
        super.onSaveInstanceState(outState)
    }
    override fun onResume() { super.onResume(); store.connect() }
    override fun onDestroy() { store.close(); super.onDestroy() }
}

val Navy=Color(0xFF0D141C)
val Panel=Color(0xFF151F2B)
val Input=Color(0xFF192431)
val Gold=Color(0xFFFFB424)
val Amber=Color(0xFFF59E0B)
val Ink=Color(0xFFF8FAFC)
val Hint=Color(0xFFA4B3C4)
val Edge=Color(0xFF2B3847)
val Green=Color(0xFF55DF92)
val Bad=Color(0xFFFF927E)
val inter=FontFamily(Font(R.font.inter500,FontWeight.Medium),Font(R.font.inter700,FontWeight.Bold))

@Composable fun T(s:String,n:Int=15,c:Color=Ink,m:Modifier=Modifier,bold:Boolean=true,center:Boolean=false,italic:Boolean=false) {
    Text(s,modifier=m,color=c,fontFamily=inter,fontWeight=if(bold) FontWeight.Bold else FontWeight.Medium,
        fontSize=n.sp,letterSpacing=(-n*.026).sp,lineHeight=(n*1.24).sp,
        fontStyle=if(italic) FontStyle.Italic else FontStyle.Normal,
        textAlign=if(center) TextAlign.Center else TextAlign.Start,style=TextStyle(fontFeatureSettings="tnum"))
}
@Composable fun Pic(id:Int,c:Color=Hint,n:Int=21,desc:String?=null) {
    Icon(painterResource(id),desc,Modifier.size(n.dp),tint=c)
}
fun Modifier.card(color:Color=Panel,r:Int=18):Modifier {
    val shape=RoundedCornerShape(r.dp)
    return clip(shape).background(color).border(1.dp,Edge,shape)
}
@Composable fun Action(title:String,icon:Int,go:()->Unit) {
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp))
        .background(Brush.verticalGradient(listOf(Color(0xFFFFB526),Amber))).clickable(onClick=go)
        .heightIn(min=55.dp).padding(10.dp),Arrangement.Center,Alignment.CenterVertically) {
        Pic(icon,Navy)
        Spacer(Modifier.width(9.dp))
        T(title,16,Navy,center=true)
    }
}
@Composable fun Choices(labels:List<String>,active:Int,go:(Int)->Unit) {
    Row(Modifier.fillMaxWidth().card(Panel,13).padding(4.dp),verticalAlignment=Alignment.CenterVertically) {
        labels.forEachIndexed { i,label ->
            Box(Modifier.weight(1f).clip(RoundedCornerShape(9.dp))
                .background(if(i==active) Amber else Color.Transparent).clickable { go(i) }
                .heightIn(min=40.dp).padding(4.dp),contentAlignment=Alignment.Center) {
                T(label,14,if(i==active) Navy else Hint,center=true)
            }
        }
    }
}
@Composable fun Field(title:String,value:String,m:Modifier=Modifier,go:()->Unit) {
    Column(m.card(Input,13).clickable(onClick=go).heightIn(min=70.dp).padding(12.dp),Arrangement.Center) {
        T(title,12,Hint,bold=false)
        Spacer(Modifier.height(5.dp))
        Row(verticalAlignment=Alignment.CenterVertically) {
            T(value,when { value.length>10 -> 14; value.length>7 -> 16; else -> 18 },m=Modifier.weight(1f))
            Pic(R.drawable.ic_chevron,Hint,15)
        }
    }
}
@Composable fun Badge(ok:Boolean,s:String) {
    val color=if(ok) Green else Bad
    Row(Modifier.clip(RoundedCornerShape(7.dp)).background(color.copy(alpha=.13f)).padding(horizontal=8.dp,vertical=5.dp),
        verticalAlignment=Alignment.CenterVertically) {
        Pic(if(ok) R.drawable.ic_check else R.drawable.ic_close,color,15)
        Spacer(Modifier.width(4.dp))
        T(s,12,color)
    }
}
private val tabs=listOf("bend","voltage","ampacity","runs","Pro")
private val icons=listOf(R.drawable.ic_bend,R.drawable.ic_bolt,R.drawable.ic_table,R.drawable.ic_runs,R.drawable.ic_lock)

@Composable fun Store.App() {
    val r=run
    var page by remember { mutableStateOf("") }
    var previous by remember { mutableIntStateOf(0) }
    var selected by remember { mutableIntStateOf(-1) }
    fun go(i:Int) { if(tab!=4) previous=tab; tab=i; page="" }
    fun open(key:String,paid:Boolean=false) { if(paid && !pro) go(4) else page=key }
    fun add() {
        if(r.travel<0) notifyUser("short_run") else open("name",rows.size>=3 || r.advanced)
    }
    LaunchedEffect(pro) { if(!pro && run.advanced) run=run.copy(mode=0,ambient=30,ccc=3) }
    BackHandler(page.isNotEmpty() || tab!=0) { if(page.isNotEmpty()) page="" else go(if(tab==4) previous else 0) }
    Column(Modifier.fillMaxSize().background(Navy).safeDrawingPadding(),horizontalAlignment=Alignment.CenterHorizontally) {
        key(tab) {
            Column(Modifier.weight(1f).widthIn(max=620.dp).fillMaxWidth().verticalScroll(rememberScrollState())
                .padding(horizontal=20.dp,vertical=12.dp),verticalArrangement=Arrangement.spacedBy(16.dp)) {
                if(tab==4) ProPage { go(previous) } else {
                    Row(Modifier.fillMaxWidth().heightIn(min=42.dp),verticalAlignment=Alignment.CenterVertically) {
                        Pic(R.drawable.ic_bolt,Gold,27)
                        T("VoltRun",24,m=Modifier.weight(1f),italic=true)
                        Row(Modifier.card(Amber.copy(alpha=.07f),7).clickable { go(4) }.padding(7.dp),
                            verticalAlignment=Alignment.CenterVertically) {
                            Pic(R.drawable.ic_shield,Gold,15)
                            T(" "+t("zero"),11,Gold)
                        }
                        IconButton(onClick={open("settings")}) { Pic(R.drawable.ic_gear,Hint,22,t("settings")) }
                    }
                    Row(verticalAlignment=Alignment.CenterVertically) {
                        T(t(listOf("title","drop","ampacity","runs")[tab]),30,m=Modifier.weight(1f))
                        if(tab==2) T("NEC 310.16",12,Hint,Modifier.card(Input,7).padding(6.dp))
                        IconButton(onClick={open(listOf("more","target","warning_note","settings")[tab])}) {
                            Pic(if(tab<2) R.drawable.ic_sliders else R.drawable.ic_info,desc=t(listOf("more","drop","ampacity","settings")[tab]))
                        }
                    }
                    when(tab) {
                        0 -> {
                            Choices(listOf(0,1,2).map { t(modes[it]) },r.mode) {
                                if(it==1 && !pro) go(4) else run=r.copy(mode=it)
                            }
                            if(r.mode>=3) T(t(modes[r.mode]),16,Gold)
                            Row(horizontalArrangement=Arrangement.spacedBy(10.dp)) {
                                Field(t("conduit"),r.conduit,Modifier.weight(1.45f)) { open("conduit") }
                                when(r.mode) {
                                    2 -> Field(t("deduct"),inches(r.deduct),Modifier.weight(1f)) { open("deduct") }
                                    1 -> Field(t("angle"),"45°",Modifier.weight(1f)) { open("more") }
                                    else -> Field(t("angle"),fmt(r.angle,if(r.angle==22.5)1 else 0)+"°",Modifier.weight(1f)) { open("angle") }
                                }
                                Field(t("height"),inches(r.height),Modifier.weight(1f)) { open("height") }
                            }
                            when(r.mode) {
                                2 -> Field(t("radius")+" · "+t("gain")+" "+inches(r.gain),inches(r.radius)) { open("radius") }
                                3 -> Field(t("roll"),inches(r.roll)) { open("roll") }
                                4 -> Field(t("width"),inches(r.width)) { open("width") }
                            }
                            Column(Modifier.card()) {
                                Box {
                                    Blueprint(r,t("mark"))
                                    IconButton(onClick={open("blueprint")},modifier=Modifier.align(Alignment.TopEnd)) { Pic(R.drawable.ic_expand,desc=t("title")) }
                                }
                                Row(Modifier.fillMaxWidth().padding(20.dp)) {
                                    for(i in 0..1) {
                                        Column(Modifier.weight(1f)) {
                                            val title=if(i==0) when(r.mode){ 1->"spacing";2->"mark";else->"travel" } else if(r.mode==2)"deduct" else "shrink"
                                            Row(verticalAlignment=Alignment.CenterVertically) {
                                                Pic(if(i==0)R.drawable.ic_travel else R.drawable.ic_shrink,Hint,17)
                                                T(" "+t(title),14,Hint)
                                            }
                                            val value=if(i==1)inches(r.shrink) else if(r.travel<0)t("short_run") else inches(r.travel)
                                            T(value,if(value.length>7)23 else 32,if(i==0 && r.travel<0) Bad else Gold)
                                        }
                                    }
                                }
                            }
                            Action(t("add"),R.drawable.ic_plus) { add() }
                            TextButton(onClick={open("more")}) { T(t("rolling")+"  ·  "+t("four"),14,Gold) }
                        }
                        1 -> {
                            Row(horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                                Field(t("system"),num(r.volts)+"V "+r.phase+"Φ",Modifier.weight(1f)) { open("system") }
                                Field(t("load"),num(r.load)+"A",Modifier.weight(1f)) { open("load") }
                            }
                            Row(horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                                Field(t("feet"),num(r.feet)+" ft",Modifier.weight(1f)) { open("feet") }
                                Field(t("wire"),r.conductor,Modifier.weight(1f)) { open("wire") }
                            }
                            Box(Modifier.fillMaxWidth().card().clickable { open("target") }) {
                                Dial(r)
                                Column(Modifier.align(Alignment.Center).padding(top=32.dp),horizontalAlignment=Alignment.CenterHorizontally) {
                                    T("VD  ·  "+fmt(r.drop)+" V",12,Hint)
                                    T(fmt(r.percent)+"%",if(r.percent<10)46 else 30)
                                    Row(verticalAlignment=Alignment.CenterVertically) {
                                        T("NEC "+r.target+"%   ",14,Hint)
                                        val ok=r.percent<=r.target
                                        Badge(ok,t(if(ok)"pass" else "high"))
                                    }
                                }
                                PicAtCorner()
                            }
                            Column(Modifier.fillMaxWidth().card().clickable { open("count",true) }.padding(16.dp),Arrangement.spacedBy(10.dp)) {
                                Row(verticalAlignment=Alignment.CenterVertically) {
                                    Pic(R.drawable.ic_link,Gold)
                                    T(" "+t("fill"),20,m=Modifier.weight(1f))
                                    T("NEC Ch. 9",12,Hint)
                                }
                                Row(verticalAlignment=Alignment.CenterVertically) {
                                    Cable(r.metal)
                                    Column(Modifier.weight(1f).padding(start=12.dp)) {
                                        T("${r.count}× "+wireLabel(r.wire)+" THHN",16)
                                        T(r.conduit,14,Hint)
                                    }
                                    Pic(if(pro)R.drawable.ic_chevron else R.drawable.ic_lock)
                                }
                                if(pro) {
                                    Row(verticalAlignment=Alignment.CenterVertically) {
                                        T(fmt(r.fill,1)+"%  ",25)
                                        Badge(r.fits,if(r.fits)"OK" else t("high"))
                                        Spacer(Modifier.weight(1f))
                                        T("${r.limit}% "+t("max_label"),13,Hint)
                                    }
                                    Box(Modifier.fillMaxWidth().height(9.dp).clip(RoundedCornerShape(9.dp)).background(Edge)) {
                                        Box(Modifier.fillMaxHeight().fillMaxWidth((r.fill/r.limit).toFloat().coerceIn(0f,1f)).background(if(r.fits) Green else Bad))
                                    }
                                } else T("VoltRun Pro  ›",14,Gold)
                            }
                            Action(t("add"),R.drawable.ic_plus) { add() }
                            T(t("min_area")+" · "+fmt(kotlin.math.ceil(r.minCM(r.target)),0)+" cmil",14,Hint)
                            Power { open(it,it=="power") }
                        }
                        2 -> {
                            Choices(listOf(t("cu"),t("al")),r.metal) {
                                run=r.copy(metal=it,wire=maxOf(it,r.wire))
                            }
                            Column(Modifier.card()) {
                                Row(Modifier.fillMaxWidth().background(Color(0xFF202C3B)).padding(vertical=13.dp)) {
                                    (listOf("AWG/kcmil")+temps).forEach { T(it,14,Hint,Modifier.weight(1f),center=true) }
                                }
                                LazyColumn(Modifier.height(390.dp)) {
                                    items(gauges.size) { i ->
                                        val active=i==r.wire
                                        Row(Modifier.fillMaxWidth().heightIn(min=43.dp)
                                            .background(if(active) Amber.copy(alpha=.14f) else Panel),
                                            verticalAlignment=Alignment.CenterVertically) {
                                            T((if(i<13)"#" else "")+gauges[i],15,if(active) Gold else Ink,Modifier.weight(1f),center=true)
                                            for(j in 0..2) {
                                                val a=amps[i][r.metal*3+j]
                                                val cell=active && j==r.col
                                                T(if(a==0)"—" else "${a}A",15,if(cell) Navy else if(active) Gold else Ink,
                                                    Modifier.weight(1f).padding(4.dp).clip(RoundedCornerShape(7.dp))
                                                        .background(if(cell) Amber else Color.Transparent)
                                                        .clickable(enabled=a>0) { run=r.copy(wire=i,col=j) }.padding(vertical=7.dp),
                                                    bold=active,center=true)
                                            }
                                        }
                                        HorizontalDivider(color=Edge)
                                    }
                                }
                            }
                            Row {
                                T("● ",12,Green)
                                T(t("table_note"),12,Hint,Modifier.weight(1f))
                                T("14 AWG – 500 kcmil",12,Hint)
                            }
                            Action(t("share"),R.drawable.ic_share) {
                                if(!pro) go(4) else export(t("current"),r)
                            }
                            T(t("derate")+"  ·  "+r.conductor+"  "+temps[r.col],18)
                            if(pro) {
                                Field(t("ambient"),"${r.ambient} °C") { open("ambient") }
                                Field(t("ccc"),r.ccc.toString()) { open("ccc") }
                                T(adjustment(r),20,Gold)
                            } else TextButton(onClick={go(4)}) { T("VoltRun Pro  ›",16,Gold) }
                            Action(t("add"),R.drawable.ic_plus) { add() }
                        }
                        3 -> {
                            T(if(pro)t("unlimited") else t("free_limit")+"  ·  ${rows.size}/3",14,Hint)
                            Action(t("add"),R.drawable.ic_plus) { add() }
                            rows.forEachIndexed { i,item ->
                                Column(Modifier.fillMaxWidth().card().padding(16.dp),Arrangement.spacedBy(8.dp)) {
                                    T(item.name,19)
                                    T(item.run.conduit+"  ·  "+item.run.conductor+"  ·  "+num(item.run.feet)+" ft",14,Hint)
                                    T(t(modes[item.run.mode])+"   /   VD "+fmt(item.run.percent)+"%",15,Gold)
                                    Row(verticalAlignment=Alignment.CenterVertically) {
                                        TextButton(onClick={
                                            if(!pro && item.run.advanced) go(4) else { run=item.run; go(0) }
                                        }) { T(t("open_run"),14,Gold) }
                                        IconButton(onClick={if(pro) export(item.name,item.run) else go(4)}) { Pic(R.drawable.ic_share,Gold,21,t("share")) }
                                        Spacer(Modifier.weight(1f))
                                        TextButton(onClick={selected=i;open("delete_run")}) { T(t("delete_run"),14,Bad) }
                                    }
                                }
                            }
                        }
                    }
                    T(t("warning_note"),12,Hint,bold=false)
                }
            }
        }
        Row(Modifier.fillMaxWidth().background(Color(0xFF111A24)).padding(bottom=8.dp)) {
            tabs.forEachIndexed { i,key ->
                val color=if(tab==i) Gold else Hint
                Column(Modifier.weight(1f).clickable { go(i) },horizontalAlignment=Alignment.CenterHorizontally) {
                    Box(Modifier.width(44.dp).height(3.dp).background(if(tab==i) Amber else Color.Transparent))
                    Spacer(Modifier.height(12.dp))
                    Pic(icons[i],color,24)
                    Spacer(Modifier.height(6.dp))
                    T(t(key),11,color,center=true)
                }
            }
        }
    }
    if(page.isNotEmpty()) key(page) {
        Editor(page,selected,{ page="" },{ go(4) },{go(3)})
    }
}

fun num(x:Double)=x.toBigDecimal().stripTrailingZeros().toPlainString()
fun adjustment(r:Run)=if(r.factor(r.col)==0.0) "—" else
    "${r.base(r.col)} A × ${fmt(r.factor(r.col))} × ${fmt(r.bundle)} = ${fmt(r.adjusted(r.col))} A"

@Composable fun BoxScope.PicAtCorner() {
    Box(Modifier.align(Alignment.TopEnd).padding(16.dp)) { Pic(R.drawable.ic_info,Hint,18) }
}
@Composable fun Cable(metal:Int) {
    Canvas(Modifier.size(52.dp)) {
        val a=size.width/52
        drawCircle(Brush.linearGradient(listOf(Ink,Hint,Edge,Ink)))
        drawCircle(Navy,21*a)
        listOf(26 to 16,17 to 31,35 to 31).forEachIndexed { i,(x,y) ->
            val p=androidx.compose.ui.geometry.Offset(x*a,y*a)
            drawCircle(listOf(Hint,Ink,Color(0xFF228951))[i],9*a,p)
            drawCircle(Navy,6.8f*a,p)
            drawCircle(if(metal==0) Gold else Hint,5.5f*a,p)
        }
    }
}
@Composable fun Store.Power(go:(String)->Unit) {
    val r=run
    Column(Modifier.fillMaxWidth().card().padding(16.dp),Arrangement.spacedBy(10.dp)) {
        T(t("ohm")+"  ·  DC",18)
        T("R = V / I  ·  "+fmt(r.volts/r.load)+" Ω     VI = "+fmt(r.volts*r.load)+" W",14,Hint)
        HorizontalDivider(color=Edge)
        T(t("power"),18,Gold)
        if(pro) {
            T(num(r.volts)+" V   ·   "+num(r.load)+" A   ·   3Φ",14,Hint)
            Row(horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                Field(t("pf"),num(r.pf),Modifier.weight(1f)) { go("pf") }
                Field(t("eff"),num(r.eff),Modifier.weight(1f)) { go("eff") }
            }
            Field(t("hp"),num(r.hp)+" hp") { go("hp") }
            T(t("estimate")+"  ·  "+fmt(r.kw)+" kW  ·  FLA "+fmt(r.fla)+" A",16,Gold)
        } else TextButton(onClick={go("power")}) { T("VoltRun Pro  ›",14,Gold) }
    }
}

@Composable fun Store.ProPage(close:()->Unit) {
    Column(Modifier.fillMaxWidth(),Arrangement.spacedBy(16.dp),Alignment.CenterHorizontally) {
        Box(Modifier.fillMaxWidth(),contentAlignment=Alignment.Center) {
            HeroLines()
            Image(painterResource(R.drawable.hero),null,Modifier.size(196.dp).clip(RoundedCornerShape(24.dp)))
            IconButton(onClick=close,modifier=Modifier.align(Alignment.TopEnd)) { Pic(R.drawable.ic_close,Ink,20,t("close_btn")) }
        }
        Row { T("VoltRun ",40,italic=true); T("Pro",40,Gold,italic=true) }
        T(t("forever"),16,Hint)
        HorizontalDivider(color=Edge)
        val features=listOf(R.drawable.ic_layers to t("unlimited"),R.drawable.ic_bend to (t("saddle")+" · "+t("four")+" · "+t("rolling")),
            R.drawable.ic_fill to ("NEC Ch. 9 · "+t("fill")+" · "+t("derate")),R.drawable.ic_bolt to t("power"),
            R.drawable.ic_share to t("share"),R.drawable.ic_shield to t("zero"))
        features.forEach { (icon,label) ->
            Row(Modifier.fillMaxWidth().padding(vertical=3.dp),verticalAlignment=Alignment.CenterVertically) {
                Pic(icon,Gold)
                T(label,15,m=Modifier.padding(start=14.dp))
            }
        }
        HorizontalDivider(color=Edge)
        if(!pro) {
            T(product?.oneTimePurchaseOfferDetails?.formattedPrice ?: "$19.99",42)
            T(t("once"),14,Hint)
            Action(if(busy)"…" else t("unlock"),R.drawable.ic_lock) { buy() }
        } else Badge(true,t("forever"))
        Row {
            TextButton(onClick={connect(true)},modifier=Modifier.weight(1f)) { T(t("restore"),13,Hint,center=true) }
            TextButton(onClick={privacy()},modifier=Modifier.weight(1f)) { T(t("privacy"),13,Hint,center=true) }
        }
    }
}
@Composable fun HeroLines() {
    Canvas(Modifier.fillMaxWidth().height(190.dp)) {
        val w=size.width
        val h=size.height
        for(i in -2..2) for(dir in listOf(1,-1)) {
            fun point(x:Float,y:Float)=androidx.compose.ui.geometry.Offset(w*(.5f+dir*x),h*(.5f+dir*y))
            drawLine(Amber,point(.5f,i*.09f),point(.35f,i*.09f),2f)
            drawLine(Amber,point(.35f,i*.09f),point(.26f,i*.15f),2f)
            drawLine(Amber,point(.26f,i*.15f),point(.05f,i*.15f),2f)
        }
    }
}
@Composable fun Store.Editor(page:String,index:Int,close:()->Unit,pay:()->Unit,saved:()->Unit) {
    var draft by remember { mutableStateOf(run) }
    val field=if(page=="system") "volts" else page
    val number=when(field) {
        "count" -> num(draft.count.toDouble())
        "ambient" -> num(draft.ambient.toDouble())
        "ccc" -> num(draft.ccc.toDouble())
        "height" -> num(draft.height.toDouble())
        "deduct" -> num(draft.deduct.toDouble())
        "radius" -> num(draft.radius.toDouble())
        "roll" -> num(draft.roll.toDouble())
        "width" -> num(draft.width.toDouble())
        "volts" -> num(draft.volts.toDouble())
        "load" -> num(draft.load.toDouble())
        "feet" -> num(draft.feet.toDouble())
        "pf" -> num(draft.pf.toDouble())
        "eff" -> num(draft.eff.toDouble())
        "hp" -> num(draft.hp.toDouble())
        else -> ""
    }
    var raw by remember { mutableStateOf(if(page=="name") t("job")+" "+(rows.size+1) else number) }
    val unit=when(field) {
        "height","roll","radius","width","deduct" -> " (in)"
        "volts" -> " (V)"
        "load" -> " (A)"
        "hp" -> " (hp)"
        "feet" -> " (ft)"
        "ambient" -> " (°C)"
        else -> ""
    }
    val range=when(field) {
        "ccc","count" -> "1 – 999"
        "ambient" -> "−50 – 85"
        "pf","eff" -> "0.01 – 1"
        else -> "0.001 – 1000000"
    }
    val d=raw.trim().replace(',','.').toDoubleOrNull()
    val candidate=if(d==null || (field in listOf("count","ccc","ambient") && d.toInt().toDouble()!=d)) null else when(field) {
        "count" -> draft.copy(count=d.toInt())
        "ambient" -> draft.copy(ambient=d.toInt())
        "ccc" -> draft.copy(ccc=d.toInt())
        "height" -> draft.copy(height=d)
        "deduct" -> draft.copy(deduct=d)
        "radius" -> draft.copy(radius=d)
        "roll" -> draft.copy(roll=d)
        "width" -> draft.copy(width=d)
        "volts" -> draft.copy(volts=d)
        "load" -> draft.copy(load=d)
        "feet" -> draft.copy(feet=d)
        "pf" -> draft.copy(pf=d)
        "eff" -> draft.copy(eff=d)
        "hp" -> draft.copy(hp=d)
        else -> null
    }
    val heading=when(page) {
        "target" -> "drop"
        "blueprint" -> "title"
        "warning_note" -> "ampacity"
        else -> page
    }
    AlertDialog(onDismissRequest=close,containerColor=Panel,
        title={T(t(heading)+unit,21)},text={
            Column(Modifier.verticalScroll(rememberScrollState()),Arrangement.spacedBy(12.dp)) {
                when(page) {
                    "settings" -> {
                        var menu by remember { mutableStateOf(false) }
                        Field(t("language"),languageNames[languages.indexOf(lang)]) { menu=true }
                        DropdownMenu(expanded=menu,onDismissRequest={menu=false}) {
                            languageNames.forEachIndexed { i,name ->
                                DropdownMenuItem(text={T(name)},onClick={settings(languages[i]);menu=false})
                            }
                        }
                        TextButton(onClick={privacy()}) { T(t("privacy"),16,Gold) }
                        TextButton(onClick={openLink("https://256btc.com/support/")}) { T(t("support"),16,Gold) }
                        T("VoltRun 1.0.0",14,Hint)
                    }
                    "warning_note" -> T("NEC 310.16 · 310.15(B)(1) · 310.15(C)(1)\n30°C · ≤ 3\n\n"+t("warning_note"))
                    "blueprint" -> Blueprint(run,t("mark"))
                    "delete_run" -> T(rows[index].name)
                    "more" -> {
                        listOf(3,4).forEach { i ->
                            TextButton(onClick={if(pro){run=run.copy(mode=i);close()} else pay()}) {
                                T(t(modes[i])+(if(pro)"" else " · Pro"),16,Gold)
                            }
                        }
                        T(t("warning_note"),14,Hint)
                    }
                    "target" -> {
                        Choices(listOf(t("branch")+" 3%",t("total")+" 5%"),if(draft.target==3)0 else 1) { draft=draft.copy(target=3+2*it) }
                        T(t("warning_note"),14,Hint)
                    }
                    "wire" -> {
                        Choices(listOf(t("cu"),t("al")),draft.metal) { draft=draft.copy(metal=it,wire=maxOf(it,draft.wire)) }
                        for(i in draft.metal..gauges.lastIndex) {
                            TextButton(onClick={run=draft.copy(wire=i);close()}) { T(wireLabel(i),16,if(i==draft.wire)Gold else Ink) }
                        }
                    }
                    "angle" -> angles.forEach { a ->
                        TextButton(onClick={run=run.copy(angle=a);close()}) { T(num(a)+"°",16,if(a==run.angle)Gold else Ink) }
                    }
                    "system" -> Choices(listOf("1Φ","3Φ"),if(draft.phase==1)0 else 1) { draft=draft.copy(phase=1+2*it) }
                }
                if(page=="conduit" || page=="count") {
                    Choices(races.take(3),draft.race) { draft=draft.copy(race=it) }
                    Choices(races.drop(3),draft.race-3) { draft=draft.copy(race=it+3) }
                    for(j in listOf(0,3)) Choices(sizes.subList(j,j+3),draft.size-j) { draft=draft.copy(size=j+it) }
                }
                if(number.isNotEmpty() || page=="name") {
                    OutlinedTextField(value=raw,onValueChange={if(it.length<=48)raw=it},singleLine=true,
                        keyboardOptions=KeyboardOptions(keyboardType=if(page=="name" || page=="ambient") KeyboardType.Text else KeyboardType.Decimal))
                    if(page!="name") T(range,14,if(candidate?.valid==true)Hint else Bad)
                }
            }
        },dismissButton={TextButton(onClick=close) { T(t("close_btn"),15,Hint) }},
        confirmButton={
            if(page in listOf("delete_run","name","target","conduit") || number.isNotEmpty()) {
                TextButton(onClick={
                    when(page) {
                        "delete_run" -> if(write(rows.filterIndexed { i,_ -> i!=index })) close()
                        "name" -> when {
                            raw.isBlank() -> notifyUser("invalid")
                            !pro && (rows.size>=3 || run.advanced) -> pay()
                            write(listOf(SheetRecord(raw.trim(),run))+rows) -> saved()
                        }
                        else -> {
                            val next=if(number.isEmpty())draft else candidate
                            if(next==null || !next.valid) notifyUser("invalid")
                            else if(!pro && (next.advanced || page=="count")) pay()
                            else {run=next;close()}
                        }
                    }
                }) { T(t(when(page){"delete_run"->page;"name"->"save";else->"apply"}),16,Gold) }
            }
        })
}
