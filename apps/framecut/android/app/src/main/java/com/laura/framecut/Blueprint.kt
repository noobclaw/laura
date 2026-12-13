package com.laura.framecut

import android.graphics.*
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.unit.dp
import kotlin.math.*

@Composable fun Blueprint(store: Store, data: Layout, modifier: Modifier=Modifier) {
    Canvas(modifier.aspectRatio(364f/276).clip(RoundedCornerShape(17.dp))) {
        val c = drawContext.canvas.nativeCanvas
        c.save()
        c.scale(size.width/364,size.height/276)
        drawBlueprint(c,store,data)
        c.restore()
    }
}

fun drawBlueprint(c: android.graphics.Canvas,store: Store,data: Layout) {
    val grid = 0x109CBDD2
    val faint = 0xff708190.toInt()
    val light = 0xffabbbc7.toInt()
    val gold = 0xffffac50.toInt()
    val white = Color.WHITE
    val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    paint.shader = LinearGradient(0f,0f,0f,276f,0xff202d39.toInt(),0xff151c24.toInt(),Shader.TileMode.CLAMP)
    c.drawRect(0f,0f,364f,276f,paint)
    paint.shader = null
    paint.strokeJoin = Paint.Join.ROUND
    val dashed = DashPathEffect(floatArrayOf(4f,4f),0f)
    fun stroke(color: Int, dash: Boolean=false) {
        paint.style=Paint.Style.STROKE
        paint.strokeWidth=1f
        paint.color=color
        paint.pathEffect=if(dash) dashed else null
    }
    fun line(x: Double,y: Double,u: Double,v: Double,color: Int,dash: Boolean=false) {
        stroke(color,dash)
        c.drawLine(x.toFloat(),y.toFloat(),u.toFloat(),v.toFloat(),paint)
    }
    fun label(x: Double,y: Double,text: String,size: Double,color: Int) {
        paint.style=Paint.Style.FILL
        paint.pathEffect=null
        paint.textAlign=Paint.Align.CENTER
        paint.typeface=Typeface.DEFAULT_BOLD
        paint.color=color
        paint.textSize=size.toFloat()
        paint.textScaleX=1f
        paint.textScaleX=min(1f,115f/max(1f,paint.measureText(text)))
        c.drawText(text,x.toFloat(),y.toFloat()-(paint.ascent()+paint.descent())/2,paint)
    }
    fun dim(x: Double,y: Double,u: Double,v: Double,text: String) {
        c.save()
        c.translate(x.toFloat(),y.toFloat())
        c.rotate(Math.toDegrees(atan2(v-y,u-x)).toFloat())
        val len=hypot(u-x,v-y)
        val gap=text.length*3.7+6
        if(len>2*gap) {
            line(0.0,0.0,len/2-gap,0.0,light)
            line(len/2+gap,0.0,len,0.0,light)
        }
        line(-3.0,4.0,3.0,-4.0,light)
        line(len-3,4.0,len+3,-4.0,light)
        label(len/2,0.0,text,13.5,white)
        c.restore()
    }
    fun hatch(x: Double,y: Double,w: Double,h: Double) {
        c.save()
        stroke(faint)
        val rect=RectF(x.toFloat(),y.toFloat(),(x+w).toFloat(),(y+h).toFloat())
        c.drawRect(rect,paint)
        c.clipRect(rect)
        var i=x-h
        while(i<x+w) { line(i,y+h,i+h,y,faint); i+=5 }
        c.restore()
    }
    fun polygon(pts: List<Double>) {
        val path=Path()
        path.moveTo(pts[0].toFloat(),pts[1].toFloat())
        for(i in 2 until pts.size step 2) path.lineTo(pts[i].toFloat(),pts[i+1].toFloat())
        path.close()
        c.save()
        c.clipPath(path)
        c.drawColor(0xffcf7933.toInt())
        val slant=if(pts[2]<pts[0]) 182.0 else -182.0
        for(j in -48..114) {
            val i=j*4.2
            line(0.0,i,364.0,i+slant,0x99ffbc62.toInt())
            line(0.0,i+2,364.0,i+slant+1,0x80914826.toInt())
        }
        c.restore()
        stroke(gold)
        paint.strokeWidth=1.5f
        c.drawPath(path,paint)
    }
    fun wood(vararg pts: Double) = polygon(pts.toList())
    fun arc(x: Double,y: Double,radius: Double,angle: Double) {
        stroke(gold,angle==360.0)
        c.drawArc((x-radius).toFloat(),(y-radius).toFloat(),(x+radius).toFloat(),(y+radius).toFloat(),0f,-angle.toFloat(),false,paint)
    }
    val stair=data.stair
    fun n(k: String)=data.n(k)
    fun m(k: String)=data.display(k,store.metric)
    val bird=store.t("bird")
    val seatText=store.t("seat")
    val seatValue=if(store.pro && !stair) m("seat") else "Pro"
    val hapValue=if(store.pro && !stair) m("hap") else "Pro"
    for (index in 0..22) { val i = index.toDouble(); line(i*16.0,0.0,i*16.0,276.0,grid) }
    for (index in 0..17) { val i = index.toDouble(); line(0.0,i*16.0,364.0,i*16.0,grid) }
    val a = n("angle")
    if (stair) {
        val count = n("treads")
        val scale = min(246.0/n("run"),174.0/n("rise"))
        val w = n("run")*scale
        val h = n("rise")*scale
        val x = 177.0-w/2.0
        val y = 135.0+h/2.0
        val top = y-h
        val right = x+w
        val step = w/count
        val v = n("riser")*scale
        val cap = min(step,16.0)*(1.0-n("flush"))
        val depth = min(11.25*scale/cos(a*PI/180.0),h*0.8)
        line(14.0,top,345.0,top,faint,true)
        line(14.0,y,348.0,y,faint,true)
        line(x,y,x,256.0,faint,true)
        line(right,top,right,256.0,faint,true)
        hatch(right+cap,top,348.0-right-cap,depth+4.0)
        hatch(x-9.0,y,w+45.0,7.0)
        val pts = mutableListOf(x,y)
        fun point(u: Double, v: Double) { pts.add(u); pts.add(v) }
        for (index in 0 until count.toInt()) { val i = index.toDouble();
            val sx = x+i*step
            val sy = y-(i+1.0)*v
            point(sx,sy)
            point(sx+step,sy)
        }
        point(right,top)
        point(right+cap,top)
        point(right+cap,top+depth-cap*v/step)
        point(x+max(2.0,(depth-v)*step/v),y)
        polygon(pts)
        line(x,y-v,right,top,gold,true)
        line(x-19.0,y-v-22.0,x,y-v,faint)
        line(right-19.0,top-22.0,right,top,faint)
        dim(x-19.0,y-v-22.0,right-19.0,top-22.0,m("length"))
        dim(20.0,y,20.0,top,m("rise"))
        dim(x,249.0,right,249.0,m("run"))
        arc(x+18.0,y,36.0,a)
        label(x+96.0,y-10.0,degrees(a),13.0,gold)
    } else {
        val p = n("pitch")
        val slope = p/12.0
        val half = min(165.0,2.0+92.0/slope)
        val left = 182.0-half
        val top = 125.0-(half-2.0)*slope
        val tail = min(half*0.37,(half-2.0)*n("overhang")/(n("run")+n("overhang")))
        val edge = left+tail
        val base = 139.0-tail*slope
        val bearing = min(16.0,half/5.0)
        line(182.0,14.0,182.0,base,faint,true)
        line(15.0,base,349.0,base,faint,true)
        hatch(179.0,top,6.0,27.0)
        for (index in 0..1) { val j = index.toDouble();
            val s = 1.0-2.0*j
            val e = 364.0*j+s*edge
            line(e,base,e,175.0,faint,true)
            hatch(e+min(0.0,bearing*s),base,bearing,19.0)
            wood(182.0-half*s,125.0,182.0-2.0*s,top,182.0-2.0*s,top+14.0,e+bearing*s,base-bearing*slope,e+bearing*s,base,e,base,182.0-half*s,139.0)
        }
        val dx = 22.0*sin(a*PI/180.0)
        val dy = 22.0*cos(a*PI/180.0)
        line(edge-dx,base-14.0-dy,edge,base-14.0,faint)
        line(180.0-dx,top-dy,180.0,top,faint)
        dim(edge-dx,base-14.0-dy,180.0-dx,top-dy,m("common"))
        val leg = min(44.0,(half-tail)*0.34)
        val tip = 182.0-leg*0.85
        val py = top+14.0+(180.0-tip+leg)*slope
        line(tip-leg,py,tip,py,light)
        line(tip,py,tip,py-leg*slope,light)
        label(tip-leg/2.0,py+10.0,"12",12.0,white)
        label(tip+13.0,py-leg*slope/2.0,decimal(p),12.0,white)
        arc(182.0,base,min(61.0,(half-tail)*0.48),a)
        label(min(317.0,216.0+max(0.0,125.0-half)*1.3),base-9.0,degrees(a),13.0,gold)
        dim(edge,166.0,364.0-edge,166.0,m("span"))
        arc(edge+bearing/2.0,base-4.0,18.0,360.0)
        line(edge,base+12.0,24.0,188.0,faint,true)
        line(0.0,188.0,364.0,188.0,faint,true)
        val board = n("depth")*n("unit")/12.0
        val seat = min(min(54.0,30.0/slope),n("seat")*32.0/board)
        val heel = seat*slope
        val low = max(16.0,60.0-30.0/slope)
        val high = min(155.0,60.0+51.0/slope)
        wood(low,211.0+(60.0-low)*slope,min(high,60.0+19.0/slope),max(192.0,211.0-(high-60.0)*slope),high,max(192.0,211.0-(high-60.0)*slope),high,243.0-(high-60.0)*slope,60.0+seat,243.0-heel,60.0+seat,243.0,60.0,243.0,low,243.0+(60.0-low)*slope)
        hatch(60.0,243.0,seat,12.0)
        line(60.0+seat/6.0,255.0,60.0+seat/6.0,276.0,light)
        line(60.0+seat*5.0/6.0,255.0,60.0+seat*5.0/6.0,276.0,light)
        line(60.0+seat/2.0,239.0,116.0,214.0,gold)
        line(116.0,214.0,155.0,214.0,gold)
        label(238.0,212.0,bird,15.0,white)
        label(208.0,237.0,seatText,12.0,light)
        label(304.0,237.0,seatValue,14.0,gold)
        label(208.0,260.0,"HAP",12.0,light)
        label(304.0,260.0,hapValue,14.0,gold)
    }
}
