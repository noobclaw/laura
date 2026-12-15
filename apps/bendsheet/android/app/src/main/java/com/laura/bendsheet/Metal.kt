package com.laura.bendsheet

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.unit.dp
import kotlin.math.min

// Project the rounded section onto the near and far edges of the blank.
@Composable fun Metal(part:Part,modifier:Modifier) {
    val g=part.pattern() ?: return
    val pts=part.section(g)
    Canvas(modifier) {
        val dx=part.width*.94
        val dy= -part.width*.42
        val left=pts.minOf { it.x }
        val top=pts.minOf { it.x*.34-it.y }+dy
        val w=pts.maxOf { it.x }-left+dx
        val h=pts.maxOf { it.x*.34-it.y }-top
        val z=min(size.width/w,size.height/h)*.94
        fun project(p:Point)=center+Offset(((p.x-left-w/2)*z).toFloat(),((p.x*.34-p.y-top-h/2)*z).toFloat())
        val far=Offset((dx*z).toFloat(),(dy*z).toFloat())
        val stroke=if(size.width>100.dp.toPx()) 1.6.dp.toPx() else .9.dp.toPx()
        val brush=Brush.linearGradient(listOf(Color(0xff455b6b),Color(0xffc7d8e2),Color(0xff7893a5),Color(0xffe4f2fa),Color(0xff5e798a)))
        for(i in 1..pts.lastIndex) {
            val a=project(pts[i-1])
            val b=project(pts[i])
            val path=Path().apply {
                moveTo(a.x,a.y)
                lineTo(a.x+far.x,a.y+far.y)
                lineTo(b.x+far.x,b.y+far.y)
                lineTo(b.x,b.y)
                close()
            }
            drawPath(path,brush)
            if(pts[i].arc) drawPath(path,Color(0xff687d87))
            else {
                for(j in 1..12) {
                    val start=a+(b-a)*(j/13f)
                    drawLine(snow.copy(alpha=.20f),start,start+far,stroke*.32f)
                }
            }
            if(i==1) drawLine(cyan,a,a+far,stroke)
            if(i==pts.lastIndex) drawLine(cyan,b,b+far,stroke)
            if(pts[i].arc && i%17==9)
                drawLine(orange,b,b+far,stroke,pathEffect=PathEffect.dashPathEffect(floatArrayOf(stroke*4,stroke*2)))
            drawLine(cyan,a+far,b+far,stroke,StrokeCap.Round)
            drawLine(if(pts[i].arc) orange else cyan,a,b,stroke*1.5f,StrokeCap.Round)
        }
    }
}
