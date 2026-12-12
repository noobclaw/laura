package com.laura.piperule

import android.app.Activity
import android.content.*
import android.net.Uri
import androidx.compose.runtime.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.*
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.platform.LocalContext
import com.laura.piperule.R.string as S
import kotlin.math.*

@Composable fun SettingsScreen(m:Model) {
    Line(64) {Label(m.t(S.settings),27)}
    Action(if(m.store.pro) "PipeRule Pro · "+m.t(S.active) else m.t(S.unlock)) { if(!m.store.pro)m.paywall=true }
    Line(64) {
        Label(m.t(S.language),16)
        Choice(names[languages.indexOf(m.lang)],names) {
            m.lang=languages[it];m.prefs.edit().putString("lang",m.lang).apply()
        }
    }
    Rule()
    TextButton({m.privacy()}) {Text(m.t(S.privacy)+" ↗")}
    Rule()
    Line(60) {
        Label(m.t(S.precision),16)
        Choice("1/"+m.precision,scales.map {"1/$it"}) {
            m.precision=scales[it];m.prefs.edit().putInt("precision",m.precision).apply()
        }
    }
    Rule()
    Line(64) {
        Label(m.t(S.daylight),15,fg,false,Modifier.weight(1f))
        Switch(m.day,{m.day=it;m.prefs.edit().putBoolean("day",it).apply()})
    }
    Rule()
    TextButton({m.store.refresh(true)}) { Text(m.t(S.restore)) }
    TextButton({m.dialog=S.review}) { Text(m.t(S.rate)) }
    TextButton({m.dialog=S.legal}) { Text(m.t(S.terms)) }
}
@Composable fun PaywallScreen(m:Model) {
    Line(54) { Brand();Label("PRO",16,accent);TextButton({m.paywall=false}) { Text("✕") } }
    Hero()
    Column(Modifier.fillMaxWidth().padding(vertical=12.dp),horizontalAlignment=Alignment.CenterHorizontally) {
        Text(m.t(S.once),fontSize=30.sp,fontWeight=FontWeight.Bold,color=fg,textAlign=androidx.compose.ui.text.style.TextAlign.Center)
        Text(m.t(S.offline),fontSize=27.sp,fontWeight=FontWeight.Bold,color=accent,textAlign=androidx.compose.ui.text.style.TextAlign.Center)
        Spacer(Modifier.height(10.dp))
        Text(m.store.price+" "+m.t(S.price),color=dim,fontSize=13.sp)
    }
    val details=listOf(m.t(S.offset)+" · "+m.t(S.travel)+" · "+m.t(S.cut),m.t(S.wrap)+" · 8 / 12 / 16 / 32",
        "ASME B36.10M · B16.9 · B16.5","PNG 1080 × 1350 · CSV")
    listOf(S.rolling,S.coping,S.full,S.unlimited).forEachIndexed { i,id ->
        Line(62) {
            Label(listOf("⇗","∪","▱","☷")[i],26,accent,false,Modifier.width(42.dp))
            Column(Modifier.weight(1f)) {Label(m.t(id),17);Label(details[i],13,dim)}
        }
        Rule()
    }
    Spacer(Modifier.height(16.dp))
    Action(m.t(S.unlock)+" — "+m.store.price) {m.store.buy()}
    Line(52) {
        listOf(S.restore,S.privacy,S.terms).forEachIndexed { i,id ->
            Text(m.t(id),color=dim,fontSize=12.sp,modifier=Modifier.weight(1f).clickable {
                when(i) {0->m.store.refresh(true);1->m.privacy();else->m.dialog=S.legal}
            }.padding(5.dp))
        }
    }
}
