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
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.text.input.KeyboardType
import kotlin.math.roundToInt

@Composable fun Field(s: Store,d: Layout,k: String,mod: Modifier=Modifier,locked: Boolean=false,change: (Layout)->Unit) {
    var editing by remember(k) { mutableStateOf(false) }
    Column(mod.clickable { if(locked) s.pay=true else editing=true },verticalArrangement=Arrangement.spacedBy(7.dp)) {
        Txt(s.t(k),14,false,lines=1)
        Row(Modifier.fillMaxWidth().heightIn(min=52.dp).panel(white,Color(0xffcecec9),11).padding(horizontal=12.dp,vertical=6.dp),
            verticalAlignment=Alignment.CenterVertically) {
            Txt(if(locked) "Pro" else d.display(k,s.metric),19,true,ink,Modifier.weight(1f))
            Glyph(if(locked) "lock" else "edit",16,gray)
        }
    }
    if(editing) Dialog(onDismissRequest={ editing=false }) {
        Column(Modifier.panel().verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
            val scalar=k=="pitch" || k=="count"
            val imperial=!scalar && !s.metric
            val showFeet=imperial && k in listOf("rise","span","stock","width","overhang")
            val ticks=(d.n(k)*16).roundToInt()
            var feet by remember { mutableStateOf(if(showFeet) (ticks/192).toString() else "0") }
            var whole by remember { mutableStateOf(when {
                scalar -> decimal(d.n(k))
                imperial -> (if(showFeet) ticks/16%12 else ticks/16).toString()
                else -> decimal(d.n(k)*25.4)
            }) }
            var part by remember { mutableIntStateOf(ticks%16) }
            var edited by remember { mutableStateOf(false) }
            val f=feet.toIntOrNull()
            val v=whole.replace(',','.').toDoubleOrNull()
            val value=when {
                !edited -> d.n(k)
                f==null || v==null || f<0 || v<0 || !v.isFinite() -> null
                (imperial || k=="count") && v%1.0!=0.0 -> null
                showFeet && v>=12 -> null
                scalar -> v
                imperial -> f*12.0+v+part/16.0
                else -> v/25.4
            }
            val lo=minimum.getValue(k)
            val hi=maximum.getValue(k)
            val valid=value!=null && value in lo..hi
            Txt(s.t(k),22)
            Row(horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                if(showFeet) OutlinedTextField(feet,{ feet=it.take(8); edited=true },Modifier.weight(1f),
                    label={ Text(s.t("feet")) },singleLine=true,keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Number))
                OutlinedTextField(whole,{ whole=it.take(10); edited=true },Modifier.weight(1f),singleLine=true,
                    label={ Text(when { k=="pitch" -> "/ 12"; k=="count" -> s.t(k); imperial -> s.t("inch"); else -> "mm" }) },
                    keyboardOptions=KeyboardOptions(keyboardType=if(imperial || k=="count") KeyboardType.Number else KeyboardType.Decimal))
            }
            if(imperial) {
                Txt(s.t("fraction"),14)
                repeat(4) { row ->
                    Row(horizontalArrangement=Arrangement.spacedBy(6.dp)) {
                        repeat(4) { col ->
                            val i=row*4+col
                            Box(Modifier.weight(1f).height(42.dp).panel(if(i==part) ink else white,edge,9)
                                .clickable { part=i; edited=true },contentAlignment=Alignment.Center) {
                                Txt(if(i==0) "0" else fraction(i),15,true,if(i==part) white else ink)
                            }
                        }
                    }
                }
            }
            if(!valid) Txt(s.t("invalid")+" · "+listOf(lo,hi).joinToString(" – ") { if(scalar) decimal(it) else measure(it,s.metric,showFeet) },14,true,rust)
            Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween) {
                TextButton(onClick={editing=false}) { Text(s.t("cancel")) }
                Button(enabled=valid,onClick={ if(value!=null) { change(d.copy(values=d.values+(k to value))); editing=false } }) { Text(s.t("apply")) }
            }
        }
    }
}
