package com.laura.kilnkeep

import androidx.compose.foundation.*
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.ui.input.pointer.pointerInput
import kotlin.math.roundToInt
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

@Composable fun Store.Materials(row: Record, update: (Record)->Unit) {
    Text(t("ingredients"),style=type(24,true))
    var values by remember { mutableStateOf(row.materials.map { num(it.parts,6) }) }
    row.materials.forEachIndexed { index,m ->
        fun replace(new: Material) = update(row.copy(materials=row.materials.toMutableList().apply { set(index,new) }))
        Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(6.dp)) {
            Field(t("material"),m.name,Modifier.weight(1.8f)) { replace(m.copy(name=it)) }
            Field(if(m.extra) "+ %" else "%",values[index],Modifier.weight(1f),true) { raw ->
                values=values.toMutableList().apply { set(index,raw) }
                replace(m.copy(parts=raw.number() ?: 0.0))
            }
            IconButton({
                values=values.filterIndexed { n,_ -> n!=index }
                update(row.copy(materials=row.materials.filterIndexed { n,_ -> n!=index }))
            }) { Glyph(R.drawable.art_close,Dust,18,t("remove")) }
        }
    }
    Row {
        listOf("material","extra").forEach { key ->
            TextButton({
                values=values+""
                update(row.copy(materials=row.materials+Material("",0.0,key=="extra")))
            },Modifier.weight(1f)) { Text("＋ "+t(key)) }
        }
    }
}
private val minerals = listOf(0xffebe2cd,0xffd6bfa3,0xfff8f6ef,0xffe9dcce,0xffbf8a4f,0xffa84427,0xff314865)
@Composable fun Store.Glazes() {
    val r=recipe
    var target by remember { mutableStateOf("2000") }
    var sg by remember { mutableStateOf("1.45") }
    var unit by remember { mutableStateOf("g") }
    var custom by remember { mutableStateOf(false) }
    val batch=target.number()?.takeIf { it>0 }
    val g=batch ?: 0.0
    val amounts=if(batch==null) emptyList() else Studio.scale(g,r.materials)
    fun weight(v: Double) = num(if(unit=="g") v else Studio.oz(v),2,true)+" "+unit
    Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
        Round(R.drawable.art_back,t("back")) { page="pieces" }
        Text(t("recipe"),Modifier.weight(1f),style=type(22,true),textAlign=TextAlign.Center)
        Round(R.drawable.art_edit,t("edit")) { edit(r) }
    }
    if(recipes.isNotEmpty()) Chips(recipes.map { it.id },r.id,{ id -> recipes.first { it.id==id }.name }) { recipeID=it }
    Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(14.dp)) {
        Image(painterResource(R.drawable.art_sample),null,Modifier.size(106.dp))
        Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(7.dp)) {
            Text(r.name,style=type(32,true))
            Text(if(r.id=="blue" && r.notes.isEmpty()) t("gloss") else r.notes,style=type(14),color=Dust)
            Text("Orton "+Studio.heat(r.cone),Modifier.background(Peach,RoundedCornerShape(9.dp)).padding(7.dp),
                style=type(12,bold=true),color=Clay)
        }
    }
    Panel {
        Text(t("batch"),Modifier.fillMaxWidth(),style=type(15,bold=true),textAlign=TextAlign.Center)
        Row(verticalAlignment=Alignment.CenterVertically) {
            fun step(delta: Double) { target=num((g+delta).coerceIn(1.0,1e9)) }
            TextButton({step(-100.0)},Modifier.size(48.dp).background(Peach,CircleShape)) { Text("−",style=type(23)) }
            Text(num(g,2,true)+" g",Modifier.weight(1f).clickable { custom=!custom },style=type(if(g>=10000) 27 else 39,bold=true),textAlign=TextAlign.Center)
            TextButton({step(100.0)},Modifier.size(48.dp).background(Peach,CircleShape)) { Text("+",style=type(23)) }
        }
        Canvas(Modifier.fillMaxWidth().height(28.dp).pointerInput(Unit) {
            var start=0.0
            var delta=0f
            detectHorizontalDragGestures(onDragStart={ start=target.number() ?: 0.0; delta=0f }) { change,amount ->
                change.consume()
                delta+=amount
                target=num((start+(delta/6.4.dp.toPx()).roundToInt()*10).coerceIn(1.0,1e9))
            }
        }) {
            for(n in 0..50) {
                val x=size.width*n/50
                drawLine(if(n==25) Clay else Color(0xffa89178),Offset(x,if(n==25) 0f else if(n%5==0) 9.dp.toPx() else 19.dp.toPx()),
                    Offset(x,size.height),if(n==25) 3.dp.toPx() else 1.dp.toPx())
            }
        }
        if(custom || batch==null) Field(t("batch")+" (g)",target,numeric=true) { target=it }
    }
    Row(verticalAlignment=Alignment.CenterVertically) {
        Text(t("ingredients"),Modifier.weight(1f),style=type(24,true))
        Glyph(R.drawable.art_scaled,Leaf,16)
        Text(" "+t("scaled"),style=type(12),color=Leaf)
    }
    if(batch==null) Text(t("invalid"),color=Clay) else {
        Column {
            @Composable fun line(name: String, ratio: String, mass: String, index: Int) {
                Row(Modifier.heightIn(min=38.dp),verticalAlignment=Alignment.CenterVertically) {
                    if(index>=0) Box(Modifier.size(15.dp).background(Color(minerals[index%7]),CircleShape).border(1.dp,Line,CircleShape))
                    Text(name,Modifier.weight(1.8f).padding(start=5.dp),style=type(if(index == -1) 11 else 14,bold=index<0))
                    Text(ratio,Modifier.weight(.7f),color=Dust,style=type(13),textAlign=TextAlign.End)
                    Text(mass,Modifier.weight(1f),color=if(index == -2) Clay else Ink,style=type(14,bold=true),textAlign=TextAlign.End)
                }
                HorizontalDivider(color=Line)
            }
            line(t("material"),"%",t("weight"),-1)
            r.materials.forEachIndexed { n,m ->
                line(m.name,(if(m.extra) "+" else "")+num(amounts[n]/batch*100)+"%",weight(amounts[n]),n)
            }
            line(t("total"),num(amounts.sum()/batch*100)+"%",weight(amounts.sum()),-2)
        }
        Chips(listOf("g","oz"),unit) { unit=it }
        Panel {
            Field(t("gravity"),sg,numeric=true) { sg=it }
            val density=sg.number()
            if(density!=null && density>1 && density<2.5) Text(t("water")+"  ≈ "+num(Studio.water(amounts.sum(),density),1)+" mL",color=Leaf)
            else Text(t("invalid"),color=Clay)
            Text(t("density"),style=type(13),color=Dust)
        }
    }
    Action("＋ "+t("recipe")) { edit(Record(kind="recipe")) }
}
