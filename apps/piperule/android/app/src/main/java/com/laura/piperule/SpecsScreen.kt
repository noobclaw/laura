package com.laura.piperule

import android.app.Activity
import android.content.*
import android.net.Uri
import androidx.compose.runtime.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.*
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.platform.LocalContext
import com.laura.piperule.R.string as S
import kotlin.math.*

import com.laura.piperule.ImperialMathEngine as M

@Composable fun SpecsScreen(m:Model) {
    var metric by remember {mutableStateOf(false)}
    var cls by remember {mutableIntStateOf(150)}
    var p by remember {mutableStateOf(m.pipe)}
    var sch by remember {mutableIntStateOf(m.schedule)}
    val f=p.flanges.getValue(cls)
    val w=p.wall.getValue(sch)
    fun len(v:Double,fraction:Boolean=true)=when {
        metric -> (v*25.4).fixed(2)+" mm"
        fraction -> M.format(v,16,false)
        else -> v.fixed(3)+"″"
    }
    Line(66) {
        Label(m.t(S.pipe_specs),25)
        Box(Modifier.width(100.dp)) {Segments(listOf("in","mm"),if(metric)1 else 0) {metric=it==1}}
    }
    Row(horizontalArrangement=Arrangement.spacedBy(10.dp)) {
        Column(Modifier.weight(1f)) {
            Label(m.t(S.size)+" · NPS",12,dim)
            Choice(M.format(p.nps,16,false),m.pipes.map {M.format(it.nps,16,false)},Modifier.fillMaxWidth()) {
                val next=m.pipes[it]
                val s=if(sch in next.wall) sch else 10
                if(Access.canUse(m.store.pro,next.nps,s)) {p=next;sch=s} else m.paywall=true
            }
        }
        Column(Modifier.weight(1f)) {
            Label(m.t(S.schedule),12,dim)
            Choice("Sch $sch",p.wall.keys.map {"Sch $it"},Modifier.fillMaxWidth()) {
                val s=p.wall.keys.elementAt(it)
                if(Access.canUse(m.store.pro,p.nps,s)) sch=s else m.paywall=true
            }
        }
    }
    val titles=listOf(m.t(S.pipe),m.t(S.elbow),m.t(S.flange)+" $cls ⌄")
    val rows=listOf(
        listOf(m.t(S.outside) to len(p.od,false),m.t(S.inside) to len(p.od-2*w,false),m.t(S.wall) to len(w,false)),
        listOf("90° "+m.t(S.long_radius) to len(p.lr90),"45° "+m.t(S.long_radius) to len(p.lr45),"90° "+m.t(S.short_radius) to len(p.sr90)),
        listOf(m.t(S.outside) to len(f.od),m.t(S.circle) to len(f.boltCircle),m.t(S.bolts) to f.boltCount.toString()+" × "+len(f.boltDiameter))
    )
    repeat(3) { i ->
        Line(50) {
            Label(titles[i],18,fg,false,Modifier.weight(1f).clickable(enabled=i==2) {cls=450-cls})
            Label("ASME "+listOf("B36.10M","B16.9","B16.5")[i],11,dim,true)
        }
        Line(106) {
            Diagram(i,p,w,f)
            Column(Modifier.weight(1f)) {
                rows[i].forEach { (a,b) ->
                    Line(33) {Label(a,13,dim,false,Modifier.weight(1f));Label(b,15,fg,true)}
                }
            }
        }
        Rule()
    }
    Spacer(Modifier.height(14.dp))
    Action(m.t(S.apply_calc)+"   →") {
        m.pipe=p;m.schedule=sch;m.deduct=true
        if(m.mode !in 1..2)m.choose(1)
        m.tab=0
    }
}
