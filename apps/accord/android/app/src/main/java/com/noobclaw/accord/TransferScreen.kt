package com.noobclaw.accord

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import java.io.ByteArrayOutputStream
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Composable fun TransferScreen(lab: Notebook) {
    var format by rememberSaveable { mutableStateOf(Format.CSV) }
    var status by remember { mutableStateOf("") }
    var working by remember { mutableStateOf(false) }
    var restore by remember { mutableStateOf<Book?>(null) }
    val resolver=LocalContext.current.contentResolver
    val scope=rememberCoroutineScope()
    val create=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument(format.mime)) { uri ->
        if(uri!=null) {
            val snapshot=lab.book
            working=true
            scope.launch {
                status=runCatching {
                    withContext(Dispatchers.IO) {
                        val bytes=FormulaFiles.write(format,snapshot)
                        requireNotNull(resolver.openOutputStream(uri,"wt")).use { it.write(bytes) }
                    }
                    "Done"
                }.getOrElse { "Export failed" }
                working=false
            }
        }
    }
    val open=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if(uri!=null) {
            val snapshot=lab.book
            working=true
            scope.launch {
                status=runCatching {
                    val next=withContext(Dispatchers.IO) {
                        val bytes=requireNotNull(resolver.openInputStream(uri)).use { input ->
                            val out=ByteArrayOutputStream()
                            val buf=ByteArray(8192)
                            while(true) {
                                val n=input.read(buf)
                                if(n<0) break
                                require(out.size()+n<=32*1024*1024)
                                out.write(buf,0,n)
                            };out.toByteArray()
                        }
                        FormulaFiles.read(format,bytes,snapshot)
                    }
                    if(format==Format.JSON) restore=next else lab.save(next)
                    if(format==Format.JSON) "" else "Done"
                }.getOrElse { "Invalid file" }
                working=false
            }
        }
    }
    Column(Modifier.fillMaxWidth().padding(vertical=16.dp),verticalArrangement=Arrangement.spacedBy(14.dp)) {
        Heading(lab.formula.name)
        Picker(tr("Format"),Format.entries.map {it.name},format.ordinal){if(!working) format=Format.entries[it]}
        Small(tr(when(format) {
            Format.JSON -> "Back up everything"
            Format.PDF -> "Import documents exported by Accord"
            Format.CSV, Format.Markdown -> "Material, Grams, Dilution, Solvent"
        }))
        Action(tr("Export"),{create.launch("Accord-"+(if(format==Format.JSON) "Backup" else lab.formula.name.replace(Regex("[^\\p{L}\\p{N} _-]"),"_"))+"."+format.suffix)},enabled=!working)
        OutlinedButton(enabled=!working,onClick={open.launch(arrayOf("*/*"))}) {Text(tr("Import"))}
        if(working) LinearProgressIndicator()
        if(status.isNotEmpty()) Small(tr(status))
    }
    restore?.let { next ->
        AlertDialog(onDismissRequest={restore=null},title={Heading(tr("Restore backup"))},
            text={Text(tr("Replace this device’s notebook with the backup?")+"\n"+next.formulas.size+" "+tr("Formulas"))},
            confirmButton={TextButton(onClick={lab.save(next);restore=null;status="Done"}){Text(tr("Restore"))}},
            dismissButton={TextButton(onClick={restore=null}){Text(tr("Cancel"))}})
    }
}
