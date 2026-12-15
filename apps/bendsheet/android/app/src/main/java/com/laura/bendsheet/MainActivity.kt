package com.laura.bendsheet

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.compose.BackHandler
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString

val ink=Color(0xff11151a)
val panel=Color(0xff1b222a)
val cyan=Color(0xff28d7ef)
val orange=Color(0xfffb831e)
val muted=Color(0xffa4b0bf)
val line=Color(0xff303d49)
val snow=Color(0xfff8fafc)
val inter=FontFamily(Font(R.font.inter500,FontWeight.Medium),Font(R.font.inter700,FontWeight.Bold))
val tabs=listOf("bend","calibrate","jobs","pro")
class MainActivity:ComponentActivity() {
    private lateinit var s:Store
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        s=Store(this)
        savedInstanceState?.let { s.restoreDraft(it) }
        setContent {
            MaterialTheme(colorScheme=darkColorScheme(primary=cyan,surface=panel,background=ink)) {
                Bench(s)
            }
        }
    }
    override fun onSaveInstanceState(outState:Bundle) {
        super.onSaveInstanceState(outState)
        s.saveDraft(outState)
    }
    override fun onResume(){ super.onResume(); s.connect() }
    override fun onDestroy(){ s.close(); super.onDestroy() }
}

@Composable fun Label(text:String,size:Int=14,color:Color=snow,mono:Boolean=false,bold:Boolean=true) {
    Text(text,fontSize=size.sp,lineHeight=(size+4).sp,color=color,
        fontFamily=if(mono) FontFamily.Monospace else inter,
        fontWeight=if(bold) FontWeight.Bold else FontWeight.Medium)
}
@Composable fun Panel(tint:Color=panel,content:@Composable ColumnScope.()->Unit) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp))
        .background(Brush.linearGradient(listOf(lerp(tint,snow,0.025f),tint)))
        .border(1.dp,line,RoundedCornerShape(16.dp)).padding(15.dp),
        verticalArrangement=Arrangement.spacedBy(10.dp),content=content)
}
@Composable fun Across(content:@Composable RowScope.()->Unit) {
    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(10.dp),
        verticalAlignment=Alignment.CenterVertically,content=content)
}
@Composable fun Action(text:String,icon:ImageVector,primary:Boolean=true,click:()->Unit) {
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
        .background(if(primary) Brush.verticalGradient(listOf(Color(0xff20cbe3),Color(0xff06b6d4)))
            else Brush.verticalGradient(listOf(line,Color(0xff27333f))))
        .clickable(onClick=click).heightIn(min=49.dp).padding(10.dp),
        horizontalArrangement=Arrangement.spacedBy(9.dp,Alignment.CenterHorizontally),
        verticalAlignment=Alignment.CenterVertically) {
        Icon(icon,null,tint=if(primary) ink else snow,modifier=Modifier.size(20.dp))
        Label(text,16,if(primary) ink else snow)
    }
}
@Composable fun Choice(title:String,items:List<String>,select:(Int)->Unit) {
    var expanded by remember { mutableStateOf(false) }
    Box {
        Row(Modifier.clip(RoundedCornerShape(9.dp)).background(ink).clickable { expanded=true }.padding(10.dp),
            verticalAlignment=Alignment.CenterVertically) {
            Box(Modifier.weight(1f,false)){ Label(title) }
            Icon(Icons.Outlined.ExpandMore,null,tint=cyan)
        }
        DropdownMenu(expanded=expanded,onDismissRequest={expanded=false}) {
            items.forEachIndexed { i,item -> DropdownMenuItem(text={ Label(item) },onClick={ expanded=false; select(i) }) }
        }
    }
}
@Composable fun Editor(s:Store,label:String,initial:String,number:Boolean=false,
    valid:(String)->Boolean={it.isNotBlank()},dismiss:()->Unit,commit:(String)->Unit) {
    var text by remember { mutableStateOf(initial) }
    val input=text.trim()
    AlertDialog(onDismissRequest=dismiss,title={ Label(label,18) },text={
        OutlinedTextField(text,{ if(it.length<=64) text=it },singleLine=true,isError=!valid(input),
            supportingText={ if(number) Label("1.25   •   1-1/4   •   3/32",12,muted) })
    },confirmButton={ TextButton(enabled=valid(input),onClick={ dismiss(); commit(input) }){ Text(s.t("save")) } },
        dismissButton={ TextButton(onClick=dismiss){ Text(s.t("cancel")) } })
}
@Composable fun Field(s:Store,label:String,value:Double,unit:String=units(s.metric),
    range:ClosedFloatingPointRange<Double> = 0.000001..1e7,update:(Double)->Unit) {
    var expanded by remember { mutableStateOf(false) }
    val factor=if(unit=="in") 25.4 else 1.0
    Column(Modifier.fillMaxWidth().clickable { expanded=true },verticalArrangement=Arrangement.spacedBy(4.dp)){
        Label(label,13,muted)
        Row(Modifier.fillMaxWidth().background(ink,RoundedCornerShape(8.dp)).border(1.dp,line,RoundedCornerShape(8.dp))
            .padding(9.dp),verticalAlignment=Alignment.CenterVertically) {
            Box(Modifier.weight(1f)){ Label(fmt(value/factor,6),15,snow,true) }
            Label(unit,12,muted,true)
        }
    }
    if(expanded) Editor(s,"$label  $unit",fmt(value/factor,10),true,
        { parseValue(it,factor)?.let { v -> v in range }==true },{ expanded=false }) {
        if(it!=fmt(value/factor,10)) update(parseValue(it,factor)!!)
    }
}
@Composable fun PairRow(left:@Composable ()->Unit,right:@Composable ()->Unit) {
    Across { Box(Modifier.weight(1f)){ left() }; Box(Modifier.weight(1f)){ right() } }
}
fun Store.dim(x:Double)=fmt(x/scale(metric))
fun Store.stock(m:Int,t:Double):String {
    val ga=gauges.find { kotlin.math.abs(thickness(m,it)-t)<1e-8 }
    return (if(ga==null) dim(t)+" "+units(metric) else "$ga ga")+" · "+this.t(materials[m])
}
@Composable fun Bench(s:Store) {
    val icons=listOf(Icons.Outlined.ViewInAr,Icons.Outlined.Straighten,Icons.Outlined.FolderOpen,Icons.Outlined.WorkspacePremium)
    BackHandler(s.page!=0) { s.page=0 }
    Column(Modifier.fillMaxSize().background(ink).safeDrawingPadding(),horizontalAlignment=Alignment.CenterHorizontally) {
        Column(Modifier.weight(1f).widthIn(max=660.dp).fillMaxWidth().imePadding()) {
            if(s.page!=3) Row(Modifier.fillMaxWidth().padding(18.dp,12.dp),verticalAlignment=Alignment.CenterVertically) {
                Box(Modifier.weight(1f)){ Label(s.t(tabs[s.page]),28) }
                Row(Modifier.background(panel,RoundedCornerShape(10.dp)).padding(4.dp)){
                    listOf(false,true).forEach { metric ->
                        val active=s.metric==metric
                        Box(Modifier.background(if(active) cyan else panel,RoundedCornerShape(7.dp))
                            .clickable { s.settings(metricUnits=metric) }.padding(10.dp,9.dp)){
                            Label(if(metric) "mm" else "in (1/16″)",13,if(active) ink else muted,true)
                        }
                    }
                }
            }
            key(s.page) {
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp,6.dp),
                    verticalArrangement=Arrangement.spacedBy(12.dp)) {
                    when(s.page){ 0->BendScreen(s); 1->Calibration(s); 2->Jobs(s); else->Pro(s) }
                    Spacer(Modifier.height(8.dp))
                }
            }
        }
        HorizontalDivider(color=line)
        Row(Modifier.fillMaxWidth().background(Color(0xff161c22))){
            tabs.forEachIndexed { i,key ->
                val c=if(s.page==i) cyan else muted
                Column(Modifier.weight(1f).clickable { s.page=i }.padding(bottom=10.dp),
                    horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(6.dp)){
                    Box(Modifier.size(46.dp,2.dp).background(if(i==s.page) cyan else Color.Transparent))
                    Icon(icons[i],null,tint=c)
                    Label(s.t(key),11,c)
                }
            }
        }
    }
}
@Composable fun BendScreen(s:Store) {
    val p=s.part
    val g=p.pattern()
    var editing by remember { mutableStateOf(false) }
    var saving by remember { mutableStateOf(false) }
    Panel {
        Across {
            Metal(p,Modifier.size(58.dp,48.dp))
            Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(4.dp)) {
                Choice(s.t(profiles[p.profile]),profiles.mapIndexed { i,key -> s.t(key)+if(i!=0 && !s.pro) "  · Pro" else "" }) {
                    if(it==0 || s.pro) { s.part=p.preset(it); editing=true } else s.page=3
                }
                Label(s.stock(p.material,p.t),13,muted)
            }
            IconButton(onClick={editing=!editing}){ Icon(Icons.Outlined.Tune,s.t("edit"),tint=cyan) }
        }
        if(editing) Inputs(s,p)
    }
    if(g==null) { Panel { Label(s.t("invalid"),14,orange) }; return }
    val clipboard=LocalClipboardManager.current
    Panel(Color(0xff182932)){
        Across {
            Box(Modifier.weight(1f)){ Label(s.t("flat"),14,muted) }
            IconButton(onClick={ clipboard.setText(AnnotatedString(fmt(g.flat/scale(s.metric),8))) },modifier=Modifier.size(28.dp)){
                Icon(Icons.Outlined.ContentCopy,s.t("copy"),tint=muted,modifier=Modifier.size(17.dp))
            }
        }
        Across {
            Box(Modifier.weight(1f)){ Label(if(s.metric) fmt(g.flat,3)+" mm" else fraction(g.flat),31,cyan,true) }
            Label(if(s.metric) fraction(g.flat) else fmt(g.flat,3)+" mm",14,muted,true)
        }
        HorizontalDivider(color=line)
        Across {
            Label("Σ BD",13,muted)
            Box(Modifier.weight(1f)){ Label(s.dim(g.bends.sumOf { it.bd }),15,snow,true) }
            Label("K",13,muted); Label(fmt(p.k),15,snow,true)
        }
    }
    Diagram(s,p,g)
    Action(s.t("sheet"),Icons.Outlined.Save){ saving=true }
    if(saving) Editor(s,s.t("sheet"),s.title,dismiss={saving=false}){ s.save(it) }
    Panel {
        Label(s.t("stops")+" · "+units(s.metric),16)
        g.bends.forEachIndexed { i,b ->
            Label("B${i+1}   ${fmt(p.angles[i])}°   →   ${s.dim(g.lines[i])}",15,orange,true)
            Label("BA ${s.dim(b.ba)}   OSSB ${s.dim(b.ossb)}   BD ${s.dim(b.bd)}",12,muted,true)
        }
    }
}
@Composable fun Inputs(s:Store,p:Part) {
    fun reset(next:Part){ s.part=next.copy(press="",die=0.0) }
    MaterialChoice(s,p.material,p.t){ m,t -> reset(p.copy(material=m,t=t)) }
    PairRow({Field(s,s.t("thick"),p.t){ reset(p.copy(t=it)) }},
        {Field(s,s.t("radius"),p.r,range=0.0..1e7){ reset(p.copy(r=it)) }})
    PairRow({Field(s,s.t("width"),p.width){ s.part=p.copy(width=it) }},
        {Field(s,"K",p.k,"",0.0..1.0){ reset(p.copy(k=it)) }})
    if(s.library.cards.isNotEmpty()) Choice(p.press.ifEmpty { s.t("press") },s.library.cards.map {
        it.name+" · "+s.stock(it.material,it.t)+" · V"+fmt(it.die)+" · K "+fmt(it.k)
    }) { i -> s.premium { s.part=s.library.cards[i].applyTo(p) } }
    p.legs.forEachIndexed { i,v ->
        Across {
            Box(Modifier.weight(1f)) {
                Field(s,s.t("flange")+" ${i+1}",v){ x -> s.part=p.copy(legs=p.legs.toMutableList().apply { set(i,x) }) }
            }
            if(i<p.angles.size) {
                val a=p.angles[i]
                fun angle(x:Double) { s.premium { s.part=p.copy(angles=p.angles.toMutableList().apply { set(i,x) }) } }
                Box(Modifier.weight(1f)){
                    Field(s,s.t("angle")+" ${i+1}",kotlin.math.abs(a),"°",1.0..179.0){ angle(if(a<0) -it else it) }
                }
                TextButton(onClick={angle(-a)}) { Label(if(a>0) "↑" else "↓",22,orange) }
            }
        }
    }
    if(p.profile==4) Across {
        TextButton(onClick={ s.part=p.copy(legs=p.legs+50.8,angles=p.angles+90.0) }){ Label("+ "+s.t("bend"),14,cyan) }
        if(p.angles.size>1) TextButton(onClick={ s.part=p.copy(legs=p.legs.dropLast(1),angles=p.angles.dropLast(1)) }){ Label("− "+s.t("bend"),14,orange) }
    }
}
@Composable fun MaterialChoice(s:Store,m:Int,t:Double,change:(Int,Double)->Unit) {
    val gauge=gauges.find { kotlin.math.abs(thickness(m,it)-t)<1e-8 }
    PairRow({Choice(s.t(materials[m]),materials.map(s::t)){ change(it,thickness(it,gauge ?: 16)) }},
        {Choice(gauge?.let { "$it ga" } ?: s.t("manual"),gauges.map { "$it ga · "+s.dim(thickness(m,it)) }){ change(m,thickness(m,gauges[it])) }})
}
