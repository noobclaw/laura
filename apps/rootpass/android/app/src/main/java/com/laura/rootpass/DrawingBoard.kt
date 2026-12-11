package com.laura.rootpass

import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.Path
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.laura.rootpass.core.OffsetResult
import kotlin.math.*

@Composable fun OffsetDiagram(result: OffsetResult, w: Workshop, rolling: Boolean, rise: Double, roll: Double) {
    var yaw by remember { mutableDoubleStateOf(0.62) }
    var pitch by remember { mutableDoubleStateOf(0.4) }
    val gesture = if (rolling) Modifier.pointerInput(Unit) {
        detectDragGestures { change, drag ->
            change.consume()
            yaw += drag.x / 160
            pitch = (pitch + drag.y / 220).coerceIn(-1.3, 1.3)
        }
    } else Modifier
    val desc = "Offset ${w.length(result.offset)} · Run ${w.length(result.run)} · Travel ${w.length(result.travel)}"
    Canvas(Modifier.fillMaxWidth().height(161.dp).then(gesture).semantics { contentDescription = desc }) {
        val c = drawContext.canvas.nativeCanvas
        val scale = min(size.width / 360f, size.height / 160f)
        c.save()
        c.translate((size.width - 360f * scale) / 2, (size.height - 160f * scale) / 2)
        c.scale(scale, scale)
        val ink = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0xFF46545C.toInt(); strokeWidth = 0.65f }
        for (x in 0..360 step 18) for (y in 6..155 step 18) c.drawCircle(x.toFloat(), y.toFloat(), 0.55f, ink)
        fun line(x: Float, y: Float, u: Float, v: Float) = c.drawLine(x, y, u, v, ink)
        val blue = Sky.toArgb()
        if (rolling) {
            val corners = (0..7).map { i ->
                val x = if (i and 1 == 0) 0.0 else result.run
                val y = if (i and 2 == 0) 0.0 else roll
                val z = if (i and 4 == 0) 0.0 else rise
                Pair(x * cos(yaw) - y * sin(yaw), (x * sin(yaw) + y * cos(yaw)) * sin(pitch) - z * cos(pitch))
            }
            val minX = corners.minOf { it.first }; val maxX = corners.maxOf { it.first }
            val minY = corners.minOf { it.second }; val maxY = corners.maxOf { it.second }
            val factor = min(195.0 / (maxX - minX).coerceAtLeast(0.001), 112.0 / (maxY - minY).coerceAtLeast(0.001))
            fun x(i: Int) = (115 + (corners[i].first - (maxX + minX) / 2) * factor).toFloat()
            fun y(i: Int) = (80 + (corners[i].second - (maxY + minY) / 2) * factor).toFloat()
            ink.color = Chalk.toArgb()
            for (i in 0..7) for (bit in listOf(1, 2, 4)) if (i and bit == 0) line(x(i), y(i), x(i or bit), y(i or bit))
            ink.color = blue; ink.strokeWidth = 2f
            ink.pathEffect = DashPathEffect(floatArrayOf(5f, 3f), 0f)
            line(x(0), y(0), x(7), y(7))
            val labels = listOf("Rise" to rise, "Roll" to roll, "True Offset" to result.offset)
            labels.forEachIndexed { i, (key, n) ->
                c.drawText(key, 226f, 23f + i * 45, labelPaint(11f, blue))
                c.drawText(w.length(n), 226f, 41f + i * 45, labelPaint(15f, Chalk.toArgb(), true))
            }
        } else {
            val factor = min(117.0 / result.run.coerceAtLeast(0.001), 103.0 / result.offset)
            val run = (factor * result.run).toFloat()
            val high = (factor * result.offset).toFloat()
            val ax = 68f; val ay = 129f; val bx = ax + run; val by = ay - high
            val axis = Path().apply {
                moveTo(15f, ay); lineTo(ax - 10, ay)
                quadTo(ax, ay, ax + run * 0.09f, ay - high * 0.09f)
                lineTo(bx - run * 0.09f, by + high * 0.09f)
                quadTo(bx, by, bx + 11, by); lineTo(263f, by)
            }
            ink.style = Paint.Style.STROKE; ink.strokeJoin = Paint.Join.ROUND
            ink.color = Chalk.toArgb(); ink.strokeWidth = 19f; c.drawPath(axis, ink)
            ink.color = Ink.toArgb(); ink.strokeWidth = 16f; c.drawPath(axis, ink)
            ink.color = Chalk.toArgb(); ink.strokeWidth = 1.4f
            line(15f, ay - 9, 15f, ay + 9); line(263f, by - 9, 263f, by + 9)
            ink.pathEffect = DashPathEffect(floatArrayOf(5f, 4f), 0f); ink.color = blue
            c.drawPath(axis, ink)
            ink.color = 0xFF839198.toInt(); ink.strokeWidth = 0.7f
            line(bx, by + 11, bx, 151f)
            ink.pathEffect = null
            line(ax, ay + 9, ax, 154f); line(ax, ay, 291f, ay); line(263f, by, 291f, by)
            ink.color = blue
            line(284f, by, 284f, ay); line(ax, 151f, bx, 151f)
            fun tick(x: Float, y: Float) = line(x - 3, y + 4, x + 3, y - 4)
            tick(284f, by); tick(284f, ay); tick(ax, 151f); tick(bx, 151f)
            val small = labelPaint(11f, Chalk.toArgb())
            val large = labelPaint(15f, Chalk.toArgb(), true)
            c.drawText("Offset", 291f, (by + ay) / 2 - 2, small)
            c.drawText(w.length(result.offset), 291f, (by + ay) / 2 + 15, large)
            val runText = "Run ${w.length(result.run)}"
            val center = (ax + bx) / 2
            val tw = small.measureText(runText)
            c.drawRect(center - tw / 2 - 3, 143f, center + tw / 2 + 3, 159f, Paint().apply { color = Ink.toArgb() })
            c.drawText(runText, center - tw / 2, 155f, small)
            c.save()
            c.rotate(-Math.toDegrees(atan2(high.toDouble(), run.toDouble())).toFloat(), center, (ay + by) / 2)
            small.textAlign = Paint.Align.CENTER; large.textAlign = Paint.Align.CENTER
            c.drawText("Travel", center, (ay + by) / 2 - 30, small)
            c.drawText(w.length(result.travel), center, (ay + by) / 2 - 14, large)
            c.restore()
        }
        c.restore()
    }
}
