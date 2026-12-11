package com.laura.lathewise

import android.graphics.Paint
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.semantics.*
import androidx.compose.ui.unit.*
import kotlin.math.*

@Composable fun Brand(color: Color) {
    Canvas(Modifier.size(25.dp)) {
        val u=size.width/25
        repeat(3) { i ->
            val x=i*8*u
            val p=Path().apply { moveTo(x,6*u);lineTo(x+6*u,if(i==0) 6*u else 1*u);lineTo(x+6*u,17*u);lineTo(x,24*u);close() }
            drawPath(p,color)
        }
    }
}

@Composable fun Glyph(index: Int,color: Color) {
    Canvas(Modifier.size(22.dp)) {
        val u=size.width/24
        fun line(x: Int,y: Int,a: Int,b: Int)=drawLine(color,Offset(x*u,y*u),Offset(a*u,b*u),1.65f*u)
        when(index) {
            0 -> { line(2,18,7,18);line(7,18,7,12);line(7,12,14,12);line(14,12,14,6);line(14,6,21,6);drawCircle(color,2*u,Offset(21*u,6*u)) }
            1 -> { line(3,7,21,7);line(3,17,21,17);for(x in listOf(4,10,16)) line(x,17,x+5,7) }
            2 -> { line(2,16,16,2);line(16,2,22,8);line(22,8,8,22);line(8,22,2,16);line(12,6,15,9);line(8,10,11,13) }
            3 -> { drawRoundRect(color,Offset(3*u,7*u),androidx.compose.ui.geometry.Size(18*u,13*u),androidx.compose.ui.geometry.CornerRadius(2*u),style=Stroke(1.6f*u));line(8,7,8,4);line(8,4,16,4);line(16,4,16,7);line(4,12,20,12) }
            else -> { line(7,8,2,13);line(2,13,7,18);line(13,5,10,20);line(17,8,22,13);line(22,13,17,18) }
        }
    }
}

@Composable fun InsertDrawing() {
    Canvas(Modifier.size(104.dp,110.dp)) {
        val u=size.width/110
        fun polygon(points: List<Pair<Int,Int>>,fill: Boolean=false) {
            val p=Path()
            points.forEachIndexed { i,(x,y) -> if(i==0)p.moveTo(x*u,y*u) else p.lineTo(x*u,y*u) }
            p.close()
            if(fill) drawPath(p,Color(0xff33675a))
            drawPath(p,Color(0xff91c8b6),style=Stroke(u))
        }
        polygon(listOf(4 to 92,39 to 22,102 to 15,66 to 84),true)
        polygon(listOf(4 to 92,66 to 84,102 to 15,106 to 26,70 to 97,9 to 105))
        polygon(listOf(12 to 85,42 to 28,94 to 22,63 to 79))
        rotate(-22f,Offset(54*u,53*u)) {
            drawOval(Color(0xffb3dac9),Offset(36*u,44*u),androidx.compose.ui.geometry.Size(36*u,18*u),style=Stroke(1.4f*u))
            drawOval(Color(0xff90c6b4),Offset(42*u,47*u),androidx.compose.ui.geometry.Size(24*u,12*u),style=Stroke(u))
        }
    }
}

