package com.laura.rootpass

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.*
import com.laura.rootpass.core.*
import org.json.JSONArray
import org.json.JSONObject

@Composable fun Workbench(w: Workshop, pro: Boolean, templates: () -> Unit, paywall: () -> Unit, jobs: () -> Unit) {
    val modes = listOf(R.string.offset, R.string.rolling, R.string.parallel, R.string.cope, R.string.elbow, R.string.fraction)
    var mode by rememberSaveable { mutableIntStateOf(0) }
    var expanded by rememberSaveable { mutableStateOf(false) }
    var edit by rememberSaveable { mutableStateOf("") }
    val pipe = Pipes.get(w.get("pipe", "4"))
    val schedule = w.get("schedule", "STD")
    fun openTemplate() {
        w.put("branch", pipe.name)
        if (Pipes.get(w.get("header", "4")).od < pipe.od) w.put("header", pipe.name)
        templates()
    }
    val angle = w.number("angle", 45.0)
    val rise = w.number("rise", 12.0)
    val roll = w.number("roll", 16.0)
    val offset = w.number("offset", 24.0)
    val gap = w.number("gap", w.number("defaultGap", 0.125))
    val takeout = w.number("takeout", 3.0)
    val spacing = w.number("spacing", 8.0)
    val radiusType = w.get("radius", "LR").takeIf { it in pipe.radii } ?: pipe.radii.keys.firstOrNull()
    val radius = pipe.radii[radiusType] ?: 0.0
    val result = if (mode == 1) Layout.rolling(rise, roll, angle) else Layout.simple(offset, angle)
    val cut = when (mode) {
        2 -> Layout.cutback(spacing, angle)
        4 -> Layout.takeout(radius, angle)
        5 -> w.number("fraction", 0.0)
        else -> result.cut(takeout, takeout, gap)
    }
    val modeLabel = t(modes[mode])
    val resultLabel = t(when (mode) { 2 -> R.string.cutback; 4 -> R.string.takeout; 5 -> R.string.fraction; else -> R.string.cut })
    val gapLabel = t(R.string.gap)
    val pipeText = "${pipe.name}″  $schedule"
    val angleText = angle.toBigDecimal().stripTrailingZeros().toPlainString() + "°"
    Column(Modifier.fillMaxSize()) {
        val scroll = rememberScrollState()
        Row(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surface).horizontalScroll(scroll)) {
            modes.forEachIndexed { i, id ->
                Column(Modifier.clickable {
                    if (i == 3) { w.put("kind", Kind.COPE.name); openTemplate() }
                    else { mode = i; if (i == 5) edit = "fraction" }
                }.heightIn(min = target()).padding(horizontal = 13.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    Box(Modifier.heightIn(min = target() - 3.dp), contentAlignment = Alignment.Center) {
                        Text((if (i == 3) "1:1 " else "") + t(id),
                            color = if (i == mode) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
                            fontWeight = if (i == mode) FontWeight.Bold else FontWeight.Normal)
                    }
                    if (i == mode) Spacer(Modifier.width(52.dp).height(3.dp).background(Blue))
                }
            }
        }
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Surface(color = Ink, contentColor = Chalk, shape = TileShape) {
                Column(Modifier.fillMaxWidth().padding(13.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(if (mode == 0) t(R.string.board) else modeLabel, Modifier.weight(1f), fontWeight = FontWeight.Bold)
                        Text("$pipeText   /   $angleText", fontFamily = FontFamily.Monospace, fontSize = 12.sp)
                    }
                    HorizontalDivider(color = Color(0xFF39444B))
                    if (mode in 0..1) {
                        OffsetDiagram(result, w, mode == 1, rise, roll)
                        if (mode == 1) Text(t(R.string.drag), color = Sky, fontSize = 12.sp)
                    } else if (mode == 2) {
                        for (i in 1..3) Text("N° $i     ${w.length((i - 1) * cut)}", fontFamily = FontFamily.Monospace)
                    } else if (mode == 4) {
                        val arcs = Layout.elbowArcs(radius, pipe.od, angle)
                        listOf(R.string.heel to arcs.heel, R.string.center to arcs.center,
                            R.string.throat to arcs.throat).forEach { (label, length) ->
                            Text("${t(label)}    ${if (radius == 0.0) "—" else w.length(length)}")
                        }
                    } else Text(w.get("tape").lines().takeLast(3).joinToString("\n"), color = Sky)
                    HorizontalDivider(color = Color(0xFF39444B))
                    Row(Modifier.fillMaxWidth().heightIn(min = 48.dp), verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(resultLabel, fontWeight = FontWeight.Bold)
                            if (mode in 0..1) Text("CUT", fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                        }
                        Text(if (mode == 4 && radius == 0.0) "—" else w.length(cut), fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold, fontSize = 32.sp)
                    }
                    if (mode in 0..1) {
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("LR ${t(R.string.measured)} 2 × ${w.length(takeout)}", fontSize = 12.sp)
                            Text("$gapLabel ${w.length(gap)}", fontSize = 12.sp)
                        }
                        if (cut <= 0) Text(t(R.string.excess), color = Sky)
                    }
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.weight(1f).heightIn(min = target()).clickable { expanded = !expanded },
                    contentAlignment = Alignment.CenterStart) {
                    Heading(t(R.string.parameters) + if (expanded) "  ▴" else "  ▾")
                }
                listOf(false, true).forEach { metric ->
                    Surface(onClick = { w.put("metric", if (metric) "1" else "0") }, shape = TileShape,
                        color = if (metric == w.metric) MaterialTheme.colorScheme.surface else MaterialTheme.colorScheme.surfaceVariant) {
                        Box(Modifier.heightIn(min = target()).padding(horizontal = 14.dp), contentAlignment = Alignment.Center) {
                            Text(t(if (metric) R.string.metric else R.string.imperial))
                        }
                    }
                }
            }
            val first = when (mode) { 1 -> "rise"; 2 -> "spacing"; 4 -> "radius"; 5 -> "fraction"; else -> "offset" }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                FieldTile(t(when (first) { "rise" -> R.string.rise; "spacing" -> R.string.spacing; "radius" -> R.string.takeouts
                    "fraction" -> R.string.fraction; else -> R.string.offset_value }),
                    when (first) { "rise" -> w.length(rise); "spacing" -> w.length(spacing); "radius" -> radiusType ?: "—"
                        "fraction" -> w.length(cut); else -> w.length(offset) }, Modifier.weight(1f)) { edit = first }
                FieldTile(t(R.string.angle), angleText, Modifier.weight(1f)) { edit = "angle" }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                FieldTile(t(R.string.size), pipeText, Modifier.weight(1f)) { edit = "pipe" }
                FieldTile(gapLabel, w.length(gap), Modifier.weight(1f)) { edit = "gap" }
            }
            if (mode == 1) FieldTile(t(R.string.roll), w.length(roll), Modifier.fillMaxWidth()) { edit = "roll" }
            if (expanded) {
                if (mode in 0..1) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        FieldTile("Run", w.length(result.run), Modifier.weight(1f)) { edit = "run" }
                        if (mode == 0) FieldTile("Travel", w.length(result.travel), Modifier.weight(1f)) { edit = "travel" }
                    }
                }
                if (mode in 0..1) FieldTile(t(R.string.measured) + " · " + t(R.string.takeout), w.length(takeout), Modifier.fillMaxWidth()) {
                    if (pro) edit = "takeout" else paywall()
                }
                OutlinedTextField(w.get("jobName"), { w.put("jobName", it.take(64)) }, singleLine = true,
                    label = { Text(t(R.string.job_name)) }, modifier = Modifier.fillMaxWidth())
                OutlinedButton(onClick = {
                    val records = JSONArray(w.get("jobs", "[]"))
                    if (!pro && records.length() >= 1) { paywall() }
                    else {
                        records.put(JSONObject().put("job", w.get("jobName").trim()).put("tool", mode).put("nps", pipe.name).put("schedule", schedule)
                            .put("angle", angle).put("length", cut).put("qty", 1).put("offset", result.offset)
                            .put("rise", rise).put("roll", roll).put("gap", gap).put("takeout", takeout)
                            .put("spacing", spacing).put("radius", radiusType ?: "—").put("time", System.currentTimeMillis()))
                        w.put("jobs", records.toString())
                        w.put("jobFilter", w.get("jobName").trim())
                        jobs()
                    }
                }, enabled = cut > 0, modifier = Modifier.fillMaxWidth().heightIn(min = target())) { Text(t(R.string.save_job)) }
            }
        }
        Column(Modifier.fillMaxWidth().padding(start = 12.dp, end = 12.dp, bottom = 12.dp),
            verticalArrangement = Arrangement.spacedBy(7.dp)) {
            Heading(t(R.string.wrap))
            Primary(t(R.string.make), { openTemplate() }, t(R.string.actual), "pdf")
        }
    }
    if (edit == "pipe" || edit == "radius") {
        AlertDialog(onDismissRequest = { edit = "" }, title = { Heading(t(R.string.size)) }, text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Select("NPS", pipe.name, Pipes.all.map { it.name }) {
                    w.put("pipe", it); if (schedule !in Pipes.get(it).walls) w.put("schedule", "STD")
                }
                if (edit == "pipe") Select(t(R.string.schedule), schedule, pipe.walls.keys.toList()) { w.put("schedule", it) }
                else Select(t(R.string.takeouts), radiusType ?: "—", pipe.radii.keys.toList()) { w.put("radius", it) }
            }
        }, confirmButton = { TextButton({ edit = "" }) { Text(t(R.string.done)) } })
    } else if (edit.isNotEmpty()) {
        val fields = mapOf("angle" to (R.string.angle to angle), "rise" to (R.string.rise to rise), "roll" to (R.string.roll to roll),
            "gap" to (R.string.gap to gap), "takeout" to (R.string.takeout to takeout), "spacing" to (R.string.spacing to spacing),
            "run" to (R.string.run_length to result.run), "travel" to (R.string.travel_length to result.travel),
            "offset" to (R.string.offset_value to offset), "fraction" to (R.string.fraction to w.number("fraction", 0.0)))
        val (label, current) = fields.getValue(edit)
        EntryPad(w, edit, t(label), current, edit != "angle", edit == "fraction", {
            when (edit) { "angle" -> it > 0 && it <= 90; "fraction" -> true; "gap", "takeout" -> it >= 0
                "run" -> if (mode == 1) it > 0 else it >= 0
                "rise" -> it >= 0 && it + roll > 0; "roll" -> it >= 0 && it + rise > 0; else -> it > 0 }
        }, { edit = "" }) { n ->
            when (edit) {
                "run" -> {
                    val solved = if (mode == 1) Layout.rollingBySetback(rise, roll, n) else Layout.fromRun(offset, n)
                    w.put("angle", Math.toDegrees(kotlin.math.atan2(solved.offset, solved.run)).toString())
                }
                "travel" -> w.put("offset", Layout.fromTravel(n, angle).offset.toString())
                else -> w.put(edit, n.toString())
            }
            if (edit != "fraction") edit = ""
        }
    }
}
