package com.noobclaw.accord

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp

@Composable fun Field(label: String, value: String, update: (String) -> Unit, numeric: Boolean = false) {
    OutlinedTextField(value,update,label = { Text(label) },singleLine = true, modifier = Modifier.fillMaxWidth(),
        keyboardOptions = KeyboardOptions(keyboardType = if (numeric) KeyboardType.Decimal else KeyboardType.Text))
}
fun number(value: String): Double? = value.trim().replace(',','.').toDoubleOrNull()?.takeIf { it.isFinite() && it >= 0 }

@Composable fun LineEditor(lab: Notebook, index: Int, initialUnit: Int, pro: Boolean, shop: () -> Unit, close: () -> Unit) {
    val book = lab.book
    val f = lab.formula
    val old = f.lines.getOrNull(index)
    var base by rememberSaveable { mutableStateOf(old?.base ?: false) }
    var ref by rememberSaveable { mutableStateOf(old?.ref ?: book.materials.first().id) }
    var d by rememberSaveable { mutableStateOf(compact((old?.dilution ?: book.materials.first().dilution)*100)) }
    var solvent by rememberSaveable { mutableStateOf(old?.solvent ?: solvents.first()) }
    var flag by rememberSaveable { mutableStateOf(old?.flag ?: flags.first()) }
    var unit by rememberSaveable { mutableIntStateOf(initialUnit) }
    val others = FormulaEngine.mix(f.lines.filterIndexed { i,_ -> i != index },book).pure
    val ids = if (base) book.formulas.filter { it.id != f.id && it.lines.isNotEmpty() }.map { it.id } else book.materials.map { it.id }
    val fraction = (number(d) ?: 0.0) / 100
    val part = if (ref in ids) FormulaEngine.mix(listOf(Line(ref,1.0,fraction.coerceIn(0.0,1.0),solvent,base)),book).pure else 0.0
    fun display(grams: Double, mode: Int): String = when (mode) {
        0 -> fixed(grams)
        1 -> compact(FormulaEngine.drops(grams,book.drops))
        else -> compact(if (others + grams * part > 0) 100*grams*part/(others+grams*part) else 0.0)
    }
    var amount by rememberSaveable { mutableStateOf(old?.let { display(it.grams,unit) } ?: "") }
    var exactGrams by rememberSaveable { mutableStateOf(old?.grams) }
    val grams = exactGrams ?: number(amount)?.let { when (unit) {
        0 -> it
        1 -> FormulaEngine.fromDrops(it,book.drops)
        else -> FormulaEngine.fromPercent(it,others,part)
    } }
    var err by remember { mutableStateOf(false) }
    Column(Modifier.verticalScroll(rememberScrollState()).padding(vertical=12.dp),verticalArrangement=Arrangement.spacedBy(9.dp)) {
        Choice(listOf(tr("Material"),tr("Base")),if(base) 1 else 0,{ i ->
            if (i == 1 && !pro) shop() else {
                base = i == 1
                ref = if (base) book.formulas.firstOrNull { it.id != f.id && it.lines.isNotEmpty() }?.id.orEmpty() else book.materials.first().id
                d = if (base) "100" else compact(book.materials.first().dilution*100)
            }
        })
        Picker(tr("Name"),ids.map { id -> tr(if (base) book.formulas.first { it.id == id }.name else book.materials.first { it.id==id }.name) },
            ids.indexOf(ref)) { i ->
            ref=ids[i]
            if (!base) { val m = book.materials.first { it.id == ref }; d=compact(m.dilution*100); solvent=m.solvent.takeIf { it in solvents } ?: "Ethanol" }
        }
        Choice(listOf(tr("Grams g"),tr("drops"),tr("Pure %")),unit,{ i ->
            if (grams != null) {
                exactGrams = grams
                amount = display(grams,i)
            }
            unit=i
        })
        Field(tr("Amount"),amount,{amount=it;exactGrams=null},true)
        Field(tr("Dilution") + " %",d,{d=it;if(unit==2) exactGrams=null},true)
        if (base && ref in ids && pro) {
            val components = FormulaEngine.mix(listOf(Line(ref,grams ?: 1.0,fraction.coerceIn(0.0,1.0),solvent,true)),book)
            Panel {
                Heading(tr("Bases unpacked"))
                components.neat.entries.sortedByDescending { it.value }.forEach { (id,weight) ->
                    Small(tr(book.materials.first { it.id==id }.name) + "    " + fixed(weight) + " g")
                }
            }
        }
        Picker(tr("Diluted in"),solvents.map { tr(it) },solvents.indexOf(solvent)) { solvent=solvents[it] }
        Picker(tr("Flag"),flags.map { tr(it) },flags.indexOf(flag)) { flag=flags[it] }
        Small(tr("Accord compares against the limits you enter. It is not a regulatory assessment."))
        if (err) Small(tr("Check the formula and its base references"))
        Action(tr("Save"),{
            if (grams != null) {
                val line = Line(ref,grams,fraction,solvent,base,flag)
                val list = f.lines.toMutableList()
                if (old == null) list.add(line) else list[index]=line
                runCatching { lab.replace(f.copy(lines=list)) }.onSuccess { close() }.onFailure { err=true }
            }
        },enabled = grams != null && grams > 0 && fraction in 0.0..1.0 && ref in ids)
        if (old != null) TextButton(onClick = {
            runCatching { lab.replace(f.copy(lines=f.lines.filterIndexed { i,_ -> i!=index })) }.onSuccess { close() }.onFailure { err=true }
        }) { Text(tr("Delete")) }
    }
}

@Composable fun ScaleDialog(f: Formula, close: () -> Unit, apply: (List<Line>) -> Unit) {
    var mode by rememberSaveable { mutableIntStateOf(0) }
    var amount by rememberSaveable { mutableStateOf(fixed(f.lines.sumOf { it.grams })) }
    var concentration by rememberSaveable { mutableStateOf("20") }
    var water by rememberSaveable { mutableStateOf("0") }
    val target = number(amount) ?: 0.0
    val c = number(concentration)?.div(100.0)
    val w = number(water)?.div(100.0)
    val valid = target > 0 && f.lines.isNotEmpty() && (mode == 0 || (c != null && c in 0.000001..1.0 && w != null && w in 0.0..0.5))
    fun plan(): List<Line> {
        if (mode == 0) return FormulaEngine.scale(f.lines,target)
        val bottle = FormulaEngine.bottle(f.lines,target,c ?: 0.0,w ?: 0.0)
        return buildList {
            addAll(bottle.lines)
            if (bottle.alcohol > 0) add(Line("alcohol",bottle.alcohol))
            if (bottle.water > 0) add(Line("water",bottle.water))
        }
    }
    AlertDialog(onDismissRequest=close,title={Heading(tr("Scale batch"))},text={
        Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(8.dp)) {
            Choice(listOf(tr("Target weight"),tr("Bottle size")),mode,{mode=it})
            Field(if (mode==0) "g" else "mL",amount,{amount=it},true)
            if (mode==1) {
                Field(tr("Concentrate") + " %",concentration,{concentration=it},true)
                Field(tr("Distilled water") + " %",water,{water=it},true)
                Small("ρ   0.950  /  0.789  /  1.000  g/mL")
            }
            if (valid) Small(tr("Batch") + "   " + fixed(plan().sumOf { it.grams }) + " g")
        }
    },confirmButton={TextButton(onClick={ apply(plan()) },enabled=valid) {Text(tr("Apply"))}},
        dismissButton={TextButton(onClick=close){Text(tr("Cancel"))}})
}
