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
import android.content.ClipData
import android.content.ClipboardManager
import androidx.compose.ui.window.DialogProperties

@Composable fun Calculator(s: Store,settings: ()->Unit) {
    val d=s.layout
    var save by remember { mutableStateOf(false) }
    var zoom by remember { mutableStateOf(false) }
    var marks by remember { mutableStateOf(false) }
    Row(Modifier.heightIn(min=54.dp),verticalAlignment=Alignment.CenterVertically) {
        Txt(s.t(d.kind),30,mod=Modifier.weight(1f))
        Tool("save",s.t("save")) {
            if(!d.stair && d.n("hap")<=0) s.notifyUser("badSeat") else save=true
        }
        Tool("dots",s.t("settings"),click=settings)
    }
    Box {
        Blueprint(s,d,Modifier.fillMaxWidth())
        Box(Modifier.align(Alignment.TopEnd).padding(10.dp).panel(white.copy(alpha=0.08f),white.copy(alpha=0.2f),10)) {
            Tool("expand",s.t("expand"),white) { zoom=true }
        }
    }
    if(!d.stair) Segments(s,modes,d.mode) { if(it=="common" || s.pro) s.layout=d.copy(mode=it) else s.pay=true }
    Fields(s,d,d.fields.take(2))
    val cuts=d.cuts(s.metric,s.pro,s::t)
    Row(verticalAlignment=Alignment.CenterVertically) {
        Txt(s.t(if(d.stair) "cuts" else d.mode+"Title"),19,mod=Modifier.weight(1f))
        Row(Modifier.clickable {
            if(!d.stair && d.n("hap")<=0) { s.notifyUser("badSeat"); return@clickable }
            val text=cuts.filterNot { it.locked }.joinToString("\n") { it.label+"  "+it.value }
            s.host.getSystemService(ClipboardManager::class.java)?.setPrimaryClip(ClipData.newPlainText("FrameCut",text))
            s.notifyUser("copied")
        }.padding(vertical=5.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(6.dp)) {
            Glyph("copy",16,rust)
            Txt(s.t("copy"),14,false,rust)
        }
    }
    val count=if(d.stair) 3 else 4
    Results(s,d,cuts.take(count))
    if(d.stair) {
        val pass=d.n("pass")==1.0
        val tone=if(pass) Color(0xff116635) else Color(0xffae351c)
        Row(Modifier.fillMaxWidth().heightIn(min=72.dp).panel(if(pass) Color(0xffe9f6ed) else Color(0xffffece0),
            if(pass) Color(0xffbedfc9) else Color(0xffffb18f)).padding(horizontal=15.dp,vertical=10.dp),
            verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
            Glyph(if(pass) "shield" else "ruler",32,tone)
            Column(verticalArrangement=Arrangement.spacedBy(5.dp)) {
                Row(horizontalArrangement=Arrangement.spacedBy(8.dp),verticalAlignment=Alignment.CenterVertically) {
                    Txt("IRC R311.7",15,true,tone)
                    Txt(s.t(if(pass) "pass" else "check"),12,true,white,Modifier.background(tone,RoundedCornerShape(5.dp)).padding(4.dp))
                }
                Txt(s.t("throat")+"  "+d.display("throat",s.metric)+"  "+if(d.n("throat")>=3.5) "OK" else s.t("check"),14,false,tone)
            }
        }
    }
    Metric(s)
    Fields(s,d,d.fields.drop(2))
    if(d.stair) Segments(s,listOf("standard","flush"),if(d.n("flush")==1.0) "flush" else "standard") {
        s.layout=d.copy(values=d.values+("flush" to if(it=="flush") 1.0 else 0.0))
    }
    Results(s,d,cuts.drop(count))
    if(d.stair) {
        Txt("R ≤ 7-3/4″   ·   T ≥ 10″   ·   "+s.t("throat")+" ≥ 3-1/2″\n2R + T   24″ – 25″",14,false,gray)
        Txt(s.t("limit"),14,false,gray)
        TextButton(onClick={marks=!marks}) { Text(s.t("marks")) }
        if(marks) for(i in 1..d.n("risers").toInt()) Txt("#$i   "+measure(i*d.n("unit"),s.metric,true))
    } else if(s.pro && d.n("hap")<=0) Txt(s.t("badSeat"),16,true,rust)
    if(save) {
        var name by remember { mutableStateOf(s.title) }
        AlertDialog(onDismissRequest={save=false},title={Text(s.t("save"))},text={
            Column {
                OutlinedTextField(name,{name=it.take(40)},label={Text(s.t("name"))},singleLine=true)
                Txt(s.t(if(s.pro) "history" else "overwrite"),14,false,gray)
            }
        },confirmButton={TextButton(enabled=name.isNotBlank(),onClick={ save=false; s.save(name.trim()) }) {Text(s.t("save"))}},
            dismissButton={TextButton(onClick={save=false}) {Text(s.t("cancel"))}})
    }
    if(zoom) Zoom(s,d) {zoom=false}
}

@Composable private fun Fields(s: Store,d: Layout,keys: List<String>) {
    keys.chunked(2).forEach { pair ->
        Row(horizontalArrangement=Arrangement.spacedBy(12.dp)) {
            pair.forEach { k ->
                Field(s,d,k,Modifier.weight(1f),!s.pro && k in listOf("seat","spacing","depth","overhang")) { s.layout=it }
            }
            if(pair.size==1) Spacer(Modifier.weight(1f))
        }
    }
}
@Composable private fun Segments(s: Store,keys: List<String>,choice: String,onChange: (String)->Unit) {
    Row(Modifier.background(Color(0xffe9e7e2),RoundedCornerShape(11.dp)).padding(3.dp)) {
        keys.forEach { k ->
            val selected=k==choice
            Box(Modifier.weight(1f).heightIn(min=34.dp).clip(RoundedCornerShape(8.dp)).background(if(selected) ink else Color.Transparent)
                .clickable { onChange(k) }.padding(3.dp),contentAlignment=Alignment.Center) {
                Txt(s.t(k),14,true,if(selected) white else gray)
            }
        }
    }
}
@Composable private fun Results(s: Store,d: Layout,cuts: List<Cut>) {
    Column(Modifier.panel().padding(horizontal=15.dp)) {
        cuts.forEachIndexed { i,c ->
            val active=!d.stair && d.mode!="common" && (if(d.mode=="jack") c.icon=="jack" else c.icon=="hip")
            if(i>0) HorizontalDivider(color=edge)
            Row(Modifier.fillMaxWidth().heightIn(min=if(d.stair) 52.dp else 48.dp).clickable(enabled=c.locked) { s.pay=true },
                verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(9.dp)) {
                Glyph(c.icon,21,rust)
                Txt(c.label,16,false,ink,Modifier.weight(1f))
                if(c.locked) Glyph("lock",15,rust)
                Txt(c.value,if(c.value.length>16) 15 else 18,true,if(c.locked || active) rust else ink,Modifier.widthIn(max=188.dp))
            }
        }
    }
}
@Composable fun Zoom(s: Store,d: Layout,close: ()->Unit) {
    Dialog(onDismissRequest=close,properties=DialogProperties(usePlatformDefaultWidth=false)) {
        Column(Modifier.fillMaxSize().background(ink).safeDrawingPadding()) {
            var scale by remember { mutableFloatStateOf(1f) }
            Row(verticalAlignment=Alignment.CenterVertically) {
                Slider(value=scale,onValueChange={scale=it},modifier=Modifier.weight(1f),valueRange=1f..3f)
                Tool("close",s.t("cancel"),white,close)
            }
            BoxWithConstraints(Modifier.fillMaxSize()) {
                val w=maxWidth*scale
                Box(Modifier.verticalScroll(rememberScrollState()).horizontalScroll(rememberScrollState())) {
                    Blueprint(s,d,Modifier.width(w))
                }
            }
        }
    }
}
