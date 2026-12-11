package com.laura.rootpass

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*
import androidx.compose.ui.res.painterResource

val Blue = Color(0xFF185D8E)
val Sky = Color(0xFF4DB0F0)
val Ink = Color(0xFF15181B)
val Chalk = Color(0xFFE4E8EA)
val LocalGlove = staticCompositionLocalOf { false }
@Composable fun target() = if (LocalGlove.current) 64.dp else 48.dp
@Composable fun t(id: Int) = LocalContext.current.getString(id)
val TileShape = RoundedCornerShape(8.dp)
private val marks = mapOf(
    "logo" to R.drawable.mark_logo,
    "gear" to R.drawable.mark_gear,
    "calc" to R.drawable.mark_calc,
    "pdf" to R.drawable.mark_pdf,
    "book" to R.drawable.mark_book,
    "case" to R.drawable.mark_case,
    "ruler" to R.drawable.mark_ruler,
    "pipe" to R.drawable.mark_pipe,
    "edit" to R.drawable.mark_edit,
    "play" to R.drawable.mark_play
)
@Composable fun Mark(name: String, size: Dp, color: Color, description: String? = null) {
    Icon(painterResource(marks.getValue(name)), contentDescription = description, modifier = Modifier.size(size), tint = color)
}
@Composable fun Heading(text: String) { Text(text, fontSize = 20.sp, fontWeight = FontWeight.Bold) }
@Composable fun Note(text: String) { Text(text, color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 13.sp, lineHeight = 18.sp) }
@Composable fun Primary(title: String, onClick: () -> Unit, subtitle: String? = null, icon: String? = null,
                        enabled: Boolean = true, busy: Boolean = false) {
    Button(onClick, enabled = enabled, modifier = Modifier.fillMaxWidth().heightIn(min = if (LocalGlove.current) 70.dp else 60.dp),
        shape = TileShape, colors = ButtonDefaults.buttonColors(containerColor = Blue, contentColor = Color.White)) {
        if (icon != null) { Mark(icon, 24.dp, Color.White); Spacer(Modifier.width(12.dp)) }
        if (busy) CircularProgressIndicator(Modifier.size(22.dp), strokeWidth = 2.dp)
        else Column(Modifier.weight(1f), horizontalAlignment = if (icon == null) Alignment.CenterHorizontally else Alignment.Start) {
            Text(title, fontSize = 19.sp, fontWeight = FontWeight.Bold)
            if (subtitle != null) Text(subtitle, fontSize = 13.sp)
        }
        if (!busy) Text("→", fontSize = 23.sp)
    }
}
@Composable fun FieldTile(label: String, value: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Surface(onClick = onClick, modifier = modifier.heightIn(min = if (LocalGlove.current) 84.dp else 66.dp),
        color = MaterialTheme.colorScheme.surface, shape = TileShape) {
        Column(Modifier.padding(horizontal = 12.dp, vertical = 7.dp), verticalArrangement = Arrangement.Center) {
            Note(label)
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(value, Modifier.weight(1f), fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                Mark("edit", 13.dp, MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}
@Composable fun Select(label: String, value: String, options: List<String>, choose: (String) -> Unit) {
    var show by remember { mutableStateOf(false) }
    Box {
        FieldTile(label, value, Modifier.fillMaxWidth()) { show = true }
        DropdownMenu(show, { show = false }, modifier = Modifier.heightIn(max = 380.dp)) {
            options.forEach { option -> DropdownMenuItem(text = { Text(option) }, onClick = { choose(option); show = false }) }
        }
    }
}
@Composable fun BackTitle(title: String, back: () -> Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min = target()), verticalAlignment = Alignment.CenterVertically) {
        TextButton(back) { Text("←", fontSize = 24.sp) }; Heading(title)
    }
}
fun labelPaint(size: Float, color: Int, bold: Boolean = false) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
    this.color = color
    textSize = size
    typeface = Typeface.create(Typeface.MONOSPACE, if (bold) Typeface.BOLD else Typeface.NORMAL)
}
