package com.laura.kilnkeep

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.*
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.*

@Composable fun Store.Tools() {
    Text(t("studio_tools"),style=type(37,true))
    Shrinkage()
    ArchivePanel()
    Panel {
        var fast by remember { mutableStateOf(false) }
        Text("Orton · Δ06 – Δ10",style=type(24,true))
        Text(t("cones"),style=type(13),color=Dust)
        Chips(listOf("60 °C/h","150 °C/h"),if(fast) "150 °C/h" else "60 °C/h") { fast=it.startsWith("150") }
        Studio.cones.keys.forEach { cone ->
            Text(Studio.heat(cone,fast),color=if(cone=="6") Clay else Ink)
            HorizontalDivider(color=Line)
        }
    }
    Action("＋ "+t("logs"),Leaf,icon=R.drawable.art_fire) {
        edit(Record(kind="log",name=java.text.DateFormat.getDateInstance().format(java.util.Date())))
    }
    rows.filter { it.kind=="log" }.forEach { row ->
        TextButton({edit(row)}) { Text(row.name+" · Δ"+row.cone) }
    }
}
@Composable fun Store.Shrinkage() {
    var expanded by remember { mutableStateOf(false) }
    var mode by remember { mutableStateOf("wet") }
    var rate by remember { mutableStateOf("12") }
    var raw by remember { mutableStateOf("4.83") }
    var done by remember { mutableStateOf("4.25") }
    var volume by remember { mutableStateOf("17.6") }
    var unit by remember { mutableStateOf("in") }
    var capacity by remember { mutableStateOf("fl oz") }
    val w=raw.number() ?: 0.0
    val f=done.number() ?: 0.0
    val percent=if(mode=="measured") {
        if(w>=f && f>0) Studio.measured(w,f) else null
    } else rate.number()?.takeIf { it<100 }
    val v=volume.number() ?: 0.0
    val ok=percent!=null && (if(mode=="wet") f>0 else w>0) && v>0
    val s=percent ?: 0.0
    Panel {
        Row(verticalAlignment=Alignment.CenterVertically) {
            Text(t("shrink"),Modifier.weight(1f),style=type(24,true))
            TextButton({expanded=!expanded},colors=ButtonDefaults.textButtonColors(containerColor=Peach)) {
                Text(if(percent!=null) num(s)+"% " else "— ")
                Glyph(R.drawable.art_edit,Clay,15,t("edit"))
            }
        }
        if(ok) {
            Row(Modifier.fillMaxWidth().clickable { expanded=!expanded },verticalAlignment=Alignment.CenterVertically) {
                for(n in 0..1) {
                    val factor=if(n==0) 1f else (1-s/100).toFloat()
                    val color=if(n==0) Color(0xffb36441) else Leaf
                    Column(Modifier.weight(1f),horizontalAlignment=Alignment.CenterHorizontally) {
                        Box(Modifier.fillMaxWidth().height(128.dp),contentAlignment=Alignment.BottomCenter) {
                            Image(painterResource(if(n==0) R.drawable.art_wetjar else R.drawable.art_dryjar),null,
                                Modifier.fillMaxWidth(factor).height((102*factor).dp))
                            Canvas(Modifier.fillMaxSize()) {
                                val dx=minOf(size.width*.42f,52.dp.toPx())*factor
                                val y=size.height-(110*factor).dp.toPx()
                                drawLine(color,Offset(center.x-dx,y),Offset(center.x+dx,y),1.dp.toPx())
                                for(x in listOf(center.x-dx,center.x+dx)) drawLine(color,Offset(x,y-4.dp.toPx()),Offset(x,y+7.dp.toPx()),1.dp.toPx())
                            }
                        }
                        Text(t(if(n==0) "wet" else "fired"),style=type(14),color=Dust)
                        val result=if(n==0) { if(mode=="wet") Studio.wet(f,s) else w }
                            else if(mode=="fired") Studio.fired(w,s) else f
                        Text(num(result)+(if(unit=="in") "″" else " "+unit),style=type(22,bold=true),color=if(n==0) Ink else Leaf)
                    }
                    if(n==0) Text("→",style=type(25),color=Dust)
                }
            }
            HorizontalDivider(color=Line)
            Row(Modifier.fillMaxWidth().clickable { expanded=!expanded },verticalAlignment=Alignment.CenterVertically) {
                Glyph(R.drawable.art_cube,Dust,19)
                Text(" "+t("volume"),Modifier.weight(1f))
                Text(num(v,1)+" → "+"%.1f".format(java.util.Locale.US,Studio.volume(v,s))+" "+capacity,color=Leaf,style=type(15,bold=true))
            }
        } else Text(t("invalid"),color=Clay)
        if(expanded || !ok) {
            Chips(listOf("wet","fired","measured"),mode,{if(it=="measured") t(it) else "→ "+t(it)}) {mode=it}
            if(mode!="measured") Field(t("shrink")+" %",rate,numeric=true) { rate=it }
            if(mode!="wet") Field(t("wet")+" · "+unit,raw,numeric=true) { raw=it }
            if(mode!="fired") Field(t("fired")+" · "+unit,done,numeric=true) { done=it }
            Chips(listOf("in","mm","cm"),unit) { next ->
                val mm=mapOf("in" to 25.4,"mm" to 1.0,"cm" to 10.0)
                val factor=mm.getValue(unit)/mm.getValue(next)
                raw.number()?.let { raw=num(it*factor,6) }
                done.number()?.let { done=num(it*factor,6) }
                unit=next
            }
            Field(t("wet")+" · "+capacity,volume,numeric=true) { volume=it }
            Chips(listOf("fl oz","mL"),capacity) { next ->
                if(next!=capacity) {
                    val factor=if(next=="mL") 29.5735295625 else 1/29.5735295625
                    volume.number()?.let { volume=num(it*factor,6) }
                    capacity=next
                }
            }
        }
    }
}
@Composable fun Store.ArchivePanel() {
    val scope=rememberCoroutineScope()
    var incoming by remember { mutableStateOf<List<Record>?>(null) }
    var full by rememberSaveable { mutableStateOf(false) }
    var replacing by remember { mutableStateOf(false) }
    fun transfer(uri: android.net.Uri?, zip: Boolean, reading: Boolean) {
        if(uri==null || working) return
        if(zip && !pro) { pay=true; return }
        val snapshot=rows
        scope.launch {
            working=true
            try {
                val result=withContext(Dispatchers.IO) {
                    val resolver=host.contentResolver
                    if(reading) requireNotNull(resolver.openInputStream(uri)).use { vault.read(it,zip) }
                    else {
                        requireNotNull(resolver.openOutputStream(uri,"wt")).use { vault.export(snapshot,it,zip) }
                        null
                    }
                }
                if(reading) incoming=result else notifyUser("success")
            } catch (_: Exception) { notifyUser("fileerror") } finally { working=false }
        }
    }
    val zip=rememberLauncherForActivityResult(CreateDocument("application/zip")) { transfer(it,true,false) }
    val json=rememberLauncherForActivityResult(CreateDocument("application/json")) { transfer(it,false,false) }
    val opener=rememberLauncherForActivityResult(OpenDocument()) { transfer(it,full,true) }
    Panel(Color(0xffe4eee7)) {
        Row(verticalAlignment=Alignment.CenterVertically) {
            Box(Modifier.background(Color(0xffd3e5da),RoundedCornerShape(13.dp)).padding(11.dp)) {
                Glyph(R.drawable.art_vault,Leaf,27)
            }
            Text(t("vault"),Modifier.padding(start=12.dp),style=type(22,true))
        }
        Text(t("vaultinfo"),color=Dust)
        Action(t("exportzip"),Leaf,icon=R.drawable.art_export) {
            premium { if(damaged) notifyUser("fileerror") else zip.launch("KilnKeep.zip") }
        }
        Action(t("importzip"),Color.Transparent,Leaf,R.drawable.art_restore) {
            premium { full=true; opener.launch(arrayOf("application/zip","application/octet-stream","application/x-zip-compressed")) }
        }
        Text("SHA-256 · "+t("integrity"),style=type(13),color=Leaf)
        HorizontalDivider(color=Color(0xffd2e1d7))
        Text(t("metadata"),style=type(13),color=Dust)
        Row {
            TextButton({if(damaged) notifyUser("fileerror") else json.launch("KilnKeep.json")},Modifier.weight(1f)) { Text(t("exportjson"),color=Leaf) }
            TextButton({full=false; opener.launch(arrayOf("application/json","text/*","application/octet-stream"))},Modifier.weight(1f)) { Text(t("importjson"),color=Leaf) }
        }
    }
    incoming?.let { records ->
        fun cancel() { incoming=null; replacing=false }
        fun restore(replace: Boolean) {
            val next=if(replace) records else merged(rows,records)
            if(!pro && (next.count { it.kind=="piece" } > 12 || next.any { it.kind!="piece" && it !in rows })) pay=true
            else if(write(next,replace)) { draft=null; notifyUser("success") }
            cancel()
        }
        AlertDialog(onDismissRequest={cancel()},title={Text(t("verified")+" · "+records.size)},
            text={Text(if(replacing) t("warning") else if(full) t("vaultinfo") else t("metadata"))},
            confirmButton={
                Column {
                    if(!replacing && !damaged) TextButton({restore(false)}) { Text(t("merge")) }
                    if(full || damaged) TextButton({if(replacing) restore(true) else replacing=true}) { Text(t("replace")) }
                }
            },dismissButton={TextButton({cancel()}) { Text(t("cancel")) }})
    }
}
