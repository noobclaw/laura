package com.laura.rootpass

import android.app.Activity
import android.content.Intent
import android.graphics.Paint
import android.graphics.Path
import android.net.Uri
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.*
import com.google.android.play.core.review.ReviewManagerFactory
import com.laura.rootpass.billing.*

private const val POLICY = "https://256btc.com/privacy/rootpass/"
private fun open(activity: Activity, url: String) {
    val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
    runCatching { activity.startActivity(intent) }
}

@Composable private fun PaperArt(modifier: Modifier) {
    Canvas(modifier) {
        val c = drawContext.canvas.nativeCanvas
        val factor = minOf(size.width / 110, size.height / 128)
        c.save(); c.translate(size.width / 2, size.height / 2); c.scale(factor, factor); c.rotate(-14f)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.color = 0xFF637A8B.toInt(); c.drawRect(-40f, -46f, 48f, 56f, p)
        p.color = 0xFF25323A.toInt(); c.drawRect(-39f, -45f, 47f, 55f, p)
        p.color = 0xFFF2F5F6.toInt(); c.drawRect(-46f, -53f, 42f, 49f, p)
        c.drawText("1:1  /  PDF", -39f, -39f, labelPaint(8f, Ink.toArgb(), true))
        p.color = 0xFFA7B8C2.toInt(); p.strokeWidth = 0.6f
        c.drawLine(-39f, -32f, 36f, -32f, p)
        for (i in 0..3) {
            for (j in 0..9) c.drawLine(-34f + i * 20, -28f + j * 5, -34f + i * 20, -26f + j * 5, p)
        }
        p.style = Paint.Style.STROKE; p.strokeWidth = 1.7f; p.color = Blue.toArgb()
        val curve = Path().apply { moveTo(-43f, -16f); cubicTo(-17f, -17f, -8f, 41f, 18f, 0f); quadTo(31f, -17f, 40f, -15f) }
        c.drawPath(curve, p)
        p.color = Ink.toArgb(); p.strokeWidth = 0.8f
        c.drawLine(-35f, 37f, 7f, 37f, p)
        for (i in 0..8) c.drawLine(-35f + i * 5.25f, 37f, -35f + i * 5.25f, if (i % 4 == 0) 31f else 34f, p)
        c.drawText("◆          ◆", -33f, 25f, labelPaint(6f, Blue.toArgb()))
        c.drawText("2″", 18f, 39f, labelPaint(9f, Ink.toArgb(), true))
        c.restore()
    }
}

@Composable fun Paywall(b: BillingState, demo: String?, repo: ProBillingRepository, back: () -> Unit,
                        privacy: () -> Unit, activity: Activity) {
    LaunchedEffect(Unit) { if (demo == null && b.price == null) repo.refreshPrice() }
    Column(Modifier.fillMaxSize()) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            Column(Modifier.fillMaxWidth().background(Ink).padding(horizontal = 18.dp, vertical = 6.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    TextButton(back, contentPadding = PaddingValues(0.dp), modifier = Modifier.size(target())) { Text("←", color = Chalk, fontSize = 24.sp) }
                    Text(t(R.string.pro_title), color = Chalk, fontWeight = FontWeight.Bold)
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Mark("logo", 24.dp, Sky)
                        Text("Rootpass Pro", fontSize = 33.sp, lineHeight = 37.sp, color = Color.White, fontWeight = FontWeight.Black)
                        Text(t(R.string.one_time), fontSize = 18.sp, color = Sky, fontWeight = FontWeight.Bold)
                    }
                    PaperArt(Modifier.width(110.dp).height(126.dp))
                }
                Spacer(Modifier.height(7.dp))
            }
            Column(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surface).padding(horizontal = 19.dp, vertical = 14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) { Mark("play", 16.dp, MaterialTheme.colorScheme.onSurfaceVariant)
                    Spacer(Modifier.width(8.dp)); Note(t(R.string.price)) }
                Text(demo ?: b.price ?: "—", fontSize = 46.sp, lineHeight = 55.sp, fontWeight = FontWeight.Black, fontFamily = FontFamily.Monospace)
                Spacer(Modifier.height(9.dp))
                Note(t(R.string.forever))
            }
            HorizontalDivider()
            Column(Modifier.padding(13.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Heading(t(R.string.included))
                Surface(shape = TileShape, color = MaterialTheme.colorScheme.surface) {
                    Column(Modifier.padding(horizontal = 10.dp)) {
                        val titles = listOf(R.string.benefit_size, R.string.benefit_tile, R.string.benefit_data, R.string.benefit_job)
                        val subs = listOf(R.string.benefit_size_sub, R.string.benefit_tile_sub, R.string.benefit_data_sub, R.string.benefit_job_sub)
                        titles.forEachIndexed { i, id ->
                            Row(Modifier.fillMaxWidth().heightIn(min = 67.dp).padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                                Box(Modifier.size(39.dp).background(Color(0xFFE3EFF5), TileShape), contentAlignment = Alignment.Center) {
                                    Mark(listOf("pdf", "ruler", "pipe", "calc")[i], 22.dp, Blue)
                                }
                                Column(Modifier.padding(start = 12.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Text(t(id), fontWeight = FontWeight.Bold, fontSize = 16.sp)
                                    Note(t(subs[i]))
                                }
                            }
                            if (i != 3) HorizontalDivider(Modifier.padding(start = 51.dp))
                        }
                    }
                }
            }
        }
        Column(Modifier.fillMaxWidth().padding(horizontal = 15.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            val retry = demo == null && b.price == null && !b.loadingPrice
            Primary(t(if (b.pro) R.string.unlocked else if (retry) R.string.retry else R.string.unlock), {
                if (retry) repo.refreshPrice() else if (demo == null) repo.buy()
            }, enabled = !b.busy && !b.pro && (demo != null || !b.loadingPrice), busy = b.busy || (demo == null && b.loadingPrice))
            TextButton(repo::restore, enabled = !b.busy, modifier = Modifier.heightIn(min = target())) { Text(t(R.string.restore)) }
            HorizontalDivider()
            Row(verticalAlignment = Alignment.CenterVertically) {
                TextButton(privacy) { Text(t(R.string.privacy), fontSize = 12.sp) }; Text("·")
                TextButton({ open(activity, "https://play.google.com/about/play-terms/") }) { Text(t(R.string.terms), fontSize = 12.sp) }
            }
        }
    }
}

