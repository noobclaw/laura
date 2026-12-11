package com.laura.rootpass

import android.app.Activity
import android.graphics.Color as AndroidColor
import android.graphics.pdf.PdfDocument
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.unit.*
import com.laura.rootpass.core.*
import com.laura.rootpass.print.PaperOutput
import org.json.JSONArray
import java.util.Locale

@Composable fun PipeTable(w: Workshop, pro: Boolean, paywall: () -> Unit) {
    val requested = Pipes.get(w.get("dataPipe", "4"))
    val pipe = if (pro || requested.name in Pipes.common) requested else Pipes.get("4")
    val wall = w.get("dataSchedule", "STD").takeIf { it in pipe.walls } ?: "STD"
    fun exact(value: Double) = String.format(Locale.getDefault(), if (w.metric) "%.2f mm" else "%.3f″", if (w.metric) value * 25.4 else value)
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Heading(t(R.string.benefit_data))
        Select("NPS", pipe.name, Pipes.all.map { it.name }) {
            if (pro || it in Pipes.common) w.put("dataPipe", it) else paywall()
        }
        Select(t(R.string.schedule), wall, pipe.walls.keys.toList()) { w.put("dataSchedule", it) }
        Surface(shape = TileShape, color = Ink, contentColor = Chalk) {
            Row(Modifier.fillMaxWidth().padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
                Canvas(Modifier.size(80.dp).padding(6.dp)) {
                    val r = size.minDimension / 2
                    drawCircle(Chalk, r); drawCircle(Ink, r * (pipe.bore(wall) / pipe.od).toFloat())
                    drawLine(Sky, Offset(0f, center.y), Offset(size.width, center.y))
                }
                Column(Modifier.padding(start = 12.dp)) {
                    Text("NPS ${pipe.name}″  /  $wall")
                    Text("OD   ${exact(pipe.od)}")
                    Text("ID   ${exact(pipe.bore(wall))}")
                }
            }
        }
        val details = listOf(t(R.string.od) to exact(pipe.od), t(R.string.wall) to exact(pipe.walls.getValue(wall)),
            t(R.string.bore) to exact(pipe.bore(wall)), t(R.string.steel) to String.format(Locale.getDefault(), "%.3f lb/ft", pipe.steelWeight(wall)),
            t(R.string.filled) to String.format(Locale.getDefault(), "%.3f lb/ft", pipe.filledWeight(wall)))
        DataRows(details)
        Heading("ASME B16.9")
        Note(t(R.string.takeouts))
        DataRows(pipe.radii.flatMap { (name, r) -> listOf(45.0, 90.0).map { angle ->
            "$name  ${angle.toInt()}°" to exact(Layout.takeout(r, angle))
        } }.ifEmpty { listOf("LR / SR / 3R" to "—") })
        Heading("NPT")
        DataRows(listOf(t(R.string.thread) to (Pipes.engagement[pipe.name]?.let { exact(it) } ?: "—")))
        Note(t(R.string.facts))
    }
}

