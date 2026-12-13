package com.laura.voltrun

import android.graphics.*
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.nativeCanvas
import kotlin.math.*

private const val gold = 0xFFFFB424.toInt()
private const val white = 0xFFF8FAFC.toInt()
private const val guide = 0xFFA4B3C4.toInt()
private const val grid = 0xFF101D2A.toInt()
private class Plot(val c: android.graphics.Canvas) {
    val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply { strokeJoin=Paint.Join.ROUND }
    fun line(x:Float,y:Float,u:Float,v:Float,color:Int=guide,w:Float=1f,dash:Boolean=false) {
        pen.color=color
        pen.strokeWidth=w
        if(dash) pen.pathEffect=DashPathEffect(floatArrayOf(4f,4f),0f)
        c.drawLine(x,y,u,v,pen)
        pen.pathEffect=null
    }
    fun dot(x:Float,y:Float,r:Float,color:Int) {
        pen.style=Paint.Style.FILL
        pen.color=color
        c.drawCircle(x,y,r,pen)
    }
    fun label(s:String,x:Float,y:Float,color:Int=white,n:Float=15f,max:Float=100f) {
        pen.style=Paint.Style.FILL
        pen.typeface=Typeface.DEFAULT_BOLD
        pen.textAlign=Paint.Align.CENTER
        pen.textSize=n
        if(pen.measureText(s)>max) pen.textSize *= max / pen.measureText(s)
        pen.color=grid
        val half=pen.measureText(s)/2+3
        c.drawRoundRect(x-half,y-n,x+half,y+4,4f,4f,pen)
        pen.color=color
        c.drawText(s,x,y,pen)
    }
    fun bend(r:Run,mark:String) {
        for(i in 0..18) {
            val a=i*20f
            val col=if(i%5==0) 0xFF233445.toInt() else 0xFF192C3D.toInt()
            line(a,0f,a,270f,col)
            line(0f,a,360f,a,col)
        }
        val p=Path()
        val points=mutableListOf<Pair<Float,Float>>()
        val rad=Math.toRadians(r.angle)
        val dx=min(174.0,100/tan(rad)).toFloat()
        val dy=(dx*tan(rad)).toFloat()
        val x=162-dx/2
        val y=139+dy/2
        val u=162+dx/2
        val v=139-dy/2
        when(r.mode) {
            1,4 -> {
                val four=r.mode==4
                val top=if(four) 172f-(90*tan(rad)).toFloat().coerceAtMost(90f) else 117.32f
                p.moveTo(-8f,172f)
                points.add(48f to 172f)
                if(four) {
                    points.add(138f to top)
                    points.add(222f to top)
                } else points.add(180f to top)
                points.add(312f to 172f)
                points.forEach { p.lineTo(it.first,it.second) }
                p.lineTo(368f,172f)
                label(if(four) inches(r.width) else "22.5° / 45° / 22.5°",180f,if(four) 39f else top-32,white,16f,if(four) 62f else 160f)
                label(inches(r.height),180f,199f)
            }
            2 -> {
                p.moveTo(88f,36f)
                p.lineTo(88f,132f)
                p.arcTo(RectF(88f,72f,208f,192f),180f,-90f)
                p.lineTo(368f,192f)
                points.add(148f to 192f)
                line(38f,36f,38f,192f)
                label(inches(r.height),38f,110f,white,17f,66f)
                label("90°",165f,126f,gold)
            }
            else -> {
                p.moveTo(-8f,y)
                p.lineTo(x,y)
                p.lineTo(u,v)
                p.lineTo(368f,v)
                points.add(x to y)
                points.add(u to v)
                line(x,y,340f,y,guide,1f,true)
                line(310f,v,310f,y)
                c.save()
                c.rotate(-r.angle.toFloat(),162f,139f)
                val half=(dx/cos(rad)/2).toFloat()
                for(i in listOf(-1,1)) {
                    val a=162+i*half
                    line(a,84f,a,130f,guide,1f,true)
                    line(a,93f,a-i*7,89f)
                    line(a,93f,a-i*7,97f)
                }
                line(162-half,93f,162+half,93f)
                label(inches(r.travel),162f,99f,white,17f,half*2-20)
                c.restore()
                label(inches(r.rise),310f,144f,white,17f,78f)
                if(r.mode==3) label("↗ "+fmt(Math.toDegrees(atan2(r.roll,r.height)),1)+"°",260f,239f,gold)
            }
        }
        pen.style=Paint.Style.STROKE
        pen.pathEffect=CornerPathEffect(17f)
        val steel=listOf(0xFCFFFF,0x8799AB,0xB7C6D1,0xF8FCFF,0xECF4FA,0xC3D2DC,0xA1B1C2,0x8495A7,0x6E8091,0x445469,0x2F3E51,0x3D4E61,0x5E7184,0xAEBDCC)
        steel.forEachIndexed { i,color ->
            c.save()
            c.translate(0f,i*.8f)
            pen.strokeWidth=23-i*1.6f
            pen.color=color or 0xFF000000.toInt()
            c.drawPath(p,pen)
            c.restore()
        }
        pen.pathEffect=null
        if(r.mode==0 || r.mode==3) {
            pen.color=gold
            pen.strokeWidth=2f
            c.drawArc(RectF(x-55,y-55,x+55,y+55),0f,-r.angle.toFloat(),false,pen)
            label(fmt(r.angle,if(r.angle==22.5) 1 else 0)+"°",x+86,y-(79*sin(rad/2)).toFloat()+7,gold)
        }
        points.forEachIndexed { i,(a,b) ->
            dot(a,b,6f,grid)
            dot(a,b,4.5f,gold)
            val dir=if(i==0 || (i==points.lastIndex && r.mode in listOf(1,4))) 1 else -1
            if(i==0 || i==points.lastIndex || r.mode==4) {
                line(a,b+dir*12,a,b+dir*32,gold,1f,true)
                label("$mark ${i+1}",if(r.mode==4 && i in 1..2) a+(if(i==1)-28 else 28) else a,b+dir*44+5,gold,14f,80f)
            }
        }
    }
    fun dial(r:Run) {
        val ratio=(r.percent/r.target).toFloat().coerceIn(0f,1f)
        val color=if(r.percent<=r.target) gold else 0xFFFF927E.toInt()
        for(i in 0..40) {
            c.save()
            c.rotate(4.5f*i-90,180f,146f)
            line(180f,22f,180f,if(i%5==0)12f else 17f,if(i<=40*ratio)color else 0xFF607186.toInt(),1.5f)
            c.restore()
        }
        pen.style=Paint.Style.STROKE
        pen.strokeCap=Paint.Cap.ROUND
        pen.strokeWidth=12f
        pen.color=0xFF354252.toInt()
        val rect=RectF(67f,33f,293f,259f)
        c.drawArc(rect,180f,180f,false,pen)
        pen.color=color
        if(color==gold) pen.shader=LinearGradient(67f,0f,293f,0f,0xFFD97706.toInt(),0xFFFFC441.toInt(),Shader.TileMode.CLAMP)
        c.drawArc(rect,180f,180*ratio,false,pen)
        pen.shader=null
        c.rotate(180*ratio-90,180f,146f)
        dot(180f,33f,10f,color)
        dot(180f,33f,6f,white)
    }
}

@Composable fun Blueprint(r:Run,mark:String) {
    Canvas(Modifier.fillMaxWidth().aspectRatio(360f/270).background(androidx.compose.ui.graphics.Color(grid))) {
        val c=drawContext.canvas.nativeCanvas
        c.save()
        c.scale(size.width/360,size.width/360)
        Plot(c).bend(r,mark)
        c.restore()
    }
}
@Composable fun Dial(r:Run) {
    Canvas(Modifier.fillMaxWidth().aspectRatio(360f/181)) {
        val c=drawContext.canvas.nativeCanvas
        c.save()
        c.scale(size.width/360,size.width/360)
        Plot(c).dial(r)
        c.restore()
    }
}
