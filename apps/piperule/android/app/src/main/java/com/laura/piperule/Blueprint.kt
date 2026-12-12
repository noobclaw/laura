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

import android.graphics.Paint
import android.graphics.DashPathEffect
import android.graphics.Typeface
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import com.laura.piperule.ImperialMathEngine as M

private class Plot(val c:android.graphics.Canvas) {
    val paint=Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface=Typeface.MONOSPACE }
    val aqua=Color(0xff6ed0ff)
    val guide=Color(0xff698ca2)
    fun line(x:Double,y:Double,u:Double,v:Double,col:Color,w:Double=1.0,dash:Boolean=false) {
        paint.color=col.toArgb();paint.strokeWidth=w.toFloat()
        if(dash) paint.pathEffect=DashPathEffect(floatArrayOf(9f,3f,2f,3f),0f)
        c.drawLine(x.toFloat(),y.toFloat(),u.toFloat(),v.toFloat(),paint)
        paint.pathEffect=null
    }
    fun label(s:String,x:Int,y:Int,col:Color=ink,h:Int=14) {
        paint.color=col.toArgb();paint.textSize=h.toFloat()
        c.drawText(s,x.toFloat(),y.toFloat(),paint)
    }
    fun grid() {
        c.drawColor(0xff101b25.toInt())
        for(i in 0..22) line(i*16.0,0.0,i*16.0,190.0,cyan.copy(alpha=.07f))
        for(i in 0..11) line(0.0,i*16.0,358.0,i*16.0,cyan.copy(alpha=.07f))
    }
    fun dimension(x:Double,y:Double,u:Double,v:Double,col:Color) {
        line(x,y,u,v,col)
        val a=atan2(v-y,u-x)
        for(t in listOf(a-.4,a+.4)) {
            line(x,y,x+6*cos(t),y+6*sin(t),col)
            line(u,v,u-6*cos(t),v-6*sin(t),col)
        }
    }
    fun ring(x:Double,y:Double,r:Double,col:Color,ratio:Double=1.0) {
        paint.color=col.toArgb();paint.style=Paint.Style.STROKE;paint.strokeWidth=1f
        c.drawOval((x-r).toFloat(),(y-r*ratio).toFloat(),(x+r).toFloat(),(y+r*ratio).toFloat(),paint)
        paint.style=Paint.Style.FILL
    }
    fun blueprint(m:Model,r:Reading?) {
        grid()
        if(r==null) {label(m.t(S.invalid),18,88,orange);return}
        val g=r.geometry
        if(g!=null) {
            val scale=min(194/g.run,103/g.rise)
            val x=166-g.run*scale/2;val y=89+g.rise*scale/2
            val u=332-x;val v=178-y
            fun pipe(a:Double,b:Double,h:Double,k:Double) {
                line(a,b,h,k,aqua,18.0);line(a,b,h,k,Color(0xff234459),15.0)
                line(a,b,h,k,ink,1.0,true)
            }
            pipe(15.0,y,x,y);pipe(x,y,u,v);pipe(u,v,340.0,v)
            val theta=Math.toRadians(r.angle)
            for((a,b) in listOf(x to y,u to v)) {
                val side=if(a==x) 1 else -1
                val radius=min(17.0,max(7.0,scale*g.take))
                val path=android.graphics.Path().apply {
                    moveTo((a-side*radius).toFloat(),b.toFloat())
                    quadTo(a.toFloat(),b.toFloat(),(a+side*radius*cos(theta)).toFloat(),(b-side*radius*sin(theta)).toFloat())
                }
                paint.style=Paint.Style.STROKE
                for((col,width) in listOf(orange to 20f,Color(0xff4b281b) to 17f,ink to 1f)) {
                    paint.color=col.toArgb();paint.strokeWidth=width;c.drawPath(path,paint)
                }
                paint.style=Paint.Style.FILL
                ring(a,b,3.0,orange)
                line(a,b,a,163.0,guide,1.0,true)
            }
            paint.style=Paint.Style.STROKE;paint.color=cyan.toArgb()
            c.drawArc((x-44).toFloat(),(y-44).toFloat(),(x+44).toFloat(),(y+44).toFloat(),0f,-r.angle.toFloat(),false,paint)
            paint.style=Paint.Style.FILL
            line(x,y,275.0,y,guide,1.0,true)
            dimension(x,156.0,u,156.0,cyan)
            dimension(275.0,v,275.0,y,cyan)
            label(m.t(S.travel).uppercase(),15,17,aqua,11)
            label(M.format(g.travel,m.precision),15,37,ink,17)
            label(m.t(if(m.mode==2) S.offset else S.rise),281,78,aqua,11)
            label(M.format(g.rise,m.precision),279,95,ink,11)
            label(r.angle.fixed(1)+"°",187,120,aqua)
            label(m.t(S.run)+" "+M.format(g.run,m.precision),103,177)
            if(m.mode==2) {
                val roll=runCatching { M.parse(m.values[0]).value }.getOrDefault(0.0)
                val w=37*roll/g.rise
                val h=sqrt(max(0.0,37*37-w*w))
                line(25.0,105.0,25+w,105.0,guide)
                line(25+w,105.0,25+w,105-h,guide)
                line(25.0,105.0,25+w,105-h,orange,2.0)
            }
            if(r.angle!=45.0) label(r.detail,8,188,muted,9)
        } else {
            val title=when {
                m.mode==0 -> m.left+m.op+m.values[0]
                m.mode==3 -> m.t(S.coping)
                m.trade==0 -> m.t(S.grade)
                else -> m.t(trades[m.trade])
            }
            label(title,15,34,aqua,18)
            label(r.detail,15,62,ink,16)
            if(r.table.isNotEmpty()) {
                val n=r.table.size
                for(i in 0 until n) {
                    val x=16.0+326.0*i/n
                    val y=85+80*r.table[i].second/max(.000001,r.value)
                    line(x,85.0,x,y,guide)
                    line(x,y,16.0+326.0*(i+1)/n,85+80*r.table[(i+1)%n].second/max(.000001,r.value),aqua,2.0)
                    ring(x,y,2.0,orange)
                }
            } else label(M.format(r.value,m.precision),15,132,ink,30)
        }
    }
    fun cad(i:Int,p:Pipe,wall:Double,f:Flange,col:Color) {
        if(i==1) {
            for(rad in listOf(32.0,48.0,64.0)) {
                for(j in 0..35) {
                    val t=j*PI/72; val a=t+PI/72
                    line(17+rad*cos(t),15+rad*sin(t),17+rad*cos(a),15+rad*sin(a),if(rad==48.0) guide else col)
                }
                line(8.0,15+rad,17.0,15+rad,col)
                line(17+rad,6.0,17+rad,15.0,col)
            }
            dimension(90.0,6.0,90.0,63.0,orange);dimension(8.0,90.0,65.0,90.0,orange)
        } else {
            line(4.0,50.0,94.0,50.0,guide,1.0,true);line(49.0,5.0,49.0,95.0,guide,1.0,true)
            ring(49.0,50.0,39.0,col)
            if(i==0) {
                ring(49.0,50.0,39*(1-2*wall/p.od),col)
                dimension(10.0,50.0,88.0,50.0,orange)
            } else {
                val r=39*f.boltCircle/f.od
                ring(49.0,50.0,39*p.od/f.od,col)
                ring(49.0,50.0,r,guide)
                repeat(f.boltCount) {
                    val a=2*PI*(it+.5)/f.boltCount
                    ring(49+r*cos(a),50+r*sin(a),39*(f.boltDiameter+.125)/f.od,col)
                }
            }
            dimension(97.0,11.0,97.0,89.0,orange)
        }
    }
    fun hero() {
        grid()
        val wire=Color(0xff92aaba)
        for(i in 0..40) {
            val a=PI*i/80
            val x=164+90*sin(a);val y=133-90*cos(a)
            c.save();c.rotate((90*a*2/PI).toFloat()-90,x.toFloat(),y.toFloat())
            ring(x,y,31.0,wire.copy(alpha=.7f),.42)
            c.restore()
        }
        for(i in -5..5) line(82.0,68.0+i*6,164.0,43.0+i*6,wire)
        for(i in 0..7) {
            ring(254.0,142.0+i,55.0,wire,.5)
            ring(81.0-i,68.0,51.0,wire,.62)
        }
        for(i in 0..7) {
            val a=PI*i/4
            ring(254+46*cos(a),142+23*sin(a),4.5,ink,.52)
            ring(74+43*cos(a),68+26*sin(a),4.0,ink,.62)
        }
        ring(74.0,68.0,32.0,orange,.62);ring(254.0,133.0,32.0,orange,.45)
        line(254.0,5.0,254.0,185.0,guide,1.0,true)
        dimension(321.0,44.0,321.0,142.0,orange)
        label("90°",283,27,orange)
    }
}
@Composable private fun Drawing(w:Int,h:Int,modifier:Modifier,paint:Plot.()->Unit) {
    Canvas(modifier) {
        drawIntoCanvas {
            val c=it.nativeCanvas
            c.save();c.scale(size.width/w,size.height/h);Plot(c).paint();c.restore()
        }
    }
}
@Composable fun LiveBlueprintCanvas(m:Model,r:Reading?) =
    Drawing(358,190,Modifier.fillMaxWidth().height(190.dp)) {blueprint(m,r)}
@Composable fun Hero() = Drawing(358,190,Modifier.fillMaxWidth().height(202.dp)) {hero()}
@Composable fun Diagram(i:Int,p:Pipe,wall:Double,f:Flange) {
    val col=fg
    Drawing(110,100,Modifier.size(110.dp,100.dp)) {cad(i,p,wall,f,col)}
}
