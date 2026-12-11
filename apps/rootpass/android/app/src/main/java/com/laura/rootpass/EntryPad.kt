package com.laura.rootpass

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.*
import androidx.compose.ui.window.Dialog
import com.laura.rootpass.core.Lengths

@Composable fun EntryPad(w: Workshop, field: String, label: String, initial: Double, inches: Boolean,
                         calculator: Boolean = false, allowed: (Double) -> Boolean, close: () -> Unit,
                         accept: (Double) -> Unit) {
    val metric = inches && w.metric && !calculator
    val initialText = when {
        metric -> (initial * 25.4).toBigDecimal().stripTrailingZeros().toPlainString()
        inches -> Lengths.format(initial, w.precision, calculator).removeSuffix("\"")
        else -> initial.toBigDecimal().stripTrailingZeros().toPlainString()
    }
    val key = "draft.$field.$metric"
    val raw = w.get(key, initialText)
    val exactResult = calculator && w.get("exactResult") == "1"
    val input = if (exactResult || !w.has(key)) initial else if (metric || !inches) raw.replace(',', '.').toDoubleOrNull()?.div(if (metric) 25.4 else 1.0)
                else Lengths.parse(raw)
    val op = if (calculator) w.get("operator") else ""
    val acc = w.number("accumulator", 0.0)
    val result = input?.let { when (op) { "+" -> acc + it; "−" -> acc - it; "×" -> acc * it; "÷" -> acc / it; else -> it } }
    val valid = result != null && result.isFinite() && kotlin.math.abs(result) <= 633600 && allowed(result)
    val history = w.get("tape")
    var replace by remember(field, metric) { mutableStateOf(w.get(key).isEmpty()) }
    fun change(s: String) {
        w.put(key, s.take(80))
        if (calculator) w.put("exactResult", "")
        replace = false
    }
    fun record(s: String) { w.put("tape", (history.lines().filter { it.isNotBlank() } + s).takeLast(60).joinToString("\n")) }
    Dialog(onDismissRequest = close) {
        Surface(shape = TileShape, color = MaterialTheme.colorScheme.background) {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(12.dp),
                verticalArrangement = Arrangement.spacedBy(5.dp)) {
                Heading(label)
                if (history.isNotBlank()) {
                    Note(t(R.string.tape))
                    Column(Modifier.fillMaxWidth().heightIn(max = 68.dp).verticalScroll(rememberScrollState())) {
                        history.lines().asReversed().forEach { Note(it) }
                    }
                }
                if (op.isNotEmpty()) Note("${Lengths.format(acc, w.precision, true)}  $op")
                OutlinedTextField(raw, { change(it) }, singleLine = true, modifier = Modifier.fillMaxWidth(),
                    suffix = { if (metric) Text("mm") }, isError = raw.isNotBlank() && !valid)
                val rows = buildList {
                    add(listOf("7", "8", "9", "⌫")); add(listOf("4", "5", "6", "C"))
                    add(listOf("1", "2", "3", ".")); add(if (inches && !metric) listOf("0", "ft ′", "in ″", "/") else listOf("0", "−"))
                    if (inches && !metric) {
                        add(listOf("1/8", "1/16", "1/32", "1/64"))
                        add(listOf("␣"))
                    }
                    if (calculator) add(listOf("+", "−", "×", "÷"))
                }
                rows.forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        row.forEach { k ->
                            Surface(onClick = {
                                when {
                                    calculator && k in listOf("+", "−", "×", "÷") -> if (valid) {
                                        w.put("accumulator", result.toString()); w.put("operator", k)
                                        record("$raw  $k"); change("")
                                    }
                                    k == "C" -> { change(""); if (calculator) w.put("operator", "") }
                                    k == "⌫" -> change(raw.dropLast(1))
                                    k.startsWith("1/") -> change((if (replace) "" else raw.trimEnd('"').trimEnd() + " ") + k)
                                    k == "␣" -> change(raw.trimEnd() + " ")
                                    k == "ft ′" -> change(raw.trimEnd('"') + "' ")
                                    k == "in ″" -> change(raw.trimEnd() + "\"")
                                    else -> change((if (replace) "" else raw) + if (k == "−") "-" else k)
                                }
                            }, modifier = Modifier.weight(1f).heightIn(min = if (LocalGlove.current) 64.dp else 51.dp),
                                color = MaterialTheme.colorScheme.surface, shape = TileShape) {
                                Box(contentAlignment = androidx.compose.ui.Alignment.Center) {
                                    Text(if (k == "␣") t(R.string.space) else k, fontSize = 18.sp, fontFamily = FontFamily.Monospace)
                                }
                            }
                        }
                    }
                }
                if (!valid && raw.isNotBlank()) Note(t(R.string.invalid))
                Primary(if (calculator) "=" else t(R.string.done), {
                    val n = result ?: return@Primary
                    val value = if (inches) Lengths.format(n, w.precision, calculator) else n.toString()
                    record("$label  $raw  =  $value")
                    if (calculator) {
                        change(Lengths.format(n, w.precision, true))
                        w.put("exactResult", "1")
                        w.put("operator", "")
                        replace = true
                    } else {
                        w.clear("draft.$field.true")
                        w.clear("draft.$field.false")
                    }
                    accept(n)
                }, enabled = valid)
                TextButton(close) { Text(t(R.string.close)) }
            }
        }
    }
}
