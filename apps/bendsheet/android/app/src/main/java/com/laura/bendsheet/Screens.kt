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
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.drawscope.Stroke
import kotlin.math.*

@Composable fun Diagram(s:Store,p:Part,g:Pattern) {
    var large by remember { mutableStateOf(false) }
    Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Color(0xff151e27))
        .border(1.dp,line,RoundedCornerShape(16.dp)).clickable { large=!large }.padding(15.dp)) {
        Column(verticalArrangement=Arrangement.spacedBy(8.dp)) {
            Across {
                Box(Modifier.weight(1f)){ Label(s.t("pattern"),15) }
                Label("━ CUT",12,cyan,true); Label("┄ BEND",12,orange,true)
                Icon(Icons.Outlined.Fullscreen,null,tint=muted)
            }
            Box(Modifier.fillMaxWidth(),contentAlignment=Alignment.Center){
                Label(s.dim(g.flat)+" × "+s.dim(p.width)+" "+units(s.metric),13,snow,true)
            }
            Canvas(Modifier.fillMaxWidth().height(if(large) 230.dp else 94.dp)){
                val step=18.dp.toPx()
                for(i in 0..(size.width/step).toInt()) drawLine(line.copy(alpha=.5f),Offset(i*step,0f),Offset(i*step,size.height))
                for(i in 0..(size.height/step).toInt()) drawLine(line.copy(alpha=.5f),Offset(0f,i*step),Offset(size.width,i*step))
                val z=min((size.width-24.dp.toPx())/g.flat,(size.height-18.dp.toPx())/p.width)
                val extent=Size((g.flat*z).toFloat(),(p.width*z).toFloat())
                val a=center-Offset(extent.width/2,extent.height/2)
                drawRect(cyan.copy(alpha=.09f),a,extent)
                drawRect(cyan,a,extent,style=Stroke(2.dp.toPx()))
                for(x in listOf(a.x,a.x+extent.width)) {
                    drawCircle(snow,5.dp.toPx(),Offset(x,center.y),style=Stroke(1.dp.toPx()))
                    drawLine(snow,Offset(x-9.dp.toPx(),center.y),Offset(x+9.dp.toPx(),center.y))
                }
                for(stop in g.lines) {
                    val x=a.x+(stop*z).toFloat()
                    drawLine(orange,Offset(x,a.y-6.dp.toPx()),Offset(x,a.y+extent.height+6.dp.toPx()),
                        2.dp.toPx(),pathEffect=PathEffect.dashPathEffect(floatArrayOf(8.dp.toPx(),4.dp.toPx())))
                }
            }
            Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(20.dp)){
                g.lines.forEachIndexed { i,x -> Label("B${i+1}  ${s.dim(x)}",12,orange,true) }
            }
            HorizontalDivider(color=line)
            Across {
                Column(Modifier.weight(.35f)){ Label(s.t("fold")); Label("N = "+p.angles.size,12,orange,true) }
                Canvas(Modifier.weight(.65f).height(if(large) 170.dp else 70.dp)){
                    val pts=p.section(g)
                    val x=pts.minOf { it.x }; val y=pts.minOf { it.y }
                    val w=pts.maxOf { it.x }-x; val h=pts.maxOf { it.y }-y
                    val z=min((size.width-18.dp.toPx())/max(w,1e-8),(size.height-18.dp.toPx())/max(h,1e-8))
                    fun map(v:Point)=center+Offset(((v.x-x-w/2)*z).toFloat(),((y+h/2-v.y)*z).toFloat())
                    pts.zipWithNext().forEach { (a,b) ->
                        drawLine(if(b.arc) orange else cyan,map(a),map(b),6.dp.toPx(),StrokeCap.Round)
                        drawLine(snow.copy(alpha=.65f),map(a),map(b),1.dp.toPx())
                    }
                }
            }
        }
    }
}
@Composable fun Confirm(s:Store,name:String,dismiss:()->Unit,remove:()->Unit) {
    AlertDialog(onDismissRequest=dismiss,title={Label(s.t("delete")+" · "+name)},confirmButton={
        TextButton(onClick={ dismiss(); remove() }){ Label(s.t("delete"),14,orange) }
    },dismissButton={TextButton(onClick=dismiss){ Label(s.t("cancel")) }})
}
@Composable fun Calibration(s:Store) {
    val c=s.coupon
    val result=solve(c[0],c[2],c[3],c[1],c[4],c[5])
    var save by remember { mutableStateOf(false) }
    var chart by remember { mutableStateOf(false) }
    var remove by remember { mutableStateOf<Press?>(null) }
    fun edit(i:Int,v:Double){ s.coupon=c.toMutableList().apply { set(i,v) } }
    Panel {
        Across { Icon(Icons.Outlined.Architecture,null,tint=orange); Label(s.t("solver"),17) }
        MaterialChoice(s,s.metal,c[1]){ m,t -> s.metal=m; edit(1,t) }
        PairRow({Field(s,s.t("blank"),c[0]){edit(0,it)}},{Field(s,s.t("thick"),c[1]){edit(1,it)}})
        PairRow({Field(s,s.t("flange")+" A",c[2]){edit(2,it)}},{Field(s,s.t("flange")+" B",c[3]){edit(3,it)}})
        PairRow({Field(s,s.t("radius"),c[4],range=0.0..1e7){edit(4,it)}},
            {Field(s,s.t("angle"),c[5],"°",1.0..179.0){edit(5,it)}})
        HorizontalDivider(color=line)
        if(s.pro && result!=null) {
            PairRow({Field(s,"V",c[6],"mm"){edit(6,it)}},{Label("K "+fmt(result.k,5),22,cyan,true)})
            Label("BD "+s.dim(result.bd)+"   BA "+s.dim(result.ba)+" "+units(s.metric),14,muted,true)
            Action(s.t("save"),Icons.Outlined.Save){save=true}
        } else if(!s.pro) Action(s.t("unlock"),Icons.Outlined.Lock){s.page=3}
        else Label(s.t("invalid"),14,orange)
    }
    if(save && result!=null) Editor(s,s.t("machine"),"",dismiss={save=false}){
        val card=Press(it,s.metal,c[1],c[4],c[6],result.k)
        s.write(s.library.copy(cards=listOf(card)+s.library.cards.filterNot { old -> old==card }))
    }
    Label(s.t("press"),18)
    s.library.cards.forEach { card ->
        Panel {
            Across {
                Icon(Icons.Outlined.PrecisionManufacturing,null,tint=cyan)
                Column(Modifier.weight(1f).clickable { s.premium { s.part=card.applyTo(s.part); s.page=0 } }){
                    Label(card.name,16)
                    Label(s.stock(card.material,card.t),13,muted)
                    Label("V"+fmt(card.die)+" · R"+fmt(card.r)+" mm   K "+fmt(card.k),12,cyan,true)
                }
                IconButton(onClick={remove=card}){Icon(Icons.Outlined.DeleteOutline,s.t("delete"),tint=muted)}
            }
        }
    }
    remove?.let { card -> Confirm(s,card.name,{remove=null}){s.write(s.library.copy(cards=s.library.cards-card))} }
    Action(s.t("gauge"),Icons.Outlined.Straighten,false){ chart=!chart }
    if(chart) Panel {
        Choice(s.t(materials[s.metal]),materials.map(s::t)){s.metal=it;edit(1,thickness(it,16))}
        Label(s.t("guide"),13,muted)
        Label("ga     in       mm      R min ≈    V ≈ 8T",12,cyan,true)
        gauges.forEach { n ->
            val t=thickness(s.metal,n)
            Box(Modifier.fillMaxWidth().clickable { edit(1,t) }) {
                Label("${n.toString().padEnd(4)} ${fmt(t/25.4).padEnd(8)} ${fmt(t,3).padEnd(7)} ${fmt(minRadius(s.metal,t),2).padEnd(8)} ${fmt(8*t,2)}",12,snow,true)
            }
        }
    }
}
fun signed(x:Double)=(if(x>0) "+" else "")+fmt(x,6)
@Composable fun Jobs(s:Store) {
    var filter by remember { mutableStateOf("") }
    val j=s.project
    var index by remember(j) { mutableIntStateOf(j?.versions?.lastIndex ?: 0) }
    var deleting by remember { mutableStateOf(false) }
    if(j!=null) {
        val p=j.versions[index]
        Panel {
            Across {
                Column(Modifier.weight(1f)){ Label(j.name,18); Label(s.stock(p.material,p.t),13,muted) }
                Choice("Rev ${index+1}",j.versions.indices.map { "Rev ${it+1}" }){ index=it }
                IconButton(onClick={deleting=true}){Icon(Icons.Outlined.DeleteOutline,s.t("delete"),tint=muted)}
            }
            var blueprint by remember(j,index) { mutableStateOf(false) }
            Box(Modifier.fillMaxWidth().clickable { blueprint=!blueprint }) {
                if(blueprint) Diagram(s,p,p.pattern()!!)
                else Metal(p,Modifier.fillMaxWidth().height(168.dp))
                IconButton(onClick={blueprint=!blueprint},modifier=Modifier.align(Alignment.TopEnd)){
                    Icon(Icons.Outlined.ViewInAr,s.t("pattern"),tint=muted)
                }
            }
            Label(s.t("flat")+"  "+s.dim(p.pattern()!!.flat)+" "+units(s.metric)+"    K "+fmt(p.k),14,cyan,true)
            if(index>0) {
                val d=diff(j.versions[index-1],p)
                Label("Δ "+s.t("flat")+" "+signed(d.flat/scale(s.metric))+" "+units(s.metric)+"   Δ K "+signed(d.k),13,cyan,true)
                Label(d.lines.mapIndexed { i,v -> "Δ B${i+1} "+(v?.let { signed(it/scale(s.metric)) } ?: if(i<p.angles.size) "+" else "−") }.joinToString("   "),12,muted,true)
            }
            Action(s.t("dxf"),Icons.Outlined.FileUpload){s.premium { s.share(j,index,true) }}
            Action(s.t("pdf"),Icons.Outlined.PictureAsPdf,false){s.premium { s.share(j,index,false) }}
            Action(s.t("edit"),Icons.Outlined.Edit,false){
                if(s.pro || p.free){ s.title=j.name; s.part=p; s.page=0 } else s.page=3
            }
        }
        if(deleting) Confirm(s,j.name,{deleting=false}){
            if(s.write(s.library.copy(jobs=s.library.jobs-j)) && s.title==j.name) s.title=""
        }
    }
    Across {
        Box(Modifier.weight(1f)){ Label(s.t("saved"),18) }
        IconButton(onClick={ s.part=Part(); s.title=""; s.page=0 }){ Icon(Icons.Outlined.Add,s.t("newjob"),tint=cyan) }
    }
    if(j==null) Action(s.t("newjob"),Icons.Outlined.Add){s.page=0}
    else OutlinedTextField(filter,{filter=it},label={Text(s.t("search"))},singleLine=true,modifier=Modifier.fillMaxWidth())
    s.library.jobs.filter { it.name.contains(filter,true) }.forEach { job ->
        val latest=job.versions.last()
        Panel {
            Row(Modifier.fillMaxWidth().clickable { s.selected=job.name; index=job.versions.lastIndex },verticalAlignment=Alignment.CenterVertically){
                Metal(latest,Modifier.padding(end=10.dp).size(52.dp,44.dp))
                Column(Modifier.weight(1f)){ Label(job.name,16); Label(s.stock(latest.material,latest.t),13,muted) }
                Label("Rev "+job.versions.size,13,cyan,true)
                Icon(Icons.Outlined.ChevronRight,null,tint=muted)
            }
        }
    }
}
@Composable fun Pro(s:Store) {
    Column(Modifier.fillMaxWidth(),horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.spacedBy(12.dp)){
        Image(painterResource(R.drawable.brand),null,Modifier.size(110.dp).clip(RoundedCornerShape(26.dp)))
        Row { Label("BendSheet ",30); Label("Pro",30,cyan) }
        Label(s.t("once"),14,muted)
        Panel {
            listOf("features","basic","gauge","multi","solver","saved","dxf","pdf").forEachIndexed { i,key ->
                Across {
                    Box(Modifier.weight(1f)){ Label(s.t(key)) }
                    Label(when(i){0->s.t("free");1,2->"✓";5->"3";else->"—"},14,muted)
                    Box(Modifier.width(42.dp),contentAlignment=Alignment.Center){Label(if(i==0) "Pro" else if(i==5) "∞" else "✓",15,cyan)}
                }
                if(i!=7) HorizontalDivider(color=line)
            }
        }
        if(s.pro) Label(s.t("forever"),18,cyan)
        else Action(s.t("unlock")+" · "+(s.product?.oneTimePurchaseOfferDetails?.formattedPrice ?: "$19.99"),Icons.Outlined.LockOpen){s.buy()}
        TextButton(onClick={s.connect(true)}){ Label(s.t("restore"),15,cyan) }
        Choice("◎  "+languageNames[languages.indexOf(s.lang)],languageNames){s.settings(language=languages[it])}
        TextButton(onClick={s.privacy()}){ Label(s.t("privacy"),14,muted) }
    }
}
