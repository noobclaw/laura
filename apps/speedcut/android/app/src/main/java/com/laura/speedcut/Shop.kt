package com.laura.speedcut

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.text.style.*
import androidx.compose.ui.unit.*
import kotlin.math.*

@Composable fun Store.DialogBody(nav:Navigation) {
    fun close() { nav.sheet=""; nav.revision++ }
    when(nav.sheet) {
        "settings" -> {
            Option(t("language"),detail=languageNames[languages.indexOf(lang)]) { nav.open("language") }
            Option(t("privacy")) { privacy() }
            Option(t("machines"),detail=machine.name) { nav.go(2) }
            Option(t("reset")) { cut=Cut(); close() }
            Option(t("support")) { openLink("https://256btc.com/support/") }
        }
        "language" -> languages.forEachIndexed { i,l ->
            Option(languageNames[i],color=if(lang==l) cyan else white) { settings(l); nav.open("settings") }
        }
        "material" -> materials.forEachIndexed { i,k ->
            Option(t(k),R.drawable.sc_block) {
                cut=cut.copy(material=i,speed=speeds[i]*(if(cut.metric) .3048 else 1.0))
                close()
            }
        }
        "tool" -> tools.forEachIndexed { i,k ->
            Option(t(k),artFor(i)) {
                if(i==4 && !pro) nav.go(3) else { cut=cut.preset(i); close() }
            }
        }
        "rpm","feed" -> if(cut.valid) {
            val r=cut.solve(machine,pro)
            val rpm=nav.sheet=="rpm"
            var input by remember { mutableStateOf(raw(if(rpm) r.rpm else r.feed)) }
            Entry(if(rpm) "RPM" else if(cut.metric) "mm/min" else "IPM",input) { input=it }
            val n=input.decimal() ?: 0.0
            val next=if(rpm) cut.copy(speed=n*cut.d/cut.rpmConstant) else cut.copy(chip=cut.chip*n/r.rawFeed)
            Action(t("save"),enabled=next.valid) { cut=next; close() }
        }
        "search" -> {
            var query by remember { mutableStateOf("") }
            Entry("UN · ISO · NPT",query,text=true) { query=it }
            fun norm(s:String)=s.lowercase().replace("×","x").replace(Regex("[\\s\"-]"),"")
            val results=catalog.threads.indices.filter {
                norm(catalog.threads[it].name).contains(norm(query)) || (query.equals("ISO",true) && catalog.threads[it].metric)
            }
            if(results.isEmpty()) Txt(t("nomatch"),15,muted)
            results.forEach { i ->
                Option(catalog.threads[i].label,detail=if(i>=15 && !pro) "Pro" else "") {
                    if(i>=15 && !pro) nav.go(3) else { nav.thread=i; close() }
                }
            }
        }
        "circle" -> if(pro) CircleForm()
        "add","edit" -> {
            val index=nav.edit
            val old=machines.getOrNull(index) ?: Machine("",8100.0,30.0)
            var name by remember { mutableStateOf(old.name) }
            var rpm by remember { mutableStateOf(raw(old.rpm)) }
            var hp by remember { mutableStateOf(raw(old.hp)) }
            var torque by remember { mutableStateOf(raw(old.torque)) }
            Entry(t("name"),name,text=true) { name=it }
            Entry("RPM",rpm) { rpm=it }
            Entry("HP",hp) { hp=it }
            Entry(t("torque")+" (lb·ft)",torque) { torque=it }
            val r=rpm.decimal() ?: 0.0
            val h=hp.decimal() ?: 0.0
            val q=torque.decimal() ?: -1.0
            Action(t("activate"),enabled=name.isNotBlank() && r>0 && r%1==0.0 && h>0 && q>=0) {
                val m=Machine(name.trim(),r,h,q,old.art)
                if(index<0) {
                    if(!pro && machines.size>=2) { nav.go(3); return@Action }
                    machines=machines+m
                    active=machines.lastIndex
                } else {
                    machines=machines.toMutableList().apply { set(index,m) }
                    active=index
                }
                persist(); close()
            }
            if(index>=0 && machines.size>1) Option(t("delete"),color=gold) { nav.open("delete",index) }
        }
        "delete","removetool" -> {
            val i=nav.edit
            val machineRow=nav.sheet=="delete"
            Txt(if(machineRow) machines[i].name else toolName(cards[i]),18)
            Action(t("delete")) {
                if(machineRow) {
                    machines=machines.filterIndexed { j,_ -> j!=i }
                    active=if(active==i) 0 else if(active>i) active-1 else active
                } else cards=cards.filterIndexed { j,_ -> j!=i }
                persist(); close()
            }
        }
    }
}