@Composable fun Privacy(activity: Activity, back: () -> Unit) {
    Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        BackTitle(t(R.string.privacy), back)
        Heading("Rootpass")
        Text(t(R.string.offline))
        Text(t(R.string.privacy_details))
        TextButton({ open(activity, POLICY) }) { Text(POLICY) }
    }
}

@Composable fun Settings(activity: Activity, w: Workshop, pro: Boolean, back: () -> Unit, paywall: () -> Unit, privacy: () -> Unit) {
    val languages = linkedMapOf("zh" to "简体中文", "zht" to "繁體中文", "en" to "English", "es" to "Español",
        "ja" to "日本語", "ko" to "한국어", "de" to "Deutsch", "fr" to "Français", "pt" to "Português", "it" to "Italiano")
    val locale = androidx.compose.ui.platform.LocalContext.current.resources.configuration.locales[0]
    val selected = w.get("language", if (locale.script == "Hant") "zht" else locale.language)
    var gapEdit by rememberSaveable { mutableStateOf(false) }
    val defaultGap = w.number("defaultGap", 0.125)
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        BackTitle(t(R.string.settings), back)
        Select(t(R.string.language), languages[selected] ?: "English", languages.values.toList()) {
            w.put("language", languages.entries.first { entry -> entry.value == it }.key)
        }
        FieldTile(t(R.string.privacy), "Rootpass  ↗", Modifier.fillMaxWidth(), privacy)
        FieldTile("Rootpass Pro", t(if (pro) R.string.unlocked else R.string.unlock), Modifier.fillMaxWidth(), paywall)
        FieldTile(t(R.string.default_gap), w.length(defaultGap), Modifier.fillMaxWidth()) { gapEdit = true }
        Select(t(R.string.round_to), "1/${w.precision}″", listOf("1/8″", "1/16″", "1/32″", "1/64″")) {
            w.put("precision", it.substringAfter('/').removeSuffix("″"))
        }
        Row(Modifier.fillMaxWidth().heightIn(min = target()), verticalAlignment = Alignment.CenterVertically) {
            Text(t(R.string.glove), Modifier.weight(1f))
            Switch(pro && w.get("glove") == "1", { if (pro) w.put("glove", if (it) "1" else "0") else paywall() })
        }
        TextButton({
            val review = ReviewManagerFactory.create(activity)
            review.requestReviewFlow().addOnSuccessListener { info -> if (!activity.isFinishing) review.launchReviewFlow(activity, info) }
        }) { Text(t(R.string.rate)) }
        Note(t(R.string.safety))
    }
    if (gapEdit) EntryPad(w, "defaultGap", t(R.string.default_gap), defaultGap, true, allowed = { it >= 0 },
        close = { gapEdit = false }) { w.put("defaultGap", it.toString()); w.put("gap", it.toString()); gapEdit = false }
}
