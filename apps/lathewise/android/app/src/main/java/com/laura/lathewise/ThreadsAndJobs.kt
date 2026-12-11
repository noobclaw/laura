package com.laura.lathewise

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*

@Composable fun SheetTitle(key: String) {
    val t=LocalWords.current
    Row(Modifier.fillMaxWidth().padding(vertical=10.dp),verticalAlignment=Alignment.CenterVertically) {
        Brand(cs.primary);Spacer(Modifier.width(10.dp));Text(t(key),fontSize=24.sp,fontWeight=FontWeight.Bold)
    }
}
@Composable fun ReadingLine(key: String,value: String) {
    Row(Modifier.fillMaxWidth().heightIn(min=35.dp),verticalAlignment=Alignment.CenterVertically) {
        Text(LocalWords.current(key),Modifier.weight(1f),fontSize=14.sp,color=cs.onSurfaceVariant)
        Text(value,fontFamily=Mono,fontSize=14.sp,fontWeight=FontWeight.Bold)
    }
    HorizontalDivider(color=cs.outlineVariant)
}
@Composable fun ThreadPage(pro: Boolean,pay: ()->Unit) {
    val shop=LocalShop.current;val t=LocalWords.current
    fun get(k: String,default: String)=shop["thread."+k,default]
    fun set(k: String,v: String)=shop.set("thread."+k,v)
    val family=get("family","Metric")
    val cls=get("class","6g")
    val inside=cls in listOf("6H","6G")
    val d=get("d","20");val p=get("p","2.5")
    val specs=remember(family) {
        if(family=="Metric") metricTable.map { Standard(family,"M${nc(it.d).trimEnd('.')} × ${nc(it.p).trimEnd('.')}",it.d,it.p) }
        else standards.filter { it.family==family }
    }
    val selected=specs.firstOrNull { it.d==d.toDoubleOrNull() && it.p==p.toDoubleOrNull() }
    fun select(s: Standard) { set("d",s.d.toString());set("p",s.p.toString()) }
    val spec=runCatching { thread(family,d.toDouble(),p.toDouble(),selected?.gauge ?: 0.0) }.getOrNull()
    val digits=shop["places","3"].toInt()
    var expanded by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement=Arrangement.spacedBy(7.dp)) {
        SheetTitle("Threads")
        Pick("Threads",threadFamilies,family) { f ->
            set("family",f);expanded=false
            val default=standards.firstOrNull { it.family==f && it.name.startsWith("1/2") }
            if(default!=null) select(default) else {set("d","20");set("p",if(f=="Trapezoidal Tr") "4" else "2.5")}
        }
        if(specs.isNotEmpty()) Pick("Size",specs.map { it.name },selected?.name ?: "—") { s -> select(specs.first { it.name==s }) }
        if(family in listOf("Metric","Custom 60°","Trapezoidal Tr")) {
            Field("Major Ø",d) {set("d",it)};Field("Pitch",p) {set("p",it)}
        }
        Pick("Method",listOf("6g","6h","6H","6G").takeIf { family=="Metric" } ?: listOf("External","Internal"),
            if(family=="Metric") cls else if(inside) "Internal" else "External") {
            set("class",when(it) {"Internal" -> "6H";"External" -> "6g";else -> it})
        }
        if(spec==null) { Text(t("Check the values."));return@Column }
        Heading("Basic size")
        ReadingLine("Major Ø",fmt(spec.major,digits));ReadingLine("Pitch Ø",fmt(spec.pitchD,digits))
        ReadingLine(if(inside) "Minor Ø (D1)" else "Minor Ø (d3)",fmt(if(inside) spec.minorID else spec.minorOD,digits))
        val depth=if(inside) spec.depthID else spec.depthOD
        ReadingLine("Thread depth (radius)",fmt(depth,digits))
        if(family in listOf("R","NPT")) { Text(t("Taper 1:16 on the diameter"));ReadingLine(if(family=="NPT") "Effective length L2" else "Gauge length",fmt(spec.gauge,digits)) }
        if(family=="Trapezoidal Tr") {
            val ac=spec.depthOD-spec.p/2
            Text("GB/T 5796",fontFamily=Mono)
            ReadingLine("Crest clearance ac",fmt(ac,digits));ReadingLine("Nut major Ø D4",fmt(spec.d+2*ac,digits))
            ReadingLine("Tool tip width",fmt(0.366*spec.p-0.536*ac,digits))
        }
        val lim=if(family=="Metric") limits(spec.d,spec.p,cls) else null
        if(!pro) {
            if(lim==null) Text(t("Tolerance data for this size is not in the app yet. Basic sizes above are exact."))
            Primary(t("Thread passes and limits")+"  ·  Pro",pay)
            return@Column
        }
        Heading("Tolerance limits")
        fun pair(min: Double?,max: Double?)=listOf(min,max).joinToString(" … ") { it?.let { n ->fmt(n) } ?: "—" }
        if(lim==null) Text(t("Tolerance data for this size is not in the app yet. Basic sizes above are exact."))
        else {
            ReadingLine("Major Ø",pair(lim.majorMin,lim.majorMax));ReadingLine("Pitch Ø",pair(lim.pitchMin,lim.pitchMax))
            ReadingLine("Minor Ø",pair(lim.minorMin,lim.minorMax))
        }
        Heading("Infeed (radius, cumulative)")
        infeed(depth,spec.p).forEachIndexed { i,c -> ReadingLine((i+1).toString(),fmt(c,digits)+" mm") }
        if(family=="NPT" && inside) Text(t("Internal NPT is not supported yet: its hand-tight length table is not in the app."))
        else {
            val cycle=get("cycle","G92");val length=get("length","20")
            Field("Length",length) {set("length",it)}
            Pick("Program",listOf("G92","G76"),cycle) {set("cycle",it)}
            Primary(t("Generate program"),{expanded=!expanded})
            if(expanded) {
                val code=runCatching {threadProgram(spec,inside,cycle=="G76",shop["dialect","FANUC"],length.toDouble())}.getOrNull()
                if(code==null) Text(t("Check the values.")) else CodePanel(code)
            }
        }
    }
}

