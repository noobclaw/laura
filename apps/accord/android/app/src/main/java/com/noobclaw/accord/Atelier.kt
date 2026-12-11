package com.noobclaw.accord

import android.content.Context
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.json.JSONObject
import java.util.Locale

val serif = FontFamily.Serif
val mono = FontFamily.Monospace
val ink = Color(0xFF2A2420)
val kraft = Color(0xFFEADBC0)
val amber = Color(0xFFC8941E)
val layers = listOf(Color(0xFF8FAE8B), Color(0xFFC47F8F), Color(0xFF7A5A44), Color(0xFFAC9878))
val languageCodes = listOf("en", "zht", "zh", "ja", "ko", "de", "fr", "es", "pt", "it")
val languageNames = listOf("English", "繁體中文", "简体中文", "日本語", "한국어", "Deutsch", "Français", "Español", "Português", "Italiano")
class Lexicon(context: Context) {
    private val words = JSONObject(context.assets.open("languages.json").bufferedReader().use { it.readText() })
    fun translator(code: String): (String) -> String {
        val index = languageCodes.indexOf(code) - 1
        return { key ->
            if (index >= 0) words.optJSONArray(key)?.optString(index, key) ?: key
            else when (key) {
                "Top stamp" -> "T"
                "Heart stamp" -> "H"
                "Base stamp" -> "B"
                "Carrier stamp" -> "S"
                else -> key
            }
        }
    }
}
val LocalWords = staticCompositionLocalOf<(String) -> String> { { it } }
@Composable fun tr(key: String) = LocalWords.current(key)
fun fixed(n: Double) = String.format(Locale.US, "%.3f", n)
fun compact(n: Double) = String.format(Locale.US, "%.1f", n).removeSuffix(".0")
val paper @Composable get() = MaterialTheme.colorScheme.background
val card @Composable get() = MaterialTheme.colorScheme.surface
val textInk @Composable get() = MaterialTheme.colorScheme.onSurface
val muted @Composable get() = MaterialTheme.colorScheme.onSurfaceVariant
val rule @Composable get() = MaterialTheme.colorScheme.outlineVariant

@Composable fun AtelierTheme(noir: Boolean, content: @Composable () -> Unit) {
    val dark = noir || isSystemInDarkTheme()
    val scheme = if (dark) darkColorScheme(background = if (noir) Color(0xFF0D0B09) else Color(0xFF1C1916),
        surface = Color(0xFF29251F), onSurface = Color(0xFFF5EBD9), onBackground = Color(0xFFF5EBD9),
        primary = Color(0xFFD4AF63), onPrimary = ink, outlineVariant = Color(0xFF635747),
        onSurfaceVariant = Color(0xFFD3C3AC), surfaceVariant = Color(0xFF40382E))
    else lightColorScheme(background = Color(0xFFF6F1E7), surface = Color(0xFFFCF9F2),
        onSurface = ink, onBackground = ink, primary = Color(0xFF78571B), onPrimary = Color.White,
        outlineVariant = Color(0xFFDCCEB8), onSurfaceVariant = Color(0xFF665D50), surfaceVariant = Color(0xFFE9E1D3))
    MaterialTheme(colorScheme = scheme, content = content)
}
@Composable fun Small(value: String, modifier: Modifier = Modifier) {
    Text(value, modifier, color = muted, fontSize = 12.sp, lineHeight = 16.sp)
}
@Composable fun Heading(value: String) {
    Text(value, fontSize = 19.sp, lineHeight = 24.sp, color = textInk, fontWeight = FontWeight.Bold)
}
@Composable fun Folio(value: String, color: Color = muted) {
    Text(value, fontFamily = mono, fontWeight = FontWeight.Bold, fontSize = 10.sp, letterSpacing = 4.sp, color = color)
}
@Composable fun Rule() = HorizontalDivider(color = rule, thickness = 0.7.dp)
@Composable fun Panel(content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(card)
        .border(0.7.dp, rule, RoundedCornerShape(12.dp)).padding(13.dp), content = content)
}
@Composable fun Action(label: String, onClick: () -> Unit, modifier: Modifier = Modifier,
    fill: Color = amber, color: Color = ink, enabled: Boolean = true) {
    Button(onClick, modifier.heightIn(min = 48.dp), enabled = enabled, shape = RoundedCornerShape(8.dp),
        colors = ButtonDefaults.buttonColors(containerColor = fill, contentColor = color),
        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 8.dp)) {
        Text(label, fontSize = 16.sp, fontWeight = FontWeight.Bold)
    }
}
@Composable fun Choice(options: List<String>, current: Int, select: (Int) -> Unit, modifier: Modifier = Modifier) {
    Row(modifier.clip(RoundedCornerShape(7.dp)).background(MaterialTheme.colorScheme.surfaceVariant).padding(2.dp),
        verticalAlignment = Alignment.CenterVertically) {
        options.forEachIndexed { index, label ->
            val selected = index == current
            Box(Modifier.clip(RoundedCornerShape(5.dp)).background(if (selected) textInk else Color.Transparent)
                .clickable { select(index) }.padding(horizontal = 9.dp, vertical = 6.dp)) {
                Text(label, color = if (selected) paper else muted, fontSize = 12.sp, lineHeight = 16.sp,
                    fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal)
            }
        }
    }
}
@Composable fun Picker(label: String, values: List<String>, index: Int, select: (Int) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        OutlinedButton(onClick = { open = true }) { Text(label + "  ·  " + values.getOrElse(index) { "—" } + "  ▾") }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }, modifier = Modifier.heightIn(max = 380.dp)) {
            values.forEachIndexed { i, value -> DropdownMenuItem(text = { Text(value) }, onClick = { open = false; select(i) }) }
        }
    }
}