@Composable fun Plot(path: List<Segment>,comp: List<Segment>,rows: List<Reading>,bore: Boolean,
    modifier: Modifier,rough: List<Segment> = emptyList()) {
    val description=LocalWords.current("Profile preview")+" · X(Ø), Z / mm"
    Canvas(modifier.semantics { contentDescription=description }) {
        val grid=Color(0xff263235)
        val w=size.width
        val h=size.height
        val unit=18.dp.toPx()
        for(i in 0..(w/unit).toInt()) drawLine(grid,Offset(i*unit,0f),Offset(i*unit,h),1f)
        for(i in 0..(h/unit).toInt()) drawLine(grid,Offset(0f,i*unit),Offset(w,i*unit),1f)
        if(path.isEmpty()) return@Canvas
        val pts=path.flatMap { it.samples() }
        val zMin=pts.minOf { it.z };val zMax=pts.maxOf { it.z }
        val rMin=if(bore) max(0.0,pts.minOf { it.r }-6) else 0.0
        val rMax=pts.maxOf { it.r }+if(bore) 6 else 0
        val scale=min(w*0.79/(zMax-zMin).coerceAtLeast(1.0),h*0.71/(rMax-rMin).coerceAtLeast(1.0)).toFloat()
        val base=h*0.91f
        fun xy(p: V)=Offset(w*0.865f-((zMax-p.z)*scale).toFloat(),base-((p.r-rMin)*scale).toFloat())
        fun trace(points: List<V>)=Path().apply {
            points.forEachIndexed { i,v -> val pt=xy(v);if(i==0)moveTo(pt.x,pt.y) else lineTo(pt.x,pt.y) }
        }
        fun label(s: String,at: Offset,c: Color,sp: Int=11) {
            val paint=Paint(Paint.ANTI_ALIAS_FLAG).apply { color=c.toArgb(); textSize=sp.sp.toPx();typeface=android.graphics.Typeface.MONOSPACE }
            drawContext.canvas.nativeCanvas.drawText(s,at.x,at.y,paint)
        }
        val edge=if(bore) rMax else 0.0
        val hatch=trace(pts+listOf(V(pts.last().z,edge),V(pts.first().z,edge))).apply { close() }
        drawPath(hatch,Color(0xff283436))
        clipPath(hatch) {
            var x=-h
            while(x<w) { drawLine(Color(0xff415050),Offset(x,h),Offset(x+h,0f),1f);x+=8.dp.toPx() }
        }
        drawPath(trace(pts),Chalk,style=Stroke(1.7.dp.toPx()))
        drawLine(Chalk,xy(pts.last()),xy(V(pts.last().z,edge)),1.3.dp.toPx())
        val dash=PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(),2.dp.toPx()))
        comp.forEach { drawPath(trace(it.samples()),Amber,style=Stroke(1.4.dp.toPx(),pathEffect=dash)) }
        rough.forEach { drawPath(trace(it.samples()),Mint.copy(alpha=0.65f),style=Stroke(0.7.dp.toPx())) }
        drawLine(Color.LightGray,Offset(w*0.025f,base),Offset(w*0.96f,base),1f,pathEffect=PathEffect.dashPathEffect(floatArrayOf(7f,3f,2f,3f)))
        val arrow=Path().apply {
            moveTo(w*0.962f,base);lineTo(w*0.945f,base-3.dp.toPx());lineTo(w*0.945f,base+3.dp.toPx());close()
        }
        drawPath(arrow,Chalk)
        label("+Z",Offset(w*0.966f,base+4f),Chalk,9)
        label("Z0",Offset(xy(pts.first()).x,base+10.dp.toPx()),Chalk,9)
        path.zipWithNext().firstOrNull { (s,t) ->
            s.center==null && t.center==null && abs(s.b.z-s.a.z)>1e-6 &&
                abs(abs(s.b.r-s.a.r)-abs(s.b.z-s.a.z))<1e-6
        }?.first?.let { bevel ->
            val p=xy(bevel.at(0.5))
            val note=Offset((p.x+14.dp.toPx()).coerceAtMost(w-20.dp.toPx()),p.y-28.dp.toPx())
            drawLine(Chalk.copy(alpha=0.6f),p,note,1f)
            label("C"+nc(abs(bevel.b.z-bevel.a.z)).trimEnd('.'),note,Chalk)
        }
        rows.forEachIndexed { i,row ->
            val pt=xy(row.point)
            val dx=listOf(17,-8,16,-25)[i%4].dp.toPx()
            val dy=listOf(22,-27,23,-4)[i%4].dp.toPx()
            val tag=Offset((pt.x+dx).coerceIn(12.dp.toPx(),w-12.dp.toPx()),(pt.y+dy).coerceIn(12.dp.toPx(),h-12.dp.toPx()))
            drawLine(Mint,pt,tag,1f);drawCircle(Mint,2.3.dp.toPx(),pt)
            drawCircle(Graphite,9.dp.toPx(),tag);drawCircle(Mint,9.dp.toPx(),tag,style=Stroke(1.dp.toPx()))
            label((i+1).toString(),tag+Offset(-3.5.dp.toPx(),3.7.dp.toPx()),Mint)
        }
        val top=xy(pts.maxBy { it.r })
        label("Ø"+nc(pts.maxOf { it.x }).trimEnd('.'),Offset(w*0.14f,(top.y-10.dp.toPx()).coerceAtLeast(12.dp.toPx())),Chalk)
        path.firstOrNull { it.center!=null }?.let {
            val pt=xy(it.at(0.5));label("R"+nc(it.radius).trimEnd('.'),pt+Offset(18.dp.toPx(),-28.dp.toPx()),Chalk)
        }
    }
}
