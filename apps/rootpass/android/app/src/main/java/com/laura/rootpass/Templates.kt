package com.laura.rootpass

import android.app.Activity
import android.widget.Toast
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.*
import com.laura.rootpass.core.*
import com.laura.rootpass.print.*
import java.util.Locale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

@Composable fun Templates(activity: Activity, w: Workshop, pro: Boolean, paywall: () -> Unit) {
    val ids = listOf(R.string.cope, R.string.hole, R.string.miter, R.string.lateral)
    val names = ids.map { t(it) }
    val kind = Kind.valueOf(w.get("kind", "COPE"))
    val branch = Pipes.get(w.get("branch", "4"))
    val header = Pipes.get(w.get("header", "4"))
    val schedule = w.get("branchWall", "STD").takeIf { it in branch.walls } ?: "STD"
    val on = w.get("fit", "on") == "on"
    val angleKey = "templateAngle.$kind"
    val angle = w.number(angleKey, if (kind == Kind.LATERAL) 45.0 else 90.0)
    val joints = w.number("joints", 1.0).toInt()
    val curve = remember(kind, branch, header, angle, on, schedule, joints) {
        TemplateGeometry.curve(kind, branch, header, angle, on, schedule, joints)
    }
    val letter = w.get("paper", if (Locale.getDefault().country in listOf("US", "CA", "MX", "PH")) "Letter" else "A4") == "Letter"
    val pages = curve?.let { Pages(it, if (letter) Sheet.Letter else Sheet.A4) }
    val legend = Legend(names[kind.ordinal] + " · ${branch.name}″ " +
        (if (kind == Kind.MITER) "× $joints" else " / ${header.name}″ · " + t(if (on) R.string.set_on else R.string.set_in) + " $schedule") +
        " · $angle°", t(if (kind == Kind.HOLE) R.string.hole_note else R.string.end_note),
        t(R.string.edge_note), t(R.string.calibrate), t(R.string.align))
    val error = t(R.string.print_error)
    val scope = rememberCoroutineScope()
    var exporting by remember { mutableStateOf(false) }
    fun output(print: Boolean) {
        if (pages == null) return
        if (!pro && (!branch.freePrint || (kind == Kind.HOLE && !header.freePrint))) { paywall(); return }
        if (exporting) return
        scope.launch {
            exporting = true
            try {
                if (print) PaperOutput.print(activity, pages, legend) else PaperOutput.export(activity, pages, legend)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                Toast.makeText(activity, error, Toast.LENGTH_LONG).show()
            } finally {
                exporting = false
            }
        }
    }
    var edit by rememberSaveable { mutableStateOf("") }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Heading(t(R.string.wrap))
        Select(t(R.string.templates), names[kind.ordinal], names) { w.put("kind", Kind.entries[names.indexOf(it)].name) }
        if (curve != null) {
            Surface(shape = TileShape, color = Ink, contentColor = Chalk) {
                Column(Modifier.padding(16.dp)) {
                    Text("1:1  /  PDF     ·     ${names[kind.ordinal]}")
                    CurvePreview(curve)
                    Text("${w.length(curve.width)}   ×   ${w.length(curve.height)}    ·    ${pages?.count} ▤")
                }
            }
        } else Note(t(R.string.invalid_size))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(Modifier.weight(1f)) { Select(t(R.string.branch) + " · NPS", branch.name, Pipes.all.map { it.name }) { w.put("branch", it) } }
            if (kind != Kind.MITER) Box(Modifier.weight(1f)) {
                Select(t(R.string.header) + " · NPS", header.name, Pipes.all.map { it.name }) { w.put("header", it) }
            }
        }
        FieldTile(t(if (kind == Kind.MITER) R.string.angle else R.string.between), "$angle°", Modifier.fillMaxWidth()) { edit = "angle" }
        if (kind == Kind.MITER) FieldTile(t(R.string.joints), "$joints", Modifier.fillMaxWidth()) { edit = "joints" }
        else {
            val fits = listOf(t(R.string.set_on), t(R.string.set_in))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Box(Modifier.weight(1f)) { Select(t(R.string.fit), fits[if (on) 0 else 1], fits) { w.put("fit", if (it == fits[0]) "on" else "in") } }
                if (on) Box(Modifier.weight(1f)) { Select(t(R.string.wall), schedule, branch.walls.keys.toList()) { w.put("branchWall", it) } }
            }
        }
        Select(t(R.string.paper), if (letter) "Letter" else "A4", listOf("Letter", "A4")) { w.put("paper", it) }
        Note(t(R.string.free_range))
        Primary(t(R.string.print_sheet), { output(true) }, icon = "ruler", enabled = curve != null && !exporting)
        OutlinedButton({ output(false) }, enabled = curve != null && !exporting, modifier = Modifier.fillMaxWidth().heightIn(min = target())) { Text(t(R.string.pdf)) }
        Note(t(R.string.calibrate))
    }
    if (edit.isNotEmpty()) EntryPad(w, if (edit == "angle") angleKey else "joints", t(if (edit == "angle") R.string.angle else R.string.joints),
        if (edit == "angle") angle else joints.toDouble(), false, allowed = {
            if (edit == "joints") it >= 1 && it == it.toInt().toDouble()
            else if (kind == Kind.MITER) it > 0 && it < 180 else it in 15.0..90.0
        }, close = { edit = "" }) { w.put(if (edit == "angle") angleKey else "joints", it.toString()); edit = "" }
}

@Composable fun CurvePreview(curve: Curve) {
    Canvas(Modifier.fillMaxWidth().height(148.dp).padding(8.dp)) {
        val factor = minOf(size.width / curve.width.toFloat(), size.height * 0.8f / curve.height.toFloat().coerceAtLeast(0.001f))
        val left = (size.width - factor * curve.width.toFloat()) / 2
        val top = (size.height - factor * curve.height.toFloat()) / 2
        val path = Path()
        curve.points.forEachIndexed { i, p ->
            val x = left + p.x.toFloat() * factor; val y = top + p.y.toFloat() * factor
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        val waste = Path().apply { addPath(path)
            if (!curve.hole) { lineTo(size.width - left, 0f); lineTo(left, 0f) }; close()
        }
        drawPath(waste, Color(0xFF35434D))
        for (i in 0..4) {
            val x = left + curve.width.toFloat() * factor * i / 4
            drawLine(Sky, Offset(x, 0f), Offset(x, size.height), pathEffect = PathEffect.dashPathEffect(floatArrayOf(5f, 6f)))
        }
        drawPath(path, Chalk, style = Stroke(2.dp.toPx()))
    }
}
