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

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import com.laura.piperule.ImperialMathEngine as M

@Composable fun CalcScreen(m:Model) {
    val r=m.read()
    Line(54) {
        Brand()
        Row {
            IconButton({m.tab=2},Modifier.semantics {contentDescription=m.t(S.cuts)}) {ToolIcon(5,fg)}
            IconButton({if(r!=null) shareText(m,r)}) {Icon(Icons.Default.Share,m.t(S.share),tint=fg)}
        }
    }
    Segments(modes.map(m::t),m.mode) {m.choose(it)}
    Spacer(Modifier.height(12.dp))
    if(m.mode==4) Segments(trades.map(m::t),m.trade) {m.choose(4,it)}
    Column(Modifier.clip(RoundedCornerShape(12.dp)).background(surface)) {
        Box {
            LiveBlueprintCanvas(m,r)
            if(m.mode==1 && r?.angle==45.0 && m.replace && m.op.isEmpty()) {
                Row(Modifier.fillMaxWidth().height(190.dp)) {
                    repeat(2) { i -> Box(Modifier.weight(1f).fillMaxHeight().clickable {m.select(i);m.replace=true;m.editing=true}) }
                }
            }
        }
        if(m.mode in 1..2) {
            Row(Modifier.fillMaxWidth().background(if(m.day) surface else Color(0xff141a21)),verticalAlignment=Alignment.CenterVertically) {
                Choice(m.spec,listOf(m.t(S.specs),"LR","SR","− 0″"),Modifier.weight(1f)) {
                    if(it==0)m.tab=1 else {m.deduct=it!=3;m.short=it==2}
                }
                Label(m.t(S.take)+"  "+(r?.geometry?.let { M.format(it.take,m.precision,false) }?:"—")+" × 2  ",13,dim)
            }
        }
        Rule()
        Row(Modifier.fillMaxWidth().height(68.dp).padding(start=12.dp),verticalAlignment=Alignment.CenterVertically) {
            Label(m.t(when {m.mode==3 -> S.depth;m.mode in 1..2 -> S.cut;else -> S.result }),13,accent)
            Column(Modifier.weight(1f),horizontalAlignment=Alignment.CenterHorizontally) {
                val s=r?.let {M.format(it.value,m.precision)}?:"—"
                Label(s,if(s.length>12) 19 else if(s.length>10) 26 else 31,accent,true)
                if(r!=null) Label(M.mm(r.value,m.precision).fixed()+" mm",13,blue,true)
            }
            IconButton({m.save()},Modifier.semantics {contentDescription=m.t(S.save)}) {ToolIcon(4,fg)}
        }
    }
    if(m.mode==1 && r?.angle==45.0 && m.replace && !m.editing && m.op.isEmpty()) Spacer(Modifier.height(12.dp))
    else Row(Modifier.fillMaxWidth().height(44.dp),verticalAlignment=Alignment.CenterVertically) {
        m.labels.forEachIndexed { i,id ->
            val value=(if(i==m.field) m.left+m.op else "")+m.values[i]
            Label(m.t(id)+" "+value+(if(id==S.angle)"°" else ""),13,if(i==m.field)blue else dim,true,
                Modifier.weight(1f).clickable {m.select(i)}.padding(vertical=8.dp))
        }
    }
    Keypad(m)
    if(m.mode==3) {
        Spacer(Modifier.height(12.dp))
        val counts=listOf(8,12,16,32)
        Segments(counts.map {it.toString()},counts.indexOf(m.points)) {m.points=counts[it]}
        Line {Label("#");Label(m.t(S.wrap));Label(m.t(S.depth))}
        r?.table?.forEachIndexed { i,p ->
            Rule();Line(36) {Label(i.toString());Label(M.format(p.first,m.precision));Label(M.format(p.second,m.precision))}
        }
    }
}

@Composable private fun Keypad(m:Model) {
    val d=m.precision
    val keys=listOf("ft","in","/","1/$d","CLR","7","8","9","÷","±","4","5","6","×","A","1","2","3","−","B","0",".","⌫","+","=")
    Column(verticalArrangement=Arrangement.spacedBy(7.dp)) {
        keys.chunked(5).forEach { row ->
            Row(horizontalArrangement=Arrangement.spacedBy(7.dp)) {
                row.forEach { k ->
                    val digit=k[0].isDigit() && k.length==1 || k=="."
                    val eq=k=="="
                    val bg=when {
                        eq -> listOf(orange,orange)
                        m.day -> if(digit) listOf(Color.White,Color(0xffd6dfe8)) else listOf(Color(0xffc9d4e0),Color(0xffafc0d1))
                        digit -> listOf(Color(0xff3c434c),Color(0xff363d46))
                        else -> listOf(Color(0xff252c34),Color(0xff21272e))
                    }
                    val label=when(k) {
                        "CLR" -> m.t(S.clear)
                        "A" -> if(m.mode==0)"⅛" else m.t(m.labels[0])
                        "B" -> if(m.mode==0)"¼" else m.t(m.labels[1])
                        else -> k
                    }
                    val color=when {eq->steel;k in operators || k=="CLR" -> accent;k in listOf("ft","in","/")->blue;else->fg}
                    val shape=RoundedCornerShape(8.dp)
                    Box(Modifier.weight(1f).height(50.dp).shadow(3.dp,shape).clip(shape)
                        .background(Brush.verticalGradient(bg)).border(1.dp,Color.White.copy(alpha=.09f),shape)
                        .clickable {
                            when(k) {
                                "1/$d" -> {
                                    m.precision=scales[(scales.indexOf(d)+1)%4]
                                    m.prefs.edit().putInt("precision",m.precision).apply()
                                }
                                "A","B" -> if(m.mode==0) m.key(if(k=="A") "1/8" else "1/4") else m.select(if(k=="A")0 else 1)
                                else -> m.key(k)
                            }
                        },contentAlignment=Alignment.Center) {
                        Label(label,when {label.length>4->11;label.length>1->16;else->25},color,digit || eq)
                    }
                }
            }
        }
    }
}
