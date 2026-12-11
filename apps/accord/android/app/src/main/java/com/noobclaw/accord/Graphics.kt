package com.noobclaw.accord

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.*
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.roundToInt

@Composable fun Bottle(modifier: Modifier, proportions: List<Double> = listOf(0.33, 0.33, 0.34)) {
    Canvas(modifier) {
        val c = drawContext.canvas.nativeCanvas
        val scale = minOf(size.width / 120f, size.height / 180f)
        c.save()
        c.translate((size.width - 120 * scale) / 2, (size.height - 180 * scale) / 2)
        c.scale(scale, scale)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        fun paint(hex: String) { p.color = android.graphics.Color.parseColor(hex); p.style = Paint.Style.FILL }
        fun polygon(points: FloatArray): android.graphics.Path {
            val path = android.graphics.Path()
            path.moveTo(points[0], points[1])
            for (i in 2 until points.size step 2) path.lineTo(points[i], points[i + 1])
            path.close()
            return path
        }
        paint("#C9B894")
        c.drawOval(7f, 171f, 113f, 177f, p)
        val glass = polygon(floatArrayOf(38f,42f,82f,42f,82f,47f,101f,57f,108f,67f,108f,157f,
            100f,169f,20f,169f,12f,158f,12f,67f,20f,57f,38f,47f))
        paint("#F6EDD8"); c.drawPath(glass,p)
        paint("#695944"); p.style = Paint.Style.STROKE; p.strokeWidth = 1.2f; c.drawPath(glass,p)
        val inner = polygon(floatArrayOf(19f,67f,25f,60f,43f,50f,77f,50f,95f,60f,101f,67f,101f,154f,95f,162f,25f,162f,19f,155f))
        c.save(); c.clipPath(inner)
        paint("#EADFC9"); c.drawPath(inner,p)
        val total = proportions.sum()
        var bottom = 163f
        for (i in 2 downTo 0) {
            val top = bottom - (if (total > 0) proportions[i] / total * 80 else 0.0).toFloat()
            p.color = layers[i].toArgb(); c.drawRect(18f, top,102f,bottom,p); bottom = top
        }
        paint("#FDF6E4"); c.drawRect(24f,67f,25.4f,156f,p)
        c.restore()
        paint("#B19763"); c.drawRoundRect(35f,35f,85f,44f,2f,2f,p)
        paint("#433C2D"); c.drawRoundRect(32f,8f,88f,37f,3f,3f,p)
        paint("#AB9669"); c.drawRoundRect(33f,9f,87f,12f,2f,2f,p)
        for (i in 35..85 step 3) c.drawLine(i.toFloat(),14f,i.toFloat(),34f,p)
        paint("#F9F0D8"); c.drawRect(32f,100f,88f,130f,p)
        paint("#AE9870"); c.drawRect(34f,102f,86f,102.6f,p); c.drawRect(34f,127f,86f,127.5f,p)
        paint("#352B24"); p.textAlign = Paint.Align.CENTER; p.typeface = Typeface.SERIF; p.textSize = 13f
        c.drawText("Accord",60f,115f,p); p.textSize = 5f; c.drawText("E X T R A I T",60f,124f,p)
        c.restore()
    }
}

@Composable fun Timeline(mix: Mix) {
    var hour by rememberSaveable { mutableIntStateOf(4) }
    val samples = remember(mix) { (0..96).map { mix.remaining(it / 4.0) } }
    val shares = mix.wholeShares(hour.toDouble())
    val labels = listOf(tr("Top stamp"), tr("Heart stamp"), tr("Base stamp"))
    val pen = textInk
    val grid = rule
    val desc = tr("Evaporation timeline")
    Panel {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { Heading(desc) }
            Small(tr("Illustrative model"))
        }
        Small(tr("Remaining material (initial = 100%)"))
        Spacer(Modifier.height(6.dp))
        Canvas(Modifier.fillMaxWidth().height(117.dp).semantics {
            contentDescription = desc
            stateDescription = "${hour}h · " + labels.indices.joinToString { labels[it] + " " + shares[it] + "%" }
            progressBarRangeInfo = ProgressBarRangeInfo(hour.toFloat(), 0f..24f, 23)
            setProgress { hour = it.roundToInt().coerceIn(0,24); true }
        }.pointerInput(Unit) {
            awaitEachGesture {
                val start = awaitFirstDown()
                val left = 31.dp.toPx()
                fun at(x: Float) = (24 * (x - left) / (size.width - left - 7.dp.toPx()).coerceAtLeast(1f)).roundToInt().coerceIn(0,24)
                hour = at(start.position.x)
                do {
                    val event = awaitPointerEvent()
                    val touch = event.changes.first()
                    hour = at(touch.position.x)
                    touch.consume()
                } while (touch.pressed)
            }
        }) {
            val left = 31.dp.toPx(); val right = size.width - 7.dp.toPx()
            val top = 9.dp.toPx(); val bottom = size.height - 21.dp.toPx()
            val h = bottom - top
            val denom = mix.pure.takeIf { it > 0 } ?: 1.0
            val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                textSize = 9.sp.toPx(); typeface = Typeface.MONOSPACE; color = pen.toArgb()
            }
            for (i in 0..2) {
                val y = bottom - i * h / 2
                drawLine(grid, Offset(left,y), Offset(right,y), 1.dp.toPx())
                p.textAlign = Paint.Align.RIGHT
                drawContext.canvas.nativeCanvas.drawText((i * 50).toString(), left - 6.dp.toPx(), y + 3.dp.toPx(),p)
            }
            fun x(i: Int) = left + (right - left) * i / 96
            fun y(i: Int, layer: Int) = bottom - (samples[i].drop(layer).sum() / denom).toFloat() * h
            for (layer in 2 downTo 0) {
                val area = Path().apply {
                    moveTo(left,y(0,layer))
                    for (i in 1..96) lineTo(x(i),y(i,layer))
                    for (i in 96 downTo 0) lineTo(x(i),y(i,layer+1))
                    close()
                }
                drawPath(area,layers[layer])
            }
            val cx = x(hour * 4)
            drawLine(pen,Offset(cx,top),Offset(cx,bottom),1.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(4f,4f)))
            drawCircle(Color.White,4.dp.toPx(),Offset(cx,y(hour*4,0)))
            drawCircle(pen,3.dp.toPx(),Offset(cx,y(hour*4,0)))
            p.textAlign = Paint.Align.CENTER
            for (tick in (listOf(0,4,8,12,18,24).filter { kotlin.math.abs(it-hour) >= 2 } + hour)) {
                p.typeface = if (tick == hour) Typeface.DEFAULT_BOLD else Typeface.MONOSPACE
                val tx = x(tick*4).coerceIn(10.dp.toPx(),size.width-10.dp.toPx())
                drawContext.canvas.nativeCanvas.drawText("${tick}h",tx,size.height-5.dp.toPx(),p)
            }
        }
        Rule()
        Row(Modifier.fillMaxWidth().padding(top = 8.dp), horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically) {
            Text("${hour}h " + tr("Share"), fontFamily = mono, fontSize = 12.sp, fontWeight = FontWeight.Bold)
            labels.forEachIndexed { i, label ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("▪ ",color = layers[i]); Small(label)
                    Text(" ${shares[i]}%",fontSize = 14.sp,fontFamily = mono,fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}
