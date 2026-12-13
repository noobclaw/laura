package com.laura.framecut

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import java.util.Date
import java.text.DateFormat

@Composable fun Projects(s: Store) {
    var menu by remember { mutableStateOf(false) }
    var history by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf(false) }
    var estimate by remember { mutableStateOf(false) }
    var zoom by remember { mutableStateOf(false) }
    Row(Modifier.heightIn(min=56.dp),verticalAlignment=Alignment.CenterVertically) {
        Txt(s.t("projects"),30,mod=Modifier.weight(1f))
        Box(Modifier.background(amber,CircleShape)) {
            Tool("add",s.t("newjob")) { menu=true }
            DropdownMenu(menu,{ menu=false }) {
                listOf("stair","roof").forEach { kind ->
                    DropdownMenuItem(text={Text(s.t(kind))},onClick={menu=false; s.layout=Layout(kind); s.title=""; s.page=kind})
                }
            }
        }
    }
    if(s.jobs.isEmpty()) Txt(s.t("empty"),16,false,gray,Modifier.panel().padding(20.dp))
    s.jobs.forEach { job ->
        val selected=job==s.project
        Row(Modifier.fillMaxWidth().heightIn(min=86.dp).panel(if(selected) Color(0xfffff6ea) else white,if(selected) amber else edge)
            .clickable { s.selected=job.name; history=false }.padding(13.dp),
            verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(14.dp)) {
            Box(Modifier.size(56.dp).background(ink,RoundedCornerShape(10.dp)),contentAlignment=Alignment.Center) {
                Glyph(if(job.versions.first().stair) "stairs" else "rafters",37,amber)
            }
            Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(7.dp)) {
                Txt(job.name,17,lines=2)
                val date=DateFormat.getDateTimeInstance(DateFormat.SHORT,DateFormat.SHORT).format(Date(job.at))
                Txt(s.t("rev")+" "+job.number+"  •  "+date,13,false,gray)
            }
            if(selected) Box(Modifier.background(amber,CircleShape).padding(3.dp)) { Glyph("check",16,white) }
            else Glyph("next",18,gray)
        }
    }
    val job=s.project ?: return
    val d=job.versions.first()
    Row(verticalAlignment=Alignment.CenterVertically) {
        Txt(s.t("sheet"),19,mod=Modifier.weight(1f))
        Tool("expand",s.t("expand")) { zoom=true }
    }
    Column(Modifier.panel(r=6).padding(18.dp),verticalArrangement=Arrangement.spacedBy(10.dp)) {
        Row(verticalAlignment=Alignment.CenterVertically) {
            Glyph("stairs",18,rust)
            Txt(" FrameCut",14,mod=Modifier.weight(1f))
            Txt(s.t("sheet").uppercase()+"  /  "+s.t("rev")+" "+job.number,10)
        }
        HorizontalDivider()
        Txt(job.name)
        Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(10.dp)) {
            Blueprint(s,d,Modifier.weight(1f))
            Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(8.dp)) {
                d.cuts(s.metric,s.pro,s::t).take(3).forEach { row ->
                    Row {
                        Txt(row.label,10,false,ink,Modifier.weight(1f))
                        Txt(row.value,10,mod=Modifier.widthIn(max=92.dp))
                    }
                    HorizontalDivider()
                }
            }
        }
        HorizontalDivider()
        Row { Txt("Made with FrameCut",11,false,gray,Modifier.weight(1f)); Txt("1 / 1",11,false,gray) }
    }
    Row(Modifier.fillMaxWidth().panel(Color(0xfff5eee5),Color(0xffe9d8c6)).clickable {
        if(s.pro) estimate=true else s.pay=true
    }.padding(15.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(10.dp)) {
        Glyph("lumber",26,rust)
        Txt(s.t("lumber"),15,false,ink,Modifier.weight(1f))
        val stock=d.stock()
        Txt(if(s.pro) decimal(stock.lumber().getValue("count"))+"× 2×"+decimal(stock.n("boardWidth"))+"×"+stock.display("stock",s.metric) else "Pro",15)
    }
    Action(s.t("export"),"share") { export(s,job,false) }
    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween) {
        TextButton(onClick={s.open(job,d)}) {Text(s.t("openjob"))}
        TextButton(onClick={if(s.pro) history=!history else s.pay=true}) {Text(s.t("history"))}
        TextButton(onClick={export(s,job,true)}) {Text(s.t("print"))}
    }
    if(history && s.pro) job.versions.forEachIndexed { i,item ->
        Row(Modifier.fillMaxWidth().panel().clickable {s.open(job,item)}.padding(14.dp)) {
            Txt(s.t("rev")+" "+(job.number-i),mod=Modifier.weight(1f))
            Txt(s.t(item.kind)+" · "+item.display(if(item.stair) "length" else "common",s.metric),14,false)
        }
    }
    TextButton(onClick={deleting=true}) { Text(s.t("deletejob")) }
    if(deleting) AlertDialog(onDismissRequest={deleting=false},title={Text(job.name)},
        confirmButton={ TextButton(onClick={deleting=false; s.delete(job)}) {Text(s.t("deletejob"))} },
        dismissButton={ TextButton(onClick={deleting=false}) {Text(s.t("cancel"))} })
    if(estimate) Dialog(onDismissRequest={estimate=false}) {
        var stock by remember {mutableStateOf(d.stock())}
        Column(Modifier.panel().verticalScroll(rememberScrollState()).padding(18.dp),verticalArrangement=Arrangement.spacedBy(13.dp)) {
            Txt(s.t("lumber"),21)
            listOf(if(d.stair) "width" else "count","stock","nominal","boardWidth").forEach { k ->
                Field(s,stock,k) { stock=it }
            }
            Row(verticalAlignment=Alignment.CenterVertically) {
                Txt(s.t("waste"),mod=Modifier.weight(1f))
                Switch(checked=stock.n("waste")==1.0,onCheckedChange={stock=stock.copy(values=stock.values+("waste" to if(it) 1.0 else 0.0))})
            }
            val r=stock.lumber()
            Txt(s.t("count")+"  "+decimal(r.getValue("count")),18)
            Txt(s.t("estimate")+"  "+decimal(r.getValue("estimate")),22,true,rust)
            TextButton(onClick={estimate=false}) {Text("OK")}
        }
    }
    if(zoom) Zoom(s,d) {zoom=false}
}
