package com.laura.lathewise

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.*

@Composable fun Workbench(pro: Boolean,pay: ()->Unit,settings: ()->Unit,program: ()->Unit) {
    val shop=LocalShop.current
    val t=LocalWords.current
    val p=shop.profile
    var templates by remember { mutableStateOf(false) }
    var editing by remember { mutableIntStateOf(-1) }
    val sample=p==template(0)
    val enabled=shop["comp","true"].toBoolean() && (pro || sample)
    val r=shop["nose","0.8"].toDoubleOrNull() ?: 0.8
    val path=remember(p) { runCatching { solve(p) }.getOrDefault(emptyList()) }
    val comp=remember(path,r,enabled,p.bore) { runCatching { if(enabled) centrePath(path,r,p.bore) else emptyList() }.getOrDefault(emptyList()) }
    val tip=shop["tip",if(p.bore) "2" else "3"].toInt()
    val toolPath=remember(comp,tip,r,pro) { if(pro) comp.map { it.shift(tipDirections[tip]*r) } else emptyList() }
    var showTip by remember { mutableStateOf(false) }
    val rows=remember(path,r,comp,sample,p.bore) {
        if(path.isEmpty()) emptyList() else runCatching {
            val joins=readings(path,r.takeIf { comp.isNotEmpty() },p.bore)
            if(sample) joins.take(4) else listOf(Reading(path.first().a,comp.firstOrNull()?.a)) + joins +
                Reading(path.last().b,comp.lastOrNull()?.b)
        }.getOrDefault(emptyList())
    }
    Column(Modifier.fillMaxSize()) {
        Row(Modifier.fillMaxWidth().background(Graphite).padding(horizontal=16.dp).heightIn(min=52.dp),verticalAlignment=Alignment.CenterVertically) {
            Brand(Mint);Spacer(Modifier.width(8.dp))
            Text(t("Workbench"),Modifier.weight(1f),color=Chalk,fontSize=22.sp,fontWeight=FontWeight.Bold)
            TextButton({templates=true}) { Text("▣  "+t("Templates"),color=Chalk) }
            IconButton(settings) { Icon(Icons.Default.Settings,t("Settings"),tint=Chalk) }
        }
        BoxWithConstraints(Modifier.weight(1f)) {
            val plotHeight=(maxHeight-455.dp).coerceIn(115.dp,183.dp)
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                Column(Modifier.fillMaxWidth().background(Graphite).padding(horizontal=16.dp)) {
                    HorizontalDivider(color=Color(0xff344044))
                    Row(Modifier.fillMaxWidth().heightIn(min=42.dp),verticalAlignment=Alignment.CenterVertically) {
                        Text(t("Profile preview"),color=Chalk,fontSize=16.sp,fontWeight=FontWeight.Bold)
                        Text("   ●  "+t("Live"),color=Mint,fontSize=11.sp)
                        Spacer(Modifier.weight(1f));Text("XZ  /  mm",color=Chalk,fontFamily=Mono,fontSize=11.sp)
                    }
                    Plot(path,comp,rows,p.bore,Modifier.fillMaxWidth().height(plotHeight))
                    Row(Modifier.fillMaxWidth().heightIn(min=36.dp),verticalAlignment=Alignment.CenterVertically) {
                        Text("━  "+t("Part contour"),color=Chalk,fontSize=12.sp)
                        Text("    ┄  ",color=Amber);Text(t("Offset path"),color=Chalk,fontSize=12.sp)
                        Spacer(Modifier.weight(1f));Text("Rε $r mm",color=Chalk,fontFamily=Mono,fontSize=11.sp)
                    }
                }
                Row(Modifier.fillMaxWidth().background(cs.surfaceVariant).padding(horizontal=12.dp),verticalAlignment=Alignment.CenterVertically) {
                    listOf("OD","ID").forEachIndexed { i,k ->
                        val selected=(i==1)==p.bore
                        Surface(color=if(selected) cs.surface else Color.Transparent,shape=Shape) {
                            TextButton({ if(!selected) { shop.change(p.copy(bore=i==1));shop.set("tip",if(i==1) "2" else "3") } }) {
                                Text(t(k),fontWeight=if(selected) FontWeight.Bold else FontWeight.Normal,color=if(selected) cs.primary else cs.onSurfaceVariant)
                            }
                        }
                    }
                    Spacer(Modifier.weight(1f))
                    Row(Modifier.heightIn(min=52.dp).toggleable(enabled,role=Role.Switch) {
                        if(!pro && it) pay() else shop.set("comp",it.toString())
                    },verticalAlignment=Alignment.CenterVertically) {
                        Text(t("Nose radius compensation"),fontSize=14.sp);Spacer(Modifier.width(6.dp));Switch(enabled,null)
                    }
                }
                Column(Modifier.padding(horizontal=16.dp)) {
                    Row(verticalAlignment=Alignment.CenterVertically) {
                        Heading("Contour elements");Spacer(Modifier.weight(1f))
                        TextButton({ if(!pro && p.elements.size>=4) pay() else {
                            val last=path.lastOrNull()?.b ?: p.start
                            shop.change(p.copy(elements=p.elements+Element(Kind.CYLINDER,last.x,last.z-8)));editing=p.elements.size
                        } }) {Text("+ "+t("Add"))}
                    }
                    Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(7.dp)) {
                        p.elements.forEachIndexed { i,e ->
                            val key=when {
                                e.corner==Corner.C -> "End chamfer"
                                e.kind==Kind.CYLINDER -> "Small diameter"
                                else -> kindKey(e.kind)
                            }
                            ElementCard(key,if(e.corner==Corner.C) "C${fmt(e.size,1)}" else if(e.kind==Kind.ARC) "R${fmt(e.radius,1)}" else "Ø${fmt(e.x,1)}",
                                if(e.corner==Corner.C) "⟋" else "─") { if(!pro && i>=4) pay() else editing=i }
                            if(e.corner==Corner.R) ElementCard("Blend radius","R${fmt(e.size,1)}","◜") { if(!pro && i>=4) pay() else editing=i }
                        }
                    }
                    Spacer(Modifier.height(13.dp))
                    Row(verticalAlignment=Alignment.CenterVertically) {
                        Heading("Tangent points");Spacer(Modifier.weight(1f));Text("mm",fontFamily=Mono,fontSize=12.sp)
                    }
                    Spacer(Modifier.height(7.dp))
                    if(path.isEmpty() || enabled && comp.isEmpty()) Text(t("Check the values."),color=cs.error)
                    else CoordinateTable(rows,shop["places","3"].toInt())
                    if(toolPath.isNotEmpty()) {
                        TextButton({showTip=!showTip}) {Text(t("Tip coordinates")+"   T"+tip+"   "+if(showTip) "▴" else "▾")}
                        if(showTip) {
                            val nodes=listOf(toolPath.first().a)+toolPath.map { it.b }
                            nodes.forEachIndexed { i,node ->
                                ReadingLine((i+1).toString(),"X"+fmt(node.x,shop["places","3"].toInt())+"   Z"+fmt(node.z,shop["places","3"].toInt()))
                            }
                        }
                    }
                    Spacer(Modifier.height(6.dp))
                }
            }
        }
        Box(Modifier.padding(horizontal=16.dp,vertical=7.dp)) {
            Primary("‹/›  "+t("Generate program"),{ if(pro) program() else pay() },path.isNotEmpty() && (!enabled || comp.isNotEmpty()))
        }
    }
    if(templates) AlertDialog(onDismissRequest={templates=false},title={Heading("Templates")},text={
        Column(Modifier.verticalScroll(rememberScrollState())) { templateNames.forEachIndexed { i,k ->
            TextButton({ val selected=template(i);shop.change(selected);shop.set("tip",if(selected.bore) "2" else "3");templates=false }) {Text(t(k))}
        } }
    },confirmButton={TextButton({templates=false}) {Text(t("Close"))}})
    if(editing in p.elements.indices) EditElement(editing) { editing=-1 }
}

