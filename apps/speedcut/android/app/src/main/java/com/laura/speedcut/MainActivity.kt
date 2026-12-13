package com.laura.speedcut

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.text.style.*
import androidx.compose.ui.unit.*
import kotlin.math.*
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge

class MainActivity: ComponentActivity() {
    private lateinit var store:Store
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        store=Store(this)
        setContent {
            MaterialTheme(colorScheme=darkColorScheme(primary=cyan,background=base,surface=panel)) {
                App(store)
            }
        }
    }
    override fun onResume() { super.onResume(); store.connect() }
    override fun onPause() { store.persist(); super.onPause() }
    override fun onDestroy() { store.close(); super.onDestroy() }
}
class Navigation {
    var tab by mutableIntStateOf(0)
    var sheet by mutableStateOf("")
    var edit by mutableIntStateOf(-1)
    var thread by mutableIntStateOf(0)
    var form by mutableStateOf(false)
    var pct by mutableIntStateOf(75)
    var revision by mutableIntStateOf(0)
    fun go(i:Int) { sheet=""; tab=i; revision++ }
    fun open(s:String,index:Int = -1) { edit=index; sheet=s }
}
@OptIn(ExperimentalMaterial3Api::class)
@Composable fun App(store:Store) = with(store) {
    val nav=rememberSaveable(saver=androidx.compose.runtime.saveable.listSaver<Navigation,Int>(
        save={ listOf(it.tab,it.thread,if(it.form) 1 else 0,it.pct) },
        restore={ fields -> Navigation().apply {
            tab=fields[0]; thread=fields[1]; form=fields[2]==1; pct=fields[3]
        } }
    )) { Navigation() }
    val names=listOf("speeds","threads","setups","Pro")
    val icons=listOf(R.drawable.sc_gauge,R.drawable.sc_thread,R.drawable.sc_cards,R.drawable.sc_crown)
    BackHandler(nav.tab!=0 && nav.sheet.isEmpty()) { nav.go(0) }
    LaunchedEffect(pro) {
        if(!pro) {
            if(cut.mode==2) { cut=Cut().units(cut.metric); nav.revision++ }
            if(cut.thin) cut=cut.copy(thin=false)
            if(nav.thread>=15) nav.thread=0
            if(active>=2) active=0
            nav.sheet=""
        }
    }
    Column(Modifier.fillMaxSize().background(base).safeDrawingPadding().imePadding(),horizontalAlignment=Alignment.CenterHorizontally) {
        key(nav.tab) {
            Column(Modifier.weight(1f).widthIn(max=620.dp).fillMaxWidth().verticalScroll(rememberScrollState())
                .padding(horizontal=18.dp,vertical=6.dp),verticalArrangement=Arrangement.spacedBy(14.dp)) {
                when(nav.tab) {
                    0 -> Speeds(nav)
                    1 -> Threads(nav)
                    2 -> Setups(nav)
                    else -> Pro(nav)
                }
                Spacer(Modifier.height(2.dp))
            }
        }
        if(nav.tab!=3) Row(Modifier.fillMaxWidth().background(Color(0xFF151B23))) {
            names.forEachIndexed { i,k ->
                val activeTab=nav.tab==i
                val color=if(activeTab) cyan else Color(0xFF92A1B4)
                Column(Modifier.weight(1f).clickable { nav.go(i) }.semantics { selected=activeTab },
                    horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(5.dp)) {
                    Spacer(Modifier.width(44.dp).height(2.dp).background(if(activeTab) cyan else Color.Transparent))
                    Glyph(icons[i],if(i==3) gold else color,24)
                    Txt(t(k),12,color,align=TextAlign.Center)
                    Spacer(Modifier.height(3.dp))
                }
            }
        }
    }
    if(nav.sheet.isNotEmpty()) key(nav.sheet) {
        ModalBottomSheet(onDismissRequest={ nav.sheet="" },sheetState=rememberModalBottomSheetState(skipPartiallyExpanded=true),
            containerColor=Color(0xFF18212B)) {
            Column(Modifier.fillMaxWidth().imePadding().verticalScroll(rememberScrollState())
                .padding(horizontal=20.dp,vertical=12.dp),verticalArrangement=Arrangement.spacedBy(10.dp)) {
                Header(t(nav.sheet),R.drawable.sc_x,t("close")) { nav.sheet="" }
                DialogBody(nav)
                Spacer(Modifier.height(16.dp))
            }
        }
    }
    Unit
}

