package com.laura.decktakeoff

import android.graphics.Paint
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.HorizontalDivider
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.unit.dp
import kotlin.math.min

@Composable fun Plan(s:Store) {
    val d=s.draft
    Panel {
        Canvas(Modifier.fillMaxWidth().aspectRatio(1.34f)) {
            val w=size.width
            val h=size.height
            val unit=w/330
            val ink=Color(0xFF384D64)
            val grid=Color(0xFFECEEEB)
            repeat(29) { n ->
                val u=n*12*unit
                drawLine(grid,Offset(u,0f),Offset(u,h),unit*0.6f)
                drawLine(grid,Offset(0f,u),Offset(w,u),unit*0.6f)
            }
            val scale=min((w-43*unit)/d["length"],(h-50*unit)/d["width"])
            val dx=d["length"]*scale
            val dy=d["width"]*scale
            val x=(w-dx)/2+12*unit
            val y=(h-dy)/2+10*unit
            fun dimension(span:Float,value:String) {
                val paint=Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    textSize=12*unit; textAlign=Paint.Align.CENTER; color=ink.toArgb(); isFakeBoldText=true
                }
                val margin=paint.measureText(value)/2+6*unit
                val mid=span/2
                if(mid>margin) {
                    drawLine(ink,Offset.Zero,Offset(mid-margin,0f),unit)
                    drawLine(ink,Offset(mid+margin,0f),Offset(span,0f),unit)
                    for(p in listOf(0f,span)) {
                        drawLine(ink,Offset(p,-7*unit),Offset(p,15*unit),unit)
                        drawLine(ink,Offset(p-5*unit,5*unit),Offset(p+5*unit,-5*unit),1.6f*unit)
                    }
                }
                drawContext.canvas.nativeCanvas.drawText(value,mid,4*unit,paint)
            }
            translate(x,y-18*unit) { dimension(dx,d.dim(d["length"])) }
            translate(x-18*unit,y+dy) { rotate(-90f,Offset.Zero) { dimension(dy,d.dim(d["width"])) } }
            translate(x,y) {
                fun block(a:Float,b:Float,width:Float,height:Float,c:Color,stroke:Color=ink) {
                    val pos=if(d.rotated) Offset(b,a) else Offset(a,b)
                    val rect=if(d.rotated) Size(height,width) else Size(width,height)
                    drawRect(c,pos,rect)
                    drawRect(stroke,pos,rect,style=Stroke(unit*0.85f))
                }
                val run=d.run*scale
                val dep=d.depth*scale
                val t=min((4+d["joist"])*unit,run/d.joists*0.5f)
                repeat(d.joists) {
                    block(min(it*d["spacing"]*INCH*scale,run-t),0f,t,dep,Color(0xFFD4DDE6))
                }
                block(0f,dep-3*unit,run,3*unit,Color(0xFFCED8E2))
                val board=(d["boardWidth"]+d["gap"])*scale
                repeat(d.rows) {
                    if(it*board<dep*0.31f) block(0f,it*board,run,min(board,dep-it*board),
                        if(it%2==0) Color(0xFFE7AC6D) else Color(0xFFDB9356),Color(0xFF945021))
                }
                val side=min((if(d["post"]==1) 13 else 10)*unit,min(dep/d.beamRows,run/d.supports)*0.6f)
                repeat(d.beamRows) { row ->
                    val cy=dep*(row+0.8f)/d.beamRows
                    val bh=min(side*0.65f,(3+d["ply"]*2)*unit)
                    block(0f,cy-bh/2,run,bh,ink)
                    repeat(d.supports) {
                        val cx=run*(0.04f+it*0.92f/(d.supports-1))
                        block(cx-side/2,cy-side/2,side,side,Color(0xFF21654D))
                        val center=if(d.rotated) Offset(cy,cx) else Offset(cx,cy)
                        for(sign in listOf(1,-1)) {
                            val offset=Offset(side*0.34f,side*0.34f*sign)
                            drawLine(white,center-offset,center+offset,unit)
                        }
                    }
                }
            }
        }
        HorizontalDivider(color=edge)
        Row(Modifier.fillMaxWidth().padding(vertical=9.dp),Arrangement.SpaceBetween) {
            listOf("boards","joists","beam","posts").forEachIndexed { i,k ->
                Label("■ "+s.t(k),11,true,listOf(cedar,muted,slate,pine)[i],Modifier.weight(1f,fill=false))
            }
        }
    }
}