private fun kindKey(k: Kind)=when(k) {
    Kind.FACE -> "Face (along X)";Kind.CYLINDER -> "Diameter (along Z)";Kind.LINE -> "Line to point";Kind.ARC -> "Arc to point"
    Kind.ANGLE -> "Taper (angle)";Kind.CENTER_ARC -> "Arc by centre"
}
@Composable private fun ElementCard(key: String,value: String,icon: String,click: ()->Unit) {
    Surface(onClick=click,modifier=Modifier.width(119.dp).heightIn(min=63.dp),shape=Shape,color=cs.surface,
        border=BorderStroke(1.dp,cs.outlineVariant)) {
        Column(Modifier.padding(9.dp)) {
            Text(LocalWords.current(key),fontSize=12.sp,color=cs.onSurfaceVariant)
            Row(verticalAlignment=Alignment.CenterVertically) {
                Text(value,fontFamily=Mono,fontSize=18.sp,fontWeight=FontWeight.Bold);Spacer(Modifier.weight(1f));Text(icon,color=cs.primary)
            }
        }
    }
}
@Composable private fun CoordinateTable(rows: List<Reading>,places: Int) {
    val t=LocalWords.current
    BoxWithConstraints {
        val width=maxWidth.coerceAtLeast(335.dp*LocalDensity.current.fontScale.coerceAtLeast(1f))
        Row(Modifier.horizontalScroll(rememberScrollState())) {
            Surface(Modifier.width(width),shape=Shape,border=BorderStroke(1.dp,cs.outlineVariant)) {
                Column {
                    Row(Modifier.background(cs.surfaceVariant),verticalAlignment=Alignment.CenterVertically) {
                        Text("#",Modifier.width(32.dp),textAlign=TextAlign.Center,fontFamily=Mono)
                        listOf("Tangent point","Compensated").forEachIndexed { i,k ->
                            Column(Modifier.weight(1f).background(if(i==1) cs.primary.copy(alpha=0.07f) else Color.Transparent).padding(4.dp),horizontalAlignment=Alignment.CenterHorizontally) {
                                Text(t(k),fontSize=12.sp,fontWeight=FontWeight.Bold,color=if(i==1) cs.primary else cs.onSurface)
                                Text("X(Ø)       Z",fontFamily=Mono,fontSize=10.sp)
                            }
                        }
                    }
                    rows.forEachIndexed { i,row ->
                        HorizontalDivider(color=cs.outlineVariant)
                        Row(Modifier.heightIn(min=27.dp).semantics(mergeDescendants=true) {},verticalAlignment=Alignment.CenterVertically) {
                            Text((i+1).toString(),Modifier.width(32.dp),textAlign=TextAlign.Center,color=cs.primary,fontSize=13.sp)
                            listOf(row.point.x,row.point.z,row.compensated?.x,row.compensated?.z).forEachIndexed { j,v ->
                                Text(v?.let { fmt(it,places) } ?: "—",Modifier.weight(1f).padding(end=5.dp),fontFamily=Mono,
                                    textAlign=TextAlign.End,fontSize=13.sp,fontWeight=FontWeight.Bold,color=if(j>=2) cs.primary else cs.onSurface)
                            }
                        }
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable private fun EditElement(index: Int,close: ()->Unit) {
    val shop=LocalShop.current;val t=LocalWords.current
    val p=shop.profile;val e=p.elements[index]
    fun update(next: Element) { shop.change(shop.profile.copy(elements=shop.profile.elements.toMutableList().also { it[index]=next })) }
    ModalBottomSheet(onDismissRequest=close) {
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).imePadding().padding(16.dp),verticalArrangement=Arrangement.spacedBy(6.dp)) {
            Heading("Contour elements")
            Pick("Method",Kind.entries.map(::kindKey),kindKey(e.kind)) { label ->
                val kind=Kind.entries.first { kindKey(it)==label }
                update(e.copy(kind=kind,endAt=if(kind==Kind.ANGLE || kind==Kind.CENTER_ARC) EndAt.Z else EndAt.TARGET))
            }
            if(e.kind==Kind.ANGLE || e.kind==Kind.CENTER_ARC) {
                val ends=listOf("End X (Ø)","End Z","Auto")
                val choices=listOf(EndAt.X,EndAt.Z,EndAt.NEXT)
                Pick("End",ends,ends[choices.indexOf(e.endAt).coerceAtLeast(0)]) { update(e.copy(endAt=choices[ends.indexOf(it)])) }
                if(e.kind==Kind.ANGLE) NumericEdit("Angle °",e.degrees) { update(e.copy(degrees=it)) }
                else {
                    NumericEdit("Centre X (Ø)",e.centerX) { update(e.copy(centerX=it)) }
                    NumericEdit("Centre Z",e.centerZ) { update(e.copy(centerZ=it)) }
                }
                Row(verticalAlignment=Alignment.CenterVertically) {
                    Checkbox(e.alternate,{update(e.copy(alternate=it))});Text(t("Use the other intersection"))
                }
            }
            if(index==0) {
                NumericEdit("Start X (Ø)",p.start.x) { shop.change(shop.profile.copy(start=shop.profile.start.copy(r=it/2))) }
                NumericEdit("Start Z",p.start.z) { shop.change(shop.profile.copy(start=shop.profile.start.copy(z=it))) }
            }
            if(e.kind==Kind.FACE || e.kind==Kind.CYLINDER) {
                val target=if(e.kind==Kind.FACE) "End X (Ø)" else "End Z"
                Pick("End",listOf(target,"Auto"),if(e.endAt==EndAt.NEXT) "Auto" else target) {
                    update(e.copy(endAt=if(it=="Auto") EndAt.NEXT else EndAt.TARGET))
                }
            }
            val fixedByPrevious=p.elements.getOrNull(index-1)?.endAt==EndAt.NEXT
            if((e.kind!=Kind.CYLINDER && e.endAt!=EndAt.Z && e.endAt!=EndAt.NEXT) || (fixedByPrevious && e.kind==Kind.CYLINDER))
                NumericEdit("End X (Ø)",e.x) { update(e.copy(x=it)) }
            if((e.kind!=Kind.FACE && e.endAt!=EndAt.X && e.endAt!=EndAt.NEXT) || (fixedByPrevious && e.kind==Kind.FACE))
                NumericEdit("End Z",e.z) { update(e.copy(z=it)) }
            if(e.kind==Kind.ARC || e.kind==Kind.CENTER_ARC) {
                NumericEdit("R",e.radius) { update(e.copy(radius=it)) }
                Pick("Path",listOf("G02 clockwise","G03 counter-clockwise"),if(e.cw) "G02 clockwise" else "G03 counter-clockwise") { update(e.copy(cw=it.startsWith("G02"))) }
            }
            Pick("Tangent point",listOf("Sharp","R","C"),if(e.corner==Corner.SHARP) "Sharp" else e.corner.name) {
                update(e.copy(corner=if(it=="Sharp") Corner.SHARP else Corner.valueOf(it)))
            }
            if(e.corner!=Corner.SHARP) NumericEdit(e.corner.name,e.size) { update(e.copy(size=it)) }
            if(runCatching { solve(p) }.isFailure) Text(t("Check the values."),color=cs.error)
            Primary(t("Done"),close)
            if(p.elements.size>1) TextButton({ shop.change(p.copy(elements=p.elements.filterIndexed { i,_ -> i!=index }));close() }) {Text(t("Delete"))}
        }
    }
}
@Composable fun NumericEdit(label: String,initial: Double,change: (Double)->Unit) {
    var raw by remember(label) { mutableStateOf(initial.toString()) }
    Field(label,raw) { raw=it; it.toDoubleOrNull()?.takeIf { v -> v.isFinite() && kotlin.math.abs(v)<=1e6 }?.let(change) }
}