fun Store.label(i:Int)= when {
    i==0 -> if(cut.metric) "Vc (m/min)" else "SFM"
    i==1 && cut.mode==2 -> t("perrev")
    i==2 && cut.mode==2 -> t("stock")
    else -> t(keys[i])
}
fun Store.toolName(c:Cut):String {
    val p=c.preset(c.tool)
    return if(c.mode==2 || (abs(p.d-c.d)<1e-7 && p.z==c.z)) t(tools[c.tool])
        else "Ø ${raw(c.d)} ${c.unit} · ${raw(c.z)}Z · ${t(operations[c.mode])}"
}
fun artFor(i:Int)=if(i==2 || i==3) R.drawable.sc_bit else R.drawable.sc_mill
@Composable fun Store.Speeds(nav:Navigation) {
    Header(t("speedtitle"),R.drawable.sc_gear,t("settings")) { nav.open("settings") }
    Choice(operations.map { t(it) },cut.mode) {
        if(it==2 && !pro) nav.go(3)
        else if(it!=cut.mode) { cut=cut.preset(listOf(0,2,4)[it]); nav.revision++ }
    }
    Column(Modifier.box()) {
        Option(t(materials[cut.material]),R.drawable.sc_block) { nav.open("material") }
        Rule()
        Option(toolName(cut),artFor(cut.tool)) { nav.open("tool") }
    }
    val result=if(cut.valid) cut.solve(machine,pro) else null
    if(result!=null) Readout(nav,result)
    else Txt(t("invalid"),15,gold,Modifier.fillMaxWidth().box().padding(18.dp))
    Row(verticalAlignment=Alignment.CenterVertically) {
        Txt(t("parameters"),18,m=Modifier.weight(1f))
        Choice(listOf("in","mm"),if(cut.metric) 1 else 0,mini=true) { cut=cut.units(it==1); nav.revision++ }
    }
    key(nav.revision) {
        Column(verticalArrangement=Arrangement.spacedBy(10.dp)) {
            cut.fields.chunked(if(cut.mode==0) 3 else 2).forEach { row ->
                Row(horizontalArrangement=Arrangement.spacedBy(10.dp)) {
                    row.forEach { i ->
                        var input by remember { mutableStateOf(raw(cut.values[i])) }
                        Entry(label(i),input,Modifier.weight(1f)) {
                            input=it
                            cut=cut.edit(i,it.decimal() ?: 0.0)
                        }
                    }
                }
            }
        }
    }
    Row(Modifier.fillMaxWidth().box().heightIn(min=62.dp).padding(horizontal=14.dp),
        verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)) {
        Txt(t(listOf("thinning","perrev","css")[cut.mode]),15,m=Modifier.weight(1f))
        val value=when(cut.mode) {
            0 -> "RCTF "+(result?.let { num(it.factor,2)+"×" } ?: "—")
            1 -> if(result!=null) num(cut.chip*cut.z*result.scale,4)+" "+cut.unit else "—"
            else -> "CSS"
        }
        Txt(value,13,gold,mono=true)
        if(cut.mode==0) Switch(cut.thin,{ if(pro) cut=cut.copy(thin=it) else nav.go(3) },
            Modifier.semantics { contentDescription=t("thinning") },
            colors=SwitchDefaults.colors(checkedTrackColor=blue,uncheckedTrackColor=Color(0xFF475463),uncheckedThumbColor=white))
    }
    Option(machine.name,detail="${num(machine.rpm)} RPM · ${raw(machine.hp)} HP") { nav.go(2) }
    Action(t("savetool"),R.drawable.sc_plus,cut.valid) {
        if(!pro && cards.size>=2) nav.go(3) else { cards=cards+cut; persist(); nav.go(2) }
    }
    Option(t("circle"),color=cyan) { if(pro) nav.open("circle") else nav.go(3) }
    Txt(t("note"),13,muted,bold=false)
}
@Composable fun Store.Readout(nav:Navigation,r:ResultCut) {
    val shape=RoundedCornerShape(17.dp)
    val divider=Color(0xFF285065)
    val metric=cut.metric
    Column(Modifier.fillMaxWidth().clip(shape).background(Brush.linearGradient(listOf(Color(0xFF112938),Color(0xFF13222F),Color(0xFF102634))))
        .border(1.dp,Color(0xFF205776),shape)) {
        Canvas(Modifier.fillMaxWidth().height(6.dp)) {
            var x=0f
            while(x<size.width) { drawLine(Color(0x992683AC),Offset(x,0f),Offset(x,size.height),1.dp.toPx()); x+=9.dp.toPx() }
        }
        Row(Modifier.padding(vertical=16.dp),verticalAlignment=Alignment.CenterVertically) {
            repeat(2) { i ->
                if(i==1) VerticalDivider(Modifier.height(78.dp),color=divider)
                val value=if(i==0) num(r.rpm) else num(r.feed,if(metric) 0 else 1)
                Column(Modifier.weight(1f).clickable { nav.open(if(i==0) "rpm" else "feed") }.padding(start=16.dp,end=5.dp)) {
                    Row(horizontalArrangement=Arrangement.spacedBy(7.dp),verticalAlignment=Alignment.CenterVertically) {
                        Glyph(if(i==0) R.drawable.sc_rpm else R.drawable.sc_feed,cyan,18)
                        Txt(if(i==0) "RPM" else if(metric) "mm/min" else "IPM",14,cyan)
                    }
                    BoxWithConstraints(Modifier.fillMaxWidth()) {
                        val scale=androidx.compose.ui.platform.LocalDensity.current.fontScale
                        val fs=min(52,(maxWidth.value/(max(5,value.length)*.57*scale)).toInt().coerceAtLeast(8))
                        Txt(value,fs,mono=true,lines=1)
                    }
                }
            }
        }
        HorizontalDivider(color=divider)
        Row(Modifier.padding(vertical=14.dp).height(IntrinsicSize.Min)) {
            repeat(2) { i ->
                if(i==1) VerticalDivider(color=divider)
                Column(Modifier.weight(1f).padding(start=16.dp,end=4.dp)) {
                    Txt(if(i==0) "MRR" else t("spindle"),13,muted)
                    Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(4.dp)) {
                        Txt(num(if(i==0) r.mrr else r.displayPower,2),19,mono=true)
                        Txt(if(i==0) (if(metric) "cm³/min" else "in³/min") else if(metric) "kW" else "HP",12)
                        if(i==1 && !r.rpmLimited && !r.powerLimited) Badge("OK")
                    }
                }
            }
        }
        if(r.rpmLimited || r.powerLimited) {
            val warning=(if(r.rpmLimited) "RPM ↑  " else "")+(if(r.powerLimited) "HP ↑  " else "")
            Txt(warning+machine.name+" · "+t(if(r.powerLimited && !pro) "exceeded" else "limited"),13,gold,
                Modifier.padding(start=16.dp,end=12.dp,bottom=12.dp))
        }
    }
}
