package com.laura.quiltcut

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size as DrawSize
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.res.imageResource
import androidx.compose.ui.unit.*

@Composable fun Quilt(p:Project,tiles:List<Tile>) {
    val flowers=ImageBitmap.imageResource(R.drawable.flowers)
    Canvas(Modifier.fillMaxWidth().height((305*p.h/p.w).coerceIn(150.0,420.0).dp)) {
        val scale=minOf((size.width-16)/p.w,(size.height-16)/p.h)
        val w=(p.w*scale).toFloat()
        val h=(p.h*scale).toFloat()
        translate((size.width-w)/2,(size.height-h)/2) {
            drawRect(Linen,size=DrawSize(w,h))
            for(tile in tiles) {
                val b=tile.b
                val a=palette[p.fabrics[b.a].color]
                val bg=palette[p.fabrics[b.b].color]
                val width=(b.w*scale).toFloat()
                val height=(b.h*scale).toFloat()
                translate((tile.x*scale).toFloat(),(tile.y*scale).toFloat()) {
                    drawRect(if(b.paired) bg else a,size=DrawSize(width,height))
                    fun triangle(x:Float,y:Float,x2:Float,y2:Float,x3:Float,y3:Float,c:Color) {
                        drawPath(Path().apply {moveTo(x,y);lineTo(x2,y2);lineTo(x3,y3);close()},c)
                    }
                    fun hour(x:Float,y:Float,d:Float,vertical:Boolean) {
                        rotate(if(vertical)90f else 0f,Offset(x+d/2,y+d/2)) {
                            triangle(x,y,x,y+d,x+d/2,y+d/2,a)
                            triangle(x+d,y,x+d,y+d,x+d/2,y+d/2,a)
                        }
                    }
                    val d=width/3
                    when(b.type) {
                        "panel" -> {
                            drawImage(flowers,dstSize=IntSize(width.toInt().coerceAtLeast(1),height.toInt().coerceAtLeast(1)))
                            drawRect(Indigo,size=DrawSize(width,height),style=Stroke(2.dp.toPx()))
                        }
                        "star" -> {
                            hour(d,0f,d,false);hour(d,d*2,d,false);hour(0f,d,d,true);hour(2*d,d,d,true)
                            drawRect(a,Offset(d,d),DrawSize(d,d))
                        }
                        "nine" -> for(i in 0..8 step 2) drawRect(a,Offset((i%3)*d,(i/3)*d),DrawSize(d,d))
                        "hst" -> triangle(0f,0f,0f,height,width,height,a)
                        "qst" -> hour(0f,0f,width,false)
                        "geese" -> triangle(0f,height,width/2,0f,width,height,a)
                    }
                    drawRect(Indigo.copy(alpha=.26f),size=DrawSize(width,height),style=Stroke(1f))
                }
            }
            drawRect(Indigo,size=DrawSize(w,h),style=Stroke(5.dp.toPx()))
            drawRect(Linen,size=DrawSize(w,h),style=Stroke(1.dp.toPx(),pathEffect=PathEffect.dashPathEffect(floatArrayOf(7f,6f))))
        }
    }
}
@Composable fun Diagram(rows:List<RowCut>,wof:Double,color:Color) {
    Canvas(Modifier.fillMaxWidth().height((rows.size*19).dp)) {
        val dy=19.dp.toPx()
        rows.forEachIndexed { i,r->
            val dx=(size.width*r.size.w/wof).toFloat()
            val total=(size.width*r.width/wof).toFloat()
            val y=i*dy
            drawRect(Sage.copy(alpha=.24f),Offset(0f,y),DrawSize(total,dy-4))
            repeat(r.n) { x-> drawRect(color,Offset(dx*x,y),DrawSize((dx-2).coerceAtLeast(.2f),dy-4)) }
            clipRect(dx*r.n,y,total,y+dy-4) {
                var x=dx*r.n-dy
                while(x<total) { drawLine(Sage,Offset(x,y+dy),Offset(x+dy,y),2f);x+=10f }
            }
        }
    }
}
