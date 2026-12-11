package com.noobclaw.accord

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import java.text.DateFormat
import java.util.Date
import java.util.concurrent.TimeUnit

@Composable fun Weigh(lab: Notebook, lines: List<Line>, pro: Boolean, close: () -> Unit, review: () -> Unit) {
    val sheetBook = remember(lines,lab.book) { lab.forSheet(lines) }
    val f=lab.formula.copy(lines=lines)
    var count by rememberSaveable(f.id) { mutableIntStateOf(0) }
    var armed by remember { mutableStateOf(false) }
    var saved by rememberSaveable { mutableStateOf(false) }
    val view=LocalView.current
    DisposableEffect(view) {
        val prior=view.keepScreenOn
        view.keepScreenOn=true
        onDispose { view.keepScreenOn=prior }
    }
    LaunchedEffect(count) { armed=false;delay(450);armed=true }
    Column(Modifier.fillMaxSize().padding(vertical=12.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
        Folio("ACCORD   /   " + (count.coerceAtMost(f.lines.size)).toString().padStart(2,'0'))
        Heading(f.name)
        LinearProgressIndicator(progress={if(f.lines.isEmpty()) 0f else count.toFloat()/f.lines.size}, modifier=Modifier.fillMaxWidth())
        val line=f.lines.getOrNull(count)
        if(line!=null) Panel {
            Small(tr("Weigh") + "    ${count+1} / ${f.lines.size}")
            Heading(tr(lineName(line,sheetBook)))
            Text(fixed(line.grams)+" g",fontSize=42.sp,lineHeight=50.sp,fontFamily=mono,fontWeight=FontWeight.Bold)
        } else Heading(tr("All weighed"))
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            f.lines.forEachIndexed { i, l ->
                Row(Modifier.fillMaxWidth().padding(vertical=9.dp),verticalAlignment=Alignment.CenterVertically) {
                    Text(if(i<count) "☑  " else "□  ")
                    Text(tr(lineName(l,sheetBook)),Modifier.weight(1f))
                    Text(fixed(l.grams)+" g",fontFamily=mono,fontSize=14.sp)
                }
                Rule()
            }
        }
        Small(tr("Total") + "    " + fixed(f.lines.take(count).sumOf { it.grams })+" / "+fixed(f.lines.sumOf {it.grams})+" g")
        if (pro) {
            val cost = remember(f,sheetBook) { FormulaEngine.cost(FormulaEngine.mix(lines,sheetBook),sheetBook) }
            Small(tr("Cost") + "    " + (cost?.let(::fixed) ?: tr("Missing material prices")))
        }
        if(count>0) TextButton(onClick={armed=false;count--}){Text(tr("Undo"))}
        Action(tr(if(line==null) "Finish" else "Mark weighed"),{
            if(armed && !saved) {
                armed=false
                if(line!=null) count++ else {
                    saved=true;lab.complete(lines,pro)
                    val ask=lab.book.completed==3
                    close()
                    if(ask) review()
                }
            }
        },Modifier.fillMaxWidth().heightIn(min=64.dp),enabled=armed && !saved)
    }
}

@Composable fun Diary(lab: Notebook, pro: Boolean, shop: () -> Unit) {
    if(!pro) {
        Column(Modifier.padding(vertical=22.dp),verticalArrangement=Arrangement.spacedBy(14.dp)) {
            Folio("JOURNAL");Heading(tr("Keep a maturation diary"))
            Small(tr("Day 7 / 14 / 28 notes and cost per bottle"))
            Action("Accord Pro",shop)
        };return
    }
    val book=lab.book
    var batchId by rememberSaveable { mutableStateOf("") }
    var day by rememberSaveable { mutableIntStateOf(7) }
    var note by rememberSaveable { mutableStateOf("") }
    val format=remember { DateFormat.getDateInstance(DateFormat.MEDIUM) }
    Column(Modifier.verticalScroll(rememberScrollState()).padding(vertical=12.dp),verticalArrangement=Arrangement.spacedBy(10.dp)) {
        if(book.batches.isEmpty()) { Heading(tr("No batches yet"));Small(tr("Finish a weighing sheet to save a batch")) }
        book.batches.forEach { b ->
            Panel {
                Folio("BATCH  /  "+(book.batches.size-book.batches.indexOf(b)).toString().padStart(3,'0'))
                Heading(b.name)
                Small(format.format(Date(b.date))+"   ·   "+fixed(b.grams)+" g")
                Small(tr("Cost")+"   "+(b.cost?.let(::fixed) ?: tr("Missing material prices")))
                var showSheet by rememberSaveable(b.id) { mutableStateOf(false) }
                if (b.sheet.isNotEmpty()) {
                    TextButton(onClick = { showSheet = !showSheet }) { Text(tr("Weigh") + "  ▾") }
                    if (showSheet) b.sheet.forEach { Small(tr(it.name) + "    " + fixed(it.grams) + " g") }
                }
                listOf(7,14,28).forEach { d ->
                    Rule()
                    Row(Modifier.fillMaxWidth().clickable {batchId=b.id;day=d;note=b.notes[d].orEmpty()}.padding(vertical=8.dp),
                        verticalAlignment=Alignment.CenterVertically) {
                        Text("D + "+d,Modifier.weight(1f),fontFamily=mono)
                        Small(format.format(Date(b.date + TimeUnit.DAYS.toMillis(d.toLong())))+"   ✎")
                    }
                    b.notes[d]?.let {Text(it)}
                }
            }
        }
    }
    if(batchId!="") AlertDialog(onDismissRequest={batchId=""},title={Heading(tr("Note")+" · D + "+day)},
        text={OutlinedTextField(note,{note=it},minLines=3)},confirmButton={
            TextButton(onClick={lab.save(book.copy(batches=book.batches.map { if(it.id==batchId) it.copy(notes=it.notes+(day to note.trim())) else it }));batchId=""}){Text(tr("Save"))}
        },dismissButton={TextButton(onClick={batchId=""}){Text(tr("Cancel"))}})
}
