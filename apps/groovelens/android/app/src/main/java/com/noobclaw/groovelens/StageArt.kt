package com.noobclaw.groovelens

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*
import kotlin.math.*

val midnight = Color(0xFF07041A)
val panel = Color(0xFF1A132C)
val panelLight = Color(0xFF241A39)
val edge = Color(0xFF544760)
val lavender = Color(0xFFBEAEF9)
val muted = Color(0xFFCEC4DC)
val pink = Color(0xFFFF3DCF)
val violet = Color(0xFF7B5CFF)
val neon = listOf(0xFFFF6B3D,0xFFFFD23F,0xFF4CC9F0,0xFF9B8CFF,0xFF3DDC97,0xFFFF4D8D).map { Color(it) }
private val palettes = listOf(neon,
    listOf(0xFFF08A4B,0xFFF2C14E,0xFFE9DCC9,0xFFC97C5D,0xFF9FB38B,0xFFD9A5B3).map { Color(it) },
    listOf(0xFFFFB13B,0xFFF4F1EA,0xFF7FD1FF,0xFFB9B4FF,0xFF8EE3B8,0xFFFF8FB1).map { Color(it) },
    listOf(0xFFFF7A2F,0xFFFFC21A,0xFF29B6F6,0xFF7B5CFF,0xFF22C58B,0xFFFF4F8B).map { Color(it) })
