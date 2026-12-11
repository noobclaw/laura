package com.noobclaw.accord

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

fun lineName(line: Line, book: Book) = if (line.base) book.formulas.first { it.id == line.ref }.name
    else book.materials.first { it.id == line.ref }.name
fun tierOf(line: Line, book: Book) = if (line.base) Tier.BASE else book.materials.first { it.id == line.ref }.tier
val stampKeys = listOf("Top stamp", "Heart stamp", "Base stamp", "Carrier stamp")

@Composable fun Bench(lab: Notebook, mix: Mix, unit: Int, setUnit: (Int) -> Unit, scale: () -> Unit, edit: (Int) -> Unit) {
    val book = lab.book
    val f = lab.formula
    val words = LocalWords.current
    val units = listOf(tr("Grams g"),tr("drops"),tr("Pure %"))
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(9.dp)) {
        Spacer(Modifier.height(1.dp))
        Folio("FORMULA  /  " + (book.formulas.indexOf(f)+1).toString().padStart(3,'0'))
        Text(f.name, fontFamily = serif, fontSize = 33.sp, lineHeight = 38.sp, color = textInk)
        Row(Modifier.fillMaxWidth().clickable(onClick = scale).padding(bottom = 6.dp),
            verticalAlignment = Alignment.CenterVertically) {
            if (f.id == "001" && words("Bergamot Cologne") != f.name) {
                Small(words("Bergamot Cologne") + "   │   ")
            }
            Small(tr("Pure") + " " + compact(if (mix.total > 0) mix.pure * 100 / mix.total else 0.0) + "%")
            Spacer(Modifier.weight(1f))
            Small(tr("Batch") + "   ")
            Text(fixed(mix.total) + " g", fontSize = 17.sp,fontFamily = mono,fontWeight = FontWeight.Bold)
        }
        Timeline(mix)
        Row(Modifier.fillMaxWidth().padding(top = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { Heading(tr("Formula materials")) }
            Choice(units,unit,setUnit)
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Small(tr("Material / dilution")); Small(listOf(tr("Weighed (g)"),tr("drops"),tr("Pure %"))[unit])
        }
        Column(Modifier.fillMaxWidth().background(card,RoundedCornerShape(8.dp))
            .border(0.7.dp,rule,RoundedCornerShape(8.dp)).padding(horizontal = 9.dp)) {
            f.lines.forEachIndexed { i, line ->
                val own = FormulaEngine.mix(listOf(line),book)
                val tier = tierOf(line,book).layer
                val exceeded = own.neat.keys.any { id -> book.materials.first { it.id == id }.limit?.let { mix.percent(id) > it } == true }
                val title = if (line.ref == "Australian sandalwood oil" && line.dilution < 1) tr("Sandalwood dilution") else tr(lineName(line,book))
                val subtitle = when {
                    line.base -> tr("Bases unpacked")
                    line.dilution < 1 -> compact(line.dilution*100) + "% " + tr(line.solvent) + " · " + tr("Pure") + " " + fixed(own.pure) + " g"
                    tier == 3 -> "Ethanol · " + tr("Carrier")
                    else -> (when(line.ref) { "Bergamot oil" -> "Bergamot FCF · "; "Geranium oil" -> "Geranium · "; else -> "" }) + tr("Neat")
                }
                Row(Modifier.fillMaxWidth().clickable { edit(i) }.heightIn(min = 51.dp).padding(vertical = 5.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Row(Modifier.background(kraft,RoundedCornerShape(3.dp)),verticalAlignment = Alignment.CenterVertically) {
                        Spacer(Modifier.size(3.dp,31.dp).background(layers[tier]))
                        Text(tr(stampKeys[tier]),Modifier.padding(horizontal=5.dp),color=ink,fontSize=12.sp)
                    }
                    Column(Modifier.weight(1f).padding(horizontal = 10.dp)) {
                        Text(title,fontWeight = FontWeight.Bold,fontSize = 15.sp,lineHeight = 19.sp)
                        Small(subtitle)
                        if (exceeded) Small("△ " + tr("Over your limit"))
                        if (line.flag != flags.first()) Small(tr(line.flag))
                    }
                    Text(when (unit) {
                        0 -> fixed(line.grams)
                        1 -> compact(FormulaEngine.drops(line.grams,book.drops))
                        else -> compact(if (mix.pure > 0) 100*own.pure/mix.pure else 0.0) + "%"
                    },fontFamily = mono,fontSize = 18.sp)
                }
                if (i < f.lines.lastIndex) Rule()
            }
        }
        Row(Modifier.fillMaxWidth().padding(bottom = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Small(tr("Total neat") + "    ")
            Text(fixed(mix.pure) + " g",fontFamily = mono,fontSize = 13.sp,fontWeight = FontWeight.Bold)
            Spacer(Modifier.weight(1f)); Small("${f.lines.size} " + tr("Materials"))
        }
    }
}
