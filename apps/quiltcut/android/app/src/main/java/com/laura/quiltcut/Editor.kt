package com.laura.quiltcut

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp

@Composable fun Choice(label:String,items:List<String>,index:Int,pick:(Int)->Unit) {
    var show by remember { mutableStateOf(false) }
    Box {
        OutlinedButton({show=true},Modifier.fillMaxWidth()) {Text(label+" · "+items[index]+" ▾")}
        DropdownMenu(show,{show=false}) {
            items.forEachIndexed { i,s-> DropdownMenuItem(text={Text(s)},onClick={pick(i);show=false}) }
        }
    }
}
@Composable private fun Field(label:String,value:String,numeric:Boolean=true,set:(String)->Unit) {
    OutlinedTextField(value,{set(it.take(if(numeric) 12 else 40))},Modifier.fillMaxWidth(),
        label={Text(label)},singleLine=true,keyboardOptions=KeyboardOptions(keyboardType=if(numeric) KeyboardType.Decimal else KeyboardType.Text))
}
@Composable fun Book.Editor() {
    val block=modal=="blocks"
    val old=p.blocks.getOrNull(selected) ?: Block("square",6.0,6.0,1,0)
    val fabricEdit=modal=="fabrics"
    val unit=if(m) " (cm)" else " (in)"
    val origW=if(block) old.w else p.w
    val origH=if(block) old.h else p.h
    var w by remember { mutableStateOf(display(origW,m)) }
    var h by remember { mutableStateOf(display(origH,m)) }
    var wof by remember { mutableStateOf(display(p.wof,m)) }
    var border by remember { mutableStateOf(display(p.border,m)) }
    var qty by remember { mutableStateOf(old.count.toString()) }
    var name by remember { mutableStateOf(when {
        fabricEdit && selected>=0 -> fabric(selected)
        modal=="size" -> title()
        else -> ""
    }) }
    var type by remember { mutableStateOf(old.type) }
    var a by remember { mutableIntStateOf(old.a) }
    var b by remember { mutableIntStateOf(old.b) }
    var color by remember { mutableIntStateOf(p.fabrics.getOrNull(selected)?.color ?: 0) }
    var rotate by remember { mutableStateOf(p.rotate) }
    var quarter by remember { mutableStateOf(p.quarter) }
    var bad by remember { mutableStateOf(false) }
    val freeHeight=type in listOf("panel","rectangle","border","sashing")
    fun parse(s:String,x:Double)=if(s==display(x,m)) x else inches(s,m)
    fun commit() {
        bad=true
        when(modal) {
            "size" -> {
                val width=parse(w,p.w) ?: return
                val height=parse(h,p.h) ?: return
                val roll=parse(wof,p.wof)?.takeIf { it>=10 } ?: return
                val edge=parse(border,p.border)?.takeIf { it+.5<=roll-1 } ?: return
                if(name.isBlank()) return
                change(p.copy(w=width,h=height,wof=roll,border=edge,rotate=rotate,quarter=quarter,
                    name=if(name==title()) p.name else name.trim()))
            }
            "blocks" -> {
                val x=parse(w,origW) ?: return
                val y=when {
                    freeHeight->parse(h,origH) ?: return
                    type=="geese"->x/2
                    else->x
                }
                val n=qty.toIntOrNull()?.takeIf { it in 1..999 } ?: return
                val items=p.blocks.toMutableList()
                val item=Block(type,x,y,n,a,b)
                if(selected<0) items.add(item) else items[selected]=item
                change(p.copy(blocks=items))
            }
            "fabrics" -> {
                if(name.isBlank()) return
                val items=p.fabrics.toMutableList()
                val item=if(selected>=0 && name==fabric(selected)) items[selected].copy(color=color)
                    else Fabric(name.trim(),color,true)
                if(selected<0) items.add(item) else items[selected]=item
                change(p.copy(fabrics=items))
            }
            "newproject" -> {
                if(name.isBlank()) return
                pro {
                    val list=library.projects+Project(name=name.trim(),blocks=emptyList())
                    save(library.copy(projects=list,index=list.lastIndex))
                    modal=""
                }
            }
        }
        bad=false
    }
    AlertDialog(onDismissRequest={modal=""},title={Text(t(modal))},text={
        Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(10.dp)) {
            if(modal=="projects") {
                library.projects.forEachIndexed { i,q->
                    TextButton({
                        val pick={save(library.copy(index=i));modal=""}
                        if(i==0) pick() else pro(pick)
                    }) {Text((if(i==library.index) "✓ " else "")+title(q))}
                }
                Action("+ "+t("newproject")) {pro { open("newproject") }}
                TextButton({confirm={
                    if(library.index==0) update(Project())
                    else save(library.copy(projects=library.projects.filterIndexed { i,_->i!=library.index },index=0))
                    modal=""
                }}) { Text(t(if(library.index==0)"restart" else "delete"),color=Clay) }
            } else if(!block) Field(t("name"),name,false){name=it}
            if(fabricEdit) {
                Row(Modifier.horizontalScroll(rememberScrollState())) {
                    swatches.forEachIndexed { i,id ->
                        Image(painterResource(id),t(listOf("indigo","clay","linen","sage","gold")[i]),
                            Modifier.size(48.dp).clickable { color=i }.padding(2.dp)
                                .border(if(i==color) 4.dp else 0.dp,Clay))
                    }
                }
            }
            if(block) {
                Choice(t("blocks"),types.map { t(it) },types.indexOf(type)) {type=types[it]}
                Field(t("qty"),qty){qty=it}
            }
            if(block || modal=="size") {
                Field(t("width")+unit,w){w=it}
                if(!block || freeHeight) Field(t("height")+unit,h){h=it}
                if(block) {
                    val list=p.fabrics.indices.map {fabric(it)}
                    Choice("A",list,a){a=it}
                    if(old.copy(type=type).paired) Choice("B",list,b){b=it}
                    if(type=="geese") Text("2 ∶ 1")
                } else {
                    Field(t("wof")+unit,wof){wof=it}
                    Row { listOf(40.0,42.0,44.0).forEach { x->TextButton({wof=display(x,m)}) {Text(display(x,m))} } }
                    Field(t("border")+unit,border){border=it}
                    Text(t("grain"))
                    Switch(rotate,{rotate=it})
                    Text(t("round"))
                    Options(listOf("⅛ yd","¼ yd"),if(quarter) 1 else 0){quarter=it==1}
                }
            }
            if(block && selected>=0) TextButton({change(p.copy(blocks=p.blocks.filterIndexed { i,_->i!=selected }))}) {Text(t("delete"),color=Clay)}
            if(bad) Text(t("invalid"),color=Clay)
        }
    },confirmButton={if(modal!="projects") TextButton({commit()}){Text(t("save"))}},
        dismissButton={TextButton({modal=""}){Text(t("cancel"))}})
}