@Composable private fun DataRows(rows: List<Pair<String, String>>) {
    Surface(shape = TileShape, color = MaterialTheme.colorScheme.surface) {
        Column(Modifier.padding(horizontal = 12.dp)) {
            rows.forEachIndexed { i, row ->
                Row(Modifier.fillMaxWidth().padding(vertical = 9.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(row.first, Modifier.weight(1f)); Text(row.second)
                }
                if (i < rows.lastIndex) HorizontalDivider()
            }
        }
    }
}

@Composable fun Jobs(activity: Activity, w: Workshop, pro: Boolean, paywall: () -> Unit) {
    val raw = w.get("jobs", "[]")
    val records = remember(raw) { JSONArray(raw) }
    val groups = (0 until records.length()).map { records.getJSONObject(it).optString("job") }.distinct()
    val selected = w.get("jobFilter", w.get("jobName").trim()).takeIf { it in groups } ?: groups.lastOrNull().orEmpty()
    val defaultTitle = t(R.string.cut_list)
    fun groupTitle(name: String) = if (name.isEmpty()) defaultTitle else "· $name"
    val tools = listOf(R.string.offset, R.string.rolling, R.string.parallel, R.string.cope, R.string.elbow, R.string.fraction)
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Heading(t(R.string.jobs))
        if (records.length() == 0) Note(t(R.string.empty_job))
        if (groups.isNotEmpty()) Select(t(R.string.job_name), groupTitle(selected), groups.map { groupTitle(it) }) { label ->
            w.put("jobFilter", groups.first { groupTitle(it) == label })
        }
        for (i in records.length() - 1 downTo 0) {
            val job = records.getJSONObject(i)
            if (job.optString("job") != selected) continue
            val mode = job.getInt("tool")
            val title = t(tools[mode])
            val spec = "NPS ${job.getString("nps")}″  ${job.getString("schedule")}  /  ${job.getDouble("angle")}°"
            val length = w.length(job.getDouble("length"))
            val qty = job.optInt("qty", 1)
            val details = when (mode) {
                0, 1 -> "Offset ${w.length(job.getDouble("offset"))}   ·   2 × ${w.length(job.getDouble("takeout"))}   ·   ${t(R.string.gap)} ${w.length(job.getDouble("gap"))}"
                2 -> "${t(R.string.spacing)} ${w.length(job.getDouble("spacing"))}"
                4 -> job.getString("radius")
                else -> t(R.string.fraction)
            }
            Surface(color = MaterialTheme.colorScheme.surface, shape = TileShape) {
                Column(Modifier.fillMaxWidth().padding(13.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                    Heading("$title  ·  $length"); Text(spec); Note(details)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Note(t(R.string.qty))
                        TextButton({ job.put("qty", (qty - 1).coerceAtLeast(1)); w.put("jobs", records.toString()) }) { Text("−") }
                        Text("$qty")
                        TextButton({ job.put("qty", qty + 1); w.put("jobs", records.toString()) }) { Text("+") }
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Checkbox(checked = job.optBoolean("complete"), onCheckedChange = { checked ->
                            job.put("complete", checked)
                            w.put("jobs", records.toString())
                        })
                        Text(t(R.string.completed))
                    }
                    val safe = t(R.string.safety)
                    Row {
                        TextButton({ shareCard(activity, title, spec, length, details, qty, safe, !pro) }) { Text(t(R.string.share)) }
                        if (!pro) TextButton(paywall) { Text("Rootpass Pro") }
                    }
                }
            }
        }
    }
}

private fun shareCard(activity: Activity, title: String, spec: String, length: String, details: String,
                      qty: Int, safety: String, watermark: Boolean) {
    val file = PaperOutput.exportFile(activity, "cut", ".pdf")
    val pdf = PdfDocument()
    try {
        val page = pdf.startPage(PdfDocument.PageInfo.Builder(595, 320, 1).create())
        try {
            val canvas = page.canvas
            canvas.drawColor(AndroidColor.rgb(21, 24, 27))
            val white = AndroidColor.WHITE
            val blue = AndroidColor.rgb(77, 176, 240)
            canvas.drawText(title, 26f, 42f, labelPaint(20f, white, true))
            canvas.drawText(spec, 26f, 77f, labelPaint(15f, blue))
            canvas.drawText("$length   × $qty", 26f, 148f, labelPaint(40f, white, true))
            canvas.drawText(details, 26f, 198f, labelPaint(12f, white))
            canvas.drawText(safety, 26f, 248f, labelPaint(11f, white))
            if (watermark) canvas.drawText("Rootpass  /  FREE", 26f, 291f, labelPaint(13f, blue))
        } finally {
            pdf.finishPage(page)
        }
        file.outputStream().use(pdf::writeTo)
    } finally {
        pdf.close()
    }
    PaperOutput.share(activity, file, "application/pdf")
}