fun Store.report():String = buildString {
    val r=cut.solve(machine)
    appendLine("SpeedCut · "+t("setups"))
    appendLine(machine.name+" · "+num(machine.rpm)+" RPM · "+raw(machine.hp)+" HP · "+raw(machine.torque)+" lb·ft")
    appendLine(t(materials[cut.material])+" · "+t(operations[cut.mode])+" · "+toolName(cut))
    appendLine("[${cut.unit}]")
    cut.fields.forEach { i ->
        val input=cut.values[i]
        val effective=when(i) {
            0 -> input*r.rpm/r.requested
            1 -> input*(if(cut.thin) r.factor else 1.0)*r.scale
            else -> input
        }
        val adjustment=if(abs(effective-input)>1e-10) " → "+raw(effective) else ""
        appendLine(label(i)+"  "+raw(input)+adjustment)
    }
    appendLine("RCTF ×"+num(if(cut.thin) r.factor else 1.0,3))
    appendLine(num(r.rpm)+" RPM · "+num(r.feed,2)+(if(cut.metric) " mm/min" else " IPM"))
    appendLine("MRR "+num(r.mrr,2)+(if(cut.metric) " cm³/min" else " in³/min"))
    appendLine(t("spindle")+" "+num(r.power,3)+(if(cut.metric) " kW" else " HP"))
    if(r.rpmLimited || r.powerLimited) appendLine(t("limited")+(if(r.rpmLimited) " RPM" else "")+(if(r.powerLimited) " HP" else ""))
    appendLine(t("note"))
    append("Made with SpeedCut")
}
@Composable fun Store.Setups(nav:Navigation) {
    Header(t("setuptitle"),R.drawable.sc_plus,t("add")) {
        if(!pro && machines.size>=2) nav.go(3) else nav.open("add")
    }
    Row(verticalAlignment=Alignment.CenterVertically) {
        Txt(t("machines"),18,m=Modifier.weight(1f))
        Txt("${machines.size} "+t("saved"),14,muted)
    }
    machines.forEachIndexed { i,m ->
        val on=active==i
        val shape=RoundedCornerShape(16.dp)
        val bg=if(on) listOf(Color(0xFF1B303E),Color(0xFF172432)) else listOf(panel,panel)
        Box(Modifier.fillMaxWidth().clip(shape).background(Brush.linearGradient(bg)).border(1.dp,if(on) blue else edge,shape)
            .clickable { if(i>=2 && !pro) nav.go(3) else { active=i; persist() } }) {
            Row(Modifier.fillMaxWidth().heightIn(min=141.dp).padding(horizontal=10.dp,vertical=16.dp),
                verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                Art(if(m.art==1) R.drawable.sc_tormach else R.drawable.sc_haas,Modifier.fillMaxWidth(.37f).height(106.dp))
                Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(8.dp)) {
                    Txt(m.name,19,m=Modifier.padding(end=24.dp))
                    Txt(num(m.rpm)+" RPM  •  "+raw(m.hp)+" HP",14,muted)
                    if(on) Badge("● "+t("active"))
                }
            }
            Box(Modifier.align(Alignment.TopEnd).size(44.dp).clickable {
                if(i>=2 && !pro) nav.go(3) else nav.open("edit",i)
            }.semantics { contentDescription=t("edit") },contentAlignment=Alignment.Center) { Glyph(R.drawable.sc_dots,muted) }
        }
    }
    Txt(t("tooling"),18,m=Modifier.padding(top=8.dp))
    cards.forEachIndexed { i,c ->
        Row(Modifier.box().heightIn(min=84.dp),verticalAlignment=Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) {
                Option(toolName(c),artFor(c.tool),t(materials[c.material])+" · "+t(operations[c.mode])) {
                    if(!pro && (i>=2 || c.mode==2 || c.thin)) nav.go(3) else { cut=c; nav.go(0) }
                }
            }
            CircleButton(R.drawable.sc_dots,t("removetool")) { nav.open("removetool",i) }
        }
    }
    Action(t("export"),R.drawable.sc_export,cut.valid) { if(pro) share(report()) else nav.go(3) }
    Option(t("savetool")) {
        when { !cut.valid -> notifyUser("invalid"); !pro && cards.size>=2 -> nav.go(3); else -> { cards=cards+cut; persist() } }
    }
    Option(t("circle")) { if(pro) nav.open("circle") else nav.go(3) }
}
@Composable fun Store.Pro(nav:Navigation) {
    Box(Modifier.fillMaxWidth(),contentAlignment=Alignment.Center) {
        Canvas(Modifier.size(238.dp)) {
            val c=Color(0x992E7194)
            for(f in listOf(.41f,.36f,.26f,.2f)) drawCircle(c,size.width*f,style=Stroke(1f))
            repeat(72) { rotate(it*5f) { drawLine(c,Offset(center.x,size.height*.09f),Offset(center.x,size.height*(if(it%3==0) .05f else .075f))) } }
        }
        Art(R.drawable.sc_emblem,Modifier.size(218.dp))
        Box(Modifier.align(Alignment.TopEnd)) { CircleButton(R.drawable.sc_x,t("close")) { nav.go(0) } }
    }
    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.Center) {
        Text(buildAnnotatedString { append("SpeedCut "); withStyle(SpanStyle(color=gold)) { append("Pro") } },
            color=white,fontFamily=inter,fontWeight=FontWeight.Black,fontStyle=FontStyle.Italic,fontSize=38.sp,letterSpacing=(-1.7).sp)
    }
    Txt(t("tagline"),15,muted,Modifier.fillMaxWidth(),align=TextAlign.Center)
    Rule()
    val icons=listOf(R.drawable.sc_layers,R.drawable.sc_bolt,R.drawable.sc_thread,R.drawable.sc_target,R.drawable.sc_shield)
    listOf("unlimited","guard","library","extras","offline").forEachIndexed { i,k ->
        Row(Modifier.heightIn(min=30.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(14.dp)) {
            Glyph(icons[i]); Txt(t(k),16)
        }
    }
    Rule()
    if(!pro) {
        Txt(product?.oneTimePurchaseOfferDetails?.formattedPrice ?: "$14.99",42,white,Modifier.fillMaxWidth(),align=TextAlign.Center)
        Txt(t("once"),14,muted,Modifier.fillMaxWidth(),align=TextAlign.Center)
    }
    Action(t(if(pro) "forever" else "unlock"),R.drawable.sc_unlock,!busy && !pro) { buy() }
    Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
        Txt(t("restore"),13,muted,Modifier.weight(1f).clickable { connect(true) }.padding(10.dp),align=TextAlign.Center)
        Txt("•",13,muted)
        Txt(t("privacy"),13,muted,Modifier.weight(1f).clickable { privacy() }.padding(10.dp),align=TextAlign.Center)
    }
}