val pieceNames = listOf(R.string.kick,R.string.snare,R.string.hat,R.string.tom,R.string.ride,R.string.crash)
val skinNames = listOf(R.string.neon,R.string.vintage,R.string.studio,R.string.arcade)
@Composable fun label(id: Int,vararg args: Any) = if (args.isEmpty()) stringResource(id) else stringResource(id,*args)
@Composable fun Txt(text: String,size: Int = 14,color: Color = Color.White,bold: Boolean = false,mono: Boolean = false) {
    Text(text,color = color,fontSize = size.sp,lineHeight = (size*1.24f).sp,
        fontWeight = if (bold) FontWeight.Bold else FontWeight.Normal,fontFamily = if (mono) FontFamily.Monospace else FontFamily.SansSerif)
}
fun Modifier.glass(radius: Int = 16, fill: Color = panel): Modifier {
    val shape = RoundedCornerShape(radius.dp)
    return this.clip(shape).background(fill).border(.75.dp,edge,shape)
}
@Composable fun CardBox(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Column(modifier.fillMaxWidth().glass().padding(12.dp),verticalArrangement = Arrangement.spacedBy(8.dp),content = content)
}
@Composable fun Action(text: String,modifier: Modifier = Modifier,onClick: () -> Unit) {
    Box(modifier.glass(14,panelLight).clickable(onClick = onClick).heightIn(min = 48.dp).padding(horizontal = 10.dp,vertical = 4.dp),
        contentAlignment = Alignment.Center) { Txt(text,14,lavender,true) }
}
@Composable fun Heading(title: String,tail: String = "",click: (() -> Unit)? = null) {
    Row(Modifier.fillMaxWidth(),verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.weight(1f)) { Txt(title,20,bold = true) }
        if (tail.isNotEmpty()) Box(if (click != null) Modifier.clickable(onClick = click).padding(6.dp) else Modifier) { Txt(tail,12,muted) }
    }
}
@Composable fun WaveBadge(modifier: Modifier = Modifier) {
    Canvas(modifier) {
        val c = center; val h = size.height; val r = h*.41f
        scale(2.3f,1f,c) { drawCircle(Brush.radialGradient(listOf(violet.copy(.63f),Color.Transparent),c,h*.58f),h*.58f,c) }
        rotate(-16f,c) { drawOval(lavender.copy(.7f),Offset(c.x-r*2.12f,c.y-r*.56f),Size(r*4.24f,r*1.12f),style = Stroke(1.dp.toPx())) }
        for (i in 0..17) {
            val x = c.x+sin(i*854.2).toFloat()*r*2.2f
            val y = c.y+cos(i*69.23).toFloat()*r*.86f
            drawCircle(lavender.copy(.8f),if (i%4==0) 1.5.dp.toPx() else .6.dp.toPx(),Offset(x,y))
        }
        drawCircle(panel,r,c); drawCircle(lavender.copy(.65f),r,c,style = Stroke(1.dp.toPx()))
        drawCircle(edge,r*.91f,c,style = Stroke(.6.dp.toPx()))
        repeat(36) { i -> rotate(i*10f,c) { drawLine(lavender.copy(.65f),Offset(c.x,c.y-r*.86f),Offset(c.x,c.y-r*.82f),1f) } }
        neon.forEachIndexed { i,color ->
            val x = c.x+(i-2.5f)*r*.21f
            val half = r*listOf(.11f,.22f,.36f,.29f,.18f,.10f)[i]
            drawLine(color,Offset(x,c.y-half),Offset(x,c.y+half),r*.103f,StrokeCap.Round)
            drawArc(color,188f+i*10,9f,false,Offset(c.x-r,c.y-r),Size(r*2,r*2),style = Stroke(2.dp.toPx()))
        }
    }
}
@Composable fun Cover(modifier: Modifier) {
    Canvas(modifier.clip(RoundedCornerShape(9.dp))) {
        drawRect(Brush.linearGradient(listOf(Color(0xFFFFCBDD),lavender,Color(0xFF53417E))))
        repeat(12) { drawCircle(midnight.copy(.82f),size.width*(.08f+it*.069f),Offset(size.width*.62f,size.height*.82f),style = Stroke(size.width*.038f)) }
    }
}
@Composable fun Logo() {
    Canvas(Modifier.size(23.dp)) {
        for (i in 0..2) {
            val x = size.width*(.13f+i*.32f); val y = size.height*listOf(.56f,.23f,.39f)[i]
            val path = Path().apply { moveTo(x,y); relativeLineTo(size.width*.23f,0f); relativeLineTo(-size.width*.12f,size.height*.5f); relativeLineTo(-size.width*.23f,0f); close() }
            drawPath(path,lavender)
        }
    }
}
@Composable fun Highway(chart: Chart, clock: () -> Double, mirror: Boolean, skin: Int, modifier: Modifier, burst: () -> Pair<Int,Double>? = { null }) {
    val colors = palettes[skin.coerceIn(palettes.indices)]
    val paint = remember { Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = Typeface.MONOSPACE; textAlign = Paint.Align.CENTER; isFakeBoldText = true } }
    Canvas(modifier.clip(RoundedCornerShape(10.dp))) {
        val w = size.width; val h = size.height
        val now = clock()
        val top = h*.14f; val line = h*.82f
        val sky = listOf(Color(0xFF22113A),Color(0xFF352216),Color(0xFF202630),Color(0xFF341541))[skin.coerceIn(0,3)]
        drawRect(Brush.verticalGradient(listOf(sky,midnight)))
        scale(2.5f,.58f,Offset(w/2,top)) {
            drawCircle(Brush.radialGradient(listOf(lavender.copy(.54f),Color.Transparent),Offset(w/2,top),w*.175f),w*.175f,Offset(w/2,top))
        }
        repeat(37) { i -> drawCircle(lavender.copy(.58f),(.4f+i%2*.3f).dp.toPx(),Offset(w*((i*73%101)/101f),h*((i*23%67)/140f))) }
        fun x(lane: Float,depth: Float) = w*(.5f+(lane/6f-.5f)*(.32f+.89f*depth))
        fun y(depth: Float) = top+(line-top)*depth
        for (lane in 0..5) {
            val color = colors[if (mirror) 5-lane else lane]
            val p = Path().apply { moveTo(x(lane.toFloat(),0f),top); lineTo(x(lane+1f,0f),top); lineTo(x(lane+1f,1.14f),y(1.14f)); lineTo(x(lane.toFloat(),1.14f),y(1.14f)); close() }
            drawPath(p,color.copy(.19f)); drawPath(p,color.copy(.56f),style = Stroke(.8.dp.toPx()))
        }
        for (d in listOf(0f,.1f,.24f,.46f,.72f,1.12f)) drawLine(lavender.copy(.32f),Offset(x(0f,d),y(d)),Offset(x(6f,d),y(d)),1.dp.toPx())
        val horizon = 60/chart.bpm*4
        val startTick = chart.tick(now-.14)
        val endTick = chart.tick(now+horizon)
        var index = chart.hits.binarySearchBy(startTick) { it.tick }.let { if (it < 0) -it-1 else it }
        while (index > 0 && chart.hits[index-1].tick >= startTick) index--
        while (index < chart.hits.size) {
            val hit = chart.hits[index++]
            if (hit.tick > endTick) break
            val d = (1-(chart.time(hit.tick)-now)/horizon).coerceIn(0.0,1.09).pow(1.6).toFloat()
            val lane = if (mirror) 5-hit.piece.ordinal else hit.piece.ordinal
            val color = colors[hit.piece.ordinal]
            val left = Offset(x(lane+.2f,d),y(d)); val right = Offset(x(lane+.8f,d),y(d))
            val thickness = (1.5f+3*d).dp.toPx()
            drawLine(color.copy(.35f),left,right,thickness*2.2f,StrokeCap.Round)
            drawLine(color,left,right,thickness,StrokeCap.Round)
            drawLine(Color.White.copy(.7f),left,right,thickness*.27f,StrokeCap.Round)
        }
        drawLine(pink.copy(.25f),Offset(0f,line),Offset(w,line),8.dp.toPx())
        drawLine(Color(0xFFE8CDFA),Offset(0f,line),Offset(w,line),2.dp.toPx())
        burst()?.let { (lane,age) -> if (age in 0.0..0.32) {
            val cx = w*((if (mirror) 5-lane else lane)+.5f)/6
            for (i in 0..15) {
                val angle = i*PI/8; val distance = age.toFloat()*160.dp.toPx()
                drawCircle(colors[lane].copy((1-age/.32).toFloat()),2.dp.toPx(),Offset(cx+cos(angle).toFloat()*distance,line+sin(angle).toFloat()*distance))
            }
        } }
        for (lane in 0..5) {
            val i = if (mirror) 5-lane else lane
            val cx = (lane+.5f)*w/6; val labelW = w*.098f
            val origin = Offset(cx-labelW/2,h*.87f); val box = Size(labelW,h*.097f)
            drawRoundRect(midnight,origin,box,CornerRadius(4.dp.toPx()))
            drawRoundRect(colors[i].copy(.8f),origin,box,CornerRadius(4.dp.toPx()),style = Stroke(.7.dp.toPx()))
            paint.color = colors[i].toArgb(); paint.textSize = min(h*.065f,12.dp.toPx())
            drawContext.canvas.nativeCanvas.drawText(Piece.entries[i].label,cx,h*.944f,paint)
        }
    }
}
@Composable fun Staff(chart: Chart, firstBar: Int, bars: Int, cursor: () -> Int?,modifier: Modifier) {
    val notes = remember(chart,firstBar,bars) { chart.hits.filter { it.bar in firstBar until firstBar+bars } }
    Canvas(modifier.glass(8,Color(0xFF100C20)).padding(4.dp)) {
        drawStaff(drawContext.canvas.nativeCanvas,size.width,size.height,firstBar,bars,notes,cursor(),false)
    }
}