@Composable fun JobsPage(onLoad: (String)->Unit) {
    val shop=LocalShop.current;val t=LocalWords.current
    var action by remember { mutableStateOf("") }
    var target by remember { mutableStateOf<SavedJob?>(null) }
    var name by remember { mutableStateOf("") }
    var type by remember { mutableStateOf("Profile") }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement=Arrangement.spacedBy(8.dp)) {
        SheetTitle("Jobs")
        Primary(t("Save job"),{name="";action="Save";target=null})
        if(shop.jobs.isEmpty()) {Heading("No saved jobs");Text(t("Save a profile or a thread to keep it here. Everything you type is also kept automatically."))}
        shop.jobs.forEach { job ->
            OutlinedCard(Modifier.fillMaxWidth()) {
                Column(Modifier.padding(12.dp)) {
                    Text(job.name,fontSize=18.sp,fontWeight=FontWeight.Bold);Text(t(job.type),color=cs.onSurfaceVariant)
                    Row { listOf("Load","Rename","Delete").forEach { a -> TextButton({
                        if(a=="Load") {shop.load(job);onLoad(job.type)} else {target=job;name=job.name;action=a}
                    }) {Text(t(a))} } }
                }
            }
        }
    }
    if(action.isNotEmpty()) AlertDialog(onDismissRequest={action=""},title={Heading(action)},text={
        Column {
            if(action=="Save") Pick("Jobs",listOf("Profile","Threads"),type) {type=it}
            if(action=="Delete") Text(name) else Field("Name",name) {name=it}
        }
    },confirmButton={TextButton({
        when(action) { "Save" -> shop.save(name.trim(),type);"Rename" -> target?.let { shop.rename(it.id,name.trim()) };"Delete" -> target?.let { shop.delete(it.id) } }
        action=""
    },enabled=name.isNotBlank()) {Text(t(action))}},dismissButton={TextButton({action=""}) {Text(t("Cancel"))}})
}
