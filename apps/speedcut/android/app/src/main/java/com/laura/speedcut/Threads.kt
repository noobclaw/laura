package com.laura.speedcut

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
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
import android.graphics.Paint

@Composable fun Profile(pitch:String) {
    Canvas(Modifier.fillMaxWidth().height(207.dp).box(Color(0xFF131E29)).semantics { contentDescription="60° · $pitch" }) {
        val unit=min(size.width/366,size.height/190)
        val grid=Color(0xFF1B2B39)
        var x=0f
        while(x<size.width) { drawLine(grid,Offset(x,0f),Offset(x,size.height)); x+=18.dp.toPx() }
        var y=0f
        while(y<size.height) { drawLine(grid,Offset(0f,y),Offset(size.width,y)); y+=18.dp.toPx() }
        translate((size.width-unit*366)/2,(size.height-unit*190)/2) {
            scale(unit,unit,Offset.Zero) {
                val steel=Path().apply {
                    moveTo(18f,128f)
                    repeat(3) {
                        val a=98f*it
                        lineTo(55+a,64f); lineTo(67+a,64f); lineTo(104+a,128f); lineTo(116+a,128f)
                    }
                    lineTo(348f,66f)
                }
                val body=Path().apply { addPath(steel); lineTo(348f,161f); lineTo(18f,161f); close() }
                drawPath(body,Brush.verticalGradient(listOf(Color(0xFF496275),Color(0xFF25384A)),64f,161f))
                clipPath(body) {
                    repeat(46) { val a=it*10f; drawLine(Color(0xFF728DA6),Offset(a,50f),Offset(a-84,170f),1.5f) }
                }
                drawPath(steel,Color(0xFFDCEEFA),style=Stroke(2.6f,join=StrokeJoin.Round))
                for(b in listOf(64f,96f,128f,162f)) drawLine(cyan.copy(alpha=.6f),Offset(12f,b),Offset(354f,b),
                    pathEffect=PathEffect.dashPathEffect(floatArrayOf(6f,5f)))
                for(a in listOf(61f,159f)) {
                    drawLine(cyan,Offset(a,32f),Offset(a,71f))
                    val end=if(a==61f) 70f else 150f
                    drawPath(Path().apply { moveTo(a,40f); lineTo(end,37f); lineTo(end,43f); close() },cyan)
                }
                drawLine(cyan,Offset(61f,40f),Offset(159f,40f))
                drawPath(Path().apply {
                    moveTo(166f,66f); lineTo(208f,139f); lineTo(250f,66f)
                    moveTo(175f,81f); quadraticBezierTo(208f,62f,241f,81f)
                },gold,style=Stroke(1.6f))
                val pen=Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    textSize=14f; textAlign=Paint.Align.CENTER; color=cyan.toArgb()
                    typeface=android.graphics.Typeface.MONOSPACE; isFakeBoldText=true
                }
                drawContext.canvas.nativeCanvas.drawText(pitch,110f,26f,pen)
                pen.color=gold.toArgb()
                drawContext.canvas.nativeCanvas.drawText("60°",208f,54f,pen)
            }
        }
    }
}
@Composable fun Store.Threads(nav:Navigation) {
    val list=catalog.threads
    val row=list[nav.thread]
    val ids=if(row.metric) listOf(0,nav.thread) else listOf(nav.thread,1)
    Header(t("threadtitle"),R.drawable.sc_search,t("search")) { nav.open("search") }
    Choice(ids.map { list[it].label },if(row.metric) 1 else 0) { nav.thread=ids[it] }
    fun size(n:Double)=if(row.metric) num(n,3)+" mm" else num(n,4)+"\""
    Profile(if(row.metric) raw(row.pitch)+" mm" else size(row.pitch))
    Column(Modifier.box().padding(horizontal=16.dp)) {
        listOf(row.major,row.pd,row.minor).forEachIndexed { i,n ->
            if(i>0) Rule()
            Row(Modifier.heightIn(min=52.dp),verticalAlignment=Alignment.CenterVertically) {
                Txt(t(listOf("major","pitch","minor")[i]),15,muted,Modifier.weight(1f))
                Txt(size(n),19,mono=true)
            }
        }
    }
    Row(verticalAlignment=Alignment.CenterVertically) {
        Txt(t("tap"),18,m=Modifier.weight(1f))
        if(!row.pipe) Txt("${nav.pct}%  ⌄",15,white,Modifier.box(control,edge,10)
            .clickable { nav.pct=125-nav.pct }.padding(10.dp))
    }
    Column(Modifier.fillMaxWidth().box().padding(12.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
        if(!row.pipe) Choice(listOf(t("cut"),t("form")),if(nav.form) 1 else 0,dark=true) { nav.form=it==1 }
        val n=if(row.pipe) row.drill else row.tap(nav.pct,nav.form)
        val drill=catalog.nearest(n)
        Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(14.dp)) {
            Art(R.drawable.sc_bit,Modifier.size(48.dp))
            Column {
                Txt(if(row.pipe) "NPT · L1" else "${nav.pct}% "+t(if(nav.form) "form" else "cut"),13,muted)
                if(row.metric) Txt(size(n),28,gold,mono=true)
                else Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                    Txt(drill.key,26,gold,mono=true)
                    Txt("("+size(drill.value)+")",18,mono=true)
                }
                if(!row.metric && !row.pipe) Txt("Ø "+size(n)+" · "+num(n*25.4,3)+" mm",13,muted)
            }
        }
    }
    Txt(t(if(row.pipe) "pipe" else "tapnote"),13,muted,bold=false)
    Option(t("circle"),color=cyan) { if(pro) nav.open("circle") else nav.go(3) }
}
@Composable fun Store.CircleForm() {
    val labels=listOf("Ø "+cut.unit,t("holes"),"X","Y",t("angle")+" °")
    val fields=remember { mutableStateListOf(if(cut.metric) "100" else "4","6","0","0","0") }
    labels.forEachIndexed { i,k -> Entry(k,fields[i],text=i>=2) { fields[i]=it } }
    val a=fields.map { it.decimal() }
    if(a.all { it!=null } && a[0]!!>0 && a[1]!! in 1.0..360.0 && a[1]!!%1==0.0) {
        bolts(a[1]!!.toInt(),a[0]!!,a[2]!!,a[3]!!,a[4]!!).forEachIndexed { i,p ->
            Txt("${i+1}   X ${num(p.first,4)}   Y ${num(p.second,4)}",16,cyan,mono=true)
        }
    } else Txt(t("invalid"),14,gold)
}
