package com.noobclaw.accord

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import kotlin.math.abs

@Composable fun Shelf(lab: Notebook, pro: Boolean, open: () -> Unit, shop: () -> Unit, transfer: () -> Unit) {
    val book = lab.book
    var dialog by rememberSaveable { mutableStateOf("") }
    var id by rememberSaveable { mutableStateOf("") }
    var name by rememberSaveable { mutableStateOf("") }
    val chosen = book.formulas.firstOrNull { it.id == id }
    val count = book.formulas.count { it.id != "001" }
    fun create(original: Formula?) {
        if ((!pro && count >= 5) || (original != null && !pro)) { shop(); return }
        id=original?.id.orEmpty(); name=original?.let { it.name + " · v" + (book.formulas.count { f -> f.parent == it.id } + 2) }.orEmpty()
        dialog="create"
    }
    Column(Modifier.verticalScroll(rememberScrollState()).padding(vertical=12.dp),verticalArrangement=Arrangement.spacedBy(10.dp)) {
        Row(horizontalArrangement=Arrangement.spacedBy(10.dp),verticalAlignment=Alignment.CenterVertically) {
            Action("＋ " + tr("New formula"),{create(null)})
            Small(if (pro) "Accord Pro" else "${count} / 5")
        }
        book.formulas.forEach { f ->
            val mix = FormulaEngine.mix(f.lines,book)
            Panel {
                Row(Modifier.fillMaxWidth().clickable { lab.save(book.copy(selected=f.id));open() },verticalAlignment=Alignment.CenterVertically) {
                    Bottle(Modifier.size(60.dp,83.dp),mix.remaining(0.0))
                    Column(Modifier.weight(1f).padding(start=12.dp)) {
                        Folio(if(f.id=="001") "FORMULA  /  001" else "FORMULA")
                        Heading(f.name)
                        Small(fixed(mix.total) + " g   ·   " + f.lines.size + " " + tr("Materials"))
                    }
                    Text("→")
                }
                Rule()
                Row(horizontalArrangement=Arrangement.spacedBy(3.dp)) {
                    TextButton(onClick={create(f)}) {Text(tr("Version"))}
                    TextButton(onClick={if(pro){id=f.id;dialog="compare"}else shop()}) {Text(tr("Compare versions"))}
                    if (f.id!="001") TextButton(onClick={id=f.id;dialog="delete"}) {Text(tr("Delete"))}
                }
            }
        }
        OutlinedButton(onClick=transfer) {Text(tr("Import, export and backup"))}
    }
    if (dialog=="create") AlertDialog(onDismissRequest={dialog=""},title={Heading(tr("New formula"))},
        text={Field(tr("Name"),name,{name=it})},confirmButton={TextButton(enabled=name.isNotBlank(),onClick={
            val f=Formula(newId(),name.trim(),chosen?.lines.orEmpty(),chosen?.id)
            lab.save(book.copy(formulas=book.formulas+f,selected=f.id));dialog="";open()
        }){Text(tr("Create"))}},dismissButton={TextButton(onClick={dialog=""}){Text(tr("Cancel"))}})
    if (dialog=="delete" && chosen!=null) {
        val used=book.formulas.any { f -> f.lines.any { it.base && it.ref==id } }
        AlertDialog(onDismissRequest={dialog=""},title={Heading(tr("Delete formula"))},
            text={Text(if(used) tr("Used as a base") else chosen.name)},confirmButton={
                TextButton(enabled=!used,onClick={
                    val keep=book.formulas.filter { it.id!=id }
                    lab.save(book.copy(formulas=keep,selected=if(book.selected==id) keep.first().id else book.selected))
                    dialog=""
                }) {Text(tr("Delete"))}
            },dismissButton={TextButton(onClick={dialog=""}){Text(tr("Cancel"))}})
    }
    if (dialog=="compare" && chosen!=null) {
        val others=book.formulas.filter { it.id!=id }
        var other by remember(id) { mutableIntStateOf(others.indexOfFirst { it.id==chosen.parent }.coerceAtLeast(0)) }
        AlertDialog(onDismissRequest={dialog=""},title={Heading(tr("Compare versions"))},text={
            Column(Modifier.verticalScroll(rememberScrollState())) {
                if(others.isEmpty()) Small(tr("Create a version first")) else {
                    Picker(tr("Version"),others.map { it.name },other,{other=it})
                    Small(others[other].name + "  →  " + chosen.name)
                    FormulaEngine.diff(FormulaEngine.mix(others[other].lines,book),FormulaEngine.mix(chosen.lines,book)).forEach { (key,delta) ->
                        Rule()
                        Text(tr(book.materials.first {it.id==key}.name))
                        Small("Δ  " + (if(delta>0) "+" else if(delta<0) "−" else "") + fixed(abs(delta)) + " pp")
                    }
                }
            }
        },confirmButton={TextButton(onClick={dialog=""}){Text(tr("Done"))}})
    }
}
