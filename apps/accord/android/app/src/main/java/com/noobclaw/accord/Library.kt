package com.noobclaw.accord

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

@Composable fun Library(lab: Notebook) {
    val book=lab.book
    var query by rememberSaveable { mutableStateOf("") }
    var edit by rememberSaveable { mutableStateOf<String?>(null) }
    val words=LocalWords.current
    Column(Modifier.padding(vertical=10.dp),verticalArrangement=Arrangement.spacedBy(8.dp)) {
        Field(tr("Name"),query,{query=it})
        Row { Action("＋ " + tr("New material"),{edit=""}); Small("    " + book.materials.size) }
        LazyColumn(verticalArrangement=Arrangement.spacedBy(6.dp)) {
            items(book.materials.filter { words(it.name).contains(query,true) || it.name.contains(query,true) },key={it.id}) { m ->
                Column(Modifier.fillMaxWidth().clickable { edit=m.id }.padding(vertical=6.dp)) {
                    Heading(words(m.name))
                    Small(words(m.tier.label)+"   ·   "+words(m.family)+"   ·   "+compact(m.dilution*100)+"%")
                    if(m.odor.isNotEmpty()) Small(words(m.odor))
                    Rule()
                }
            }
        }
    }
    if(edit!=null) {
        val old=book.materials.firstOrNull { it.id==edit }
        MaterialDialog(old,{edit=null}) { material ->
            val next=if(old==null) book.materials+material else book.materials.map { if(it.id==material.id) material else it }
            lab.save(book.copy(materials=next));edit=null
        }
    }
}

@Composable private fun MaterialDialog(old: Material?, close: () -> Unit, save: (Material) -> Unit) {
    var name by rememberSaveable { mutableStateOf(old?.name.orEmpty()) }
    var tier by rememberSaveable { mutableStateOf(old?.tier ?: Tier.HEART) }
    var family by rememberSaveable { mutableStateOf(old?.family ?: "Floral") }
    var dilution by rememberSaveable { mutableStateOf(compact((old?.dilution ?: 1.0)*100)) }
    var solvent by rememberSaveable { mutableStateOf(old?.solvent ?: "Ethanol") }
    var stock by rememberSaveable { mutableStateOf(old?.stock?.toString().orEmpty()) }
    var cost by rememberSaveable { mutableStateOf(old?.cost?.toString().orEmpty()) }
    var limit by rememberSaveable { mutableStateOf(old?.limit?.toString().orEmpty()) }
    val valid=name.isNotBlank() && number(dilution)?.let { it>0 && it<=100 }==true &&
        listOf(stock,cost,limit).all { it.isBlank() || number(it)!=null } && (number(limit) ?: 0.0)<=100
    AlertDialog(onDismissRequest=close,title={Heading(tr(if(old==null) "New material" else "Material"))},text={
        Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(7.dp)) {
            Field(tr("Name"),name,{name=it})
            if(old?.tier!=Tier.CARRIER) {
                val tiers=Tier.entries
                Picker(tr("Tier"),tiers.map {tr(it.label)},tiers.indexOf(tier)){tier=tiers[it]}
                if (tier != Tier.CARRIER) {
                    Picker(tr("Family"),families.map {tr(it)},families.indexOf(family)){family=families[it]}
                    Field(tr("Dilution")+" %",dilution,{dilution=it},true)
                }
                Picker(tr("Diluted in"),solvents.map {tr(it)},solvents.indexOf(solvent)){solvent=solvents[it]}
                Field(tr("User limit")+" %",limit,{limit=it},true)
                Small(tr("Accord compares against the limits you enter. It is not a regulatory assessment."))
            }
            Field(tr("In stock")+" (g)",stock,{stock=it},true)
            Field(tr("Cost per gram"),cost,{cost=it},true)
        }
    },confirmButton={TextButton(enabled=valid,onClick={save(Material(old?.id ?: newId(),name.trim(),tier,family,
        (number(dilution) ?: 100.0)/100,number(stock),number(cost),number(limit),solvent,old?.odor.orEmpty()))}){Text(tr("Save"))}},
        dismissButton={TextButton(onClick=close){Text(tr("Cancel"))}})
}
