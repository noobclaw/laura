package com.laura.lathewise

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*
import kotlin.math.*

private val tools=listOf("Taper","Grooving","Ellipse & parabola","Right triangle","Any triangle","Across corners","Weight","Speed & feed",
    "Roughness","G & M codes","Tip numbers","Fits ISO 286","Worm","Dovetail groove","Knurling","Figure-8 oil groove","Deep-hole drilling")
private val modes=mapOf("Taper" to listOf("OD","ID"),"Grooving" to listOf("Outer G75","Inner G75","Face G74"),
    "Ellipse & parabola" to listOf("Ellipse","Parabola"),"Any triangle" to listOf("SSS","SAS","ASA"),
    "Weight" to listOf("Round bar","Tube","Hex bar","Square bar","Plate"),"Speed & feed" to listOf("Vc m/min","Spindle speed"),
    "Dovetail groove" to listOf("OD","ID"))
private fun fields(tool: String,mode: String,extra: String): List<Pair<String,String>> = when(tool) {
    "Taper" -> listOf("D (large Ø)" to "40","d (small Ø)" to "30","Length" to "20","Cone angle α°" to "","Taper C (0.05 = 1:20)" to "","Lead-in" to "2","Run-out" to "1","Nose R" to "0.8")
    "Grooving" -> listOf("Surface Ø" to "40","Bottom Ø" to if(mode=="Inner G75") "48" else "32","Right wall Z" to "-10","Width" to "8","Tool width" to "3","Peck" to "1")
    "Ellipse & parabola" -> listOf("a (along Z)" to "20","b (radius)" to "10","P" to "5","Centre X (Ø)" to "20","Centre Z" to if(mode=="Ellipse") "-20" else "0","From Z" to "0","To Z" to "-20","Step" to "0.5")
    "Right triangle" -> listOf("a" to "3","b" to "4","c" to "","Angle A°" to "")
    "Any triangle" -> when(mode) { "SAS" -> listOf("b" to "3","c" to "4","Angle A°" to "90")
        "ASA" -> listOf("Angle A°" to "45","Angle B°" to "45","c" to "10");else -> listOf("a" to "3","b" to "4","c" to "5") }
    "Across corners" -> listOf("n" to "6","Across flats S" to "20")
    "Weight" -> listOf("a" to "40","b" to "20","Length" to "1000","Qty" to "1")
    "Speed & feed" -> listOf("Ø" to "40",mode to if(mode=="Vc m/min") "120" else "950",extra to if(extra=="f mm/r") "0.2" else "190")
    "Roughness" -> listOf("f mm/r" to "0.2","Nose R" to "0.8","Target Ra" to "1.6")
    "Fits ISO 286" -> listOf("Nominal size (mm)" to "40")
    "Worm" -> listOf("Module m" to "2","Pitch Ø d1" to "22.4","Starts" to "1","Length" to "40","Tool tip width" to "1.2")
    "Dovetail groove" -> listOf("Surface Ø" to "60","Depth" to "4","Opening width" to "10","Angle α°" to "60","Right edge Z" to "-10","Tool width" to "8")
    "Knurling" -> listOf("Module m" to "0.3","Finished Ø" to "30","Length" to "20")
    "Figure-8 oil groove" -> listOf("Bore Ø" to "40","Depth" to "1","Length" to "40","Lead" to "60","Depth per pass" to "0.2")
    else -> listOf("Drill Ø" to "10","Full-Ø depth" to "60","Point angle°" to "118","First peck" to "5","Min peck" to "1.5","Shrink ×" to "0.8")
}
data class ToolResult(val values: List<Pair<String,String>> = emptyList(),val code: String?=null)
private fun calculate(tool: String,mode: String,raw: List<String>,extra: String,extra2: String,dialect: String,digits: Int): ToolResult {
    val nums=raw.map { s -> if(s.isBlank()) null else s.toDouble().also { require(it.isFinite() && abs(it)<=1e6) } }
    fun n(i: Int)=requireNotNull(nums[i])
    fun v(i: Int)=n(i).also { require(it>0) }
    fun f(x: Double)=fmt(x,digits)
    fun result(vararg vals: Pair<String,Double>)=ToolResult(vals.map { it.first to f(it.second) })
    fun triangleResult(r: Triangle)=result("a" to r.a,"b" to r.b,"c" to r.c,"Angle A" to r.alpha,
        "Angle B" to r.beta,"C (°)" to (180-r.alpha-r.beta),"Area" to r.area)
    fun point(p: V)="X${f(p.x)}  Z${f(p.z)}"
    return when(tool) {
        "Taper" -> {
            val r=taper(nums[0],nums[1],nums[2],nums[3],nums[4],n(5),n(6),n(7),mode=="ID")
            ToolResult(listOf("D (large Ø)" to f(r.big),"d (small Ø)" to f(r.small),"Length" to f(r.length),
                "Cone angle α" to f(r.angle),"Half angle α/2" to f(r.angle/2),"Taper" to "1 : ${f(1/r.ratio)}",
                "Start (with lead-in)" to point(r.start),"End (with run-out)" to point(r.end),"With nose R compensation (tip coordinates)" to (point(r.tipStart)+"\n"+point(r.tipEnd))))
        }
        "Grooving" -> ToolResult(code=groove(mode,v(0),v(1),n(2),v(3),v(4),v(5),dialect))
        "Ellipse & parabola" -> ToolResult(code=curve(mode=="Ellipse",v(0),v(1),v(2),n(3),n(4),n(5),n(6),v(7),extra=="Macro (B)"))
        "Right triangle" -> triangleResult(rightTriangle(nums[0],nums[1],nums[2],nums[3]))
        "Any triangle" -> triangleResult(when(mode) {
            "SSS" -> triangle(v(0),v(1),v(2))
            "SAS" -> {require(v(2)<180);triangle(sqrt(v(0).pow(2)+v(1).pow(2)-2*v(0)*v(1)*cos(Math.toRadians(v(2)))),v(0),v(1))}
            else -> { val a=Math.toRadians(v(0));val b=Math.toRadians(v(1));require(a+b<PI);val k=v(2)/sin(PI-a-b);triangle(k*sin(a),k*sin(b),v(2)) }
        })
        "Across corners" -> {require(n(0)>=3 && n(0)%1==0.0);result("Across corners e" to v(1)/cos(PI/n(0)),"Side length" to v(1)*tan(PI/n(0)))}
        "Weight" -> {
            val area=when(mode) { "Tube" -> {require(n(1)>=0 && n(1)<v(0));PI*(v(0).pow(2)-n(1).pow(2))/4}
                "Hex bar" -> sqrt(3.0)*v(0).pow(2)/2;"Square bar" -> v(0).pow(2);"Plate" -> v(0)*v(1);else -> PI*v(0).pow(2)/4 }
            val kg=area*v(2)*densities.getValue(extra)/1e6
            require(v(3)%1==0.0)
            ToolResult(listOf("Density" to (f(densities.getValue(extra))+" g/cm³"),"Weight each" to (f(kg)+" kg"),"Total" to (f(kg*v(3))+" kg")))
        }
        "Speed & feed" -> {
            val rpm=if(mode=="Vc m/min") 1000*v(1)/(PI*v(0)) else v(1)
            val perRev=if(extra=="f mm/r") v(2) else v(2)/rpm
            result("Spindle speed" to rpm,"Vc m/min" to PI*v(0)*rpm/1000,"f mm/r" to perRev,"Feed per minute" to rpm*perRev)
        }
        "Roughness" -> result("Theoretical Ra" to 32.1*v(0).pow(2)/v(1),"Theoretical Rt" to 125*v(0).pow(2)/v(1),"Max feed for target" to sqrt(v(2)*v(1)/32.1))
        "Fits ISO 286" -> {
            val h=fitLimits(v(0),extra);val s=fitLimits(v(0),extra2)
            ToolResult(listOf(extra to "${f(h.second)} … ${f(h.first)}",extra2 to "${f(s.second)} … ${f(s.first)}",
                "Max clearance" to f(h.first-s.second),"Min clearance" to f(h.second-s.first)))
        }
        else -> moreTool(tool,mode,nums.map { requireNotNull(it) },dialect)
    }
}

@Composable fun ToolPage() {
    val shop=LocalShop.current;val t=LocalWords.current
    var tool by rememberSaveable { mutableStateOf("") }
    BackHandler(tool!="") {tool=""}
    if(tool.isEmpty()) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement=Arrangement.spacedBy(5.dp)) {
            SheetTitle("Shop tools")
            tools.forEach { k ->
                OutlinedCard(onClick={tool=k},modifier=Modifier.fillMaxWidth()) {
                    Row(Modifier.padding(14.dp),verticalAlignment=Alignment.CenterVertically) {
                        Glyph(2,cs.primary);Text(t(k),Modifier.weight(1f).padding(horizontal=14.dp),fontWeight=FontWeight.Bold);Text("›")
                    }
                }
            }
        }
        return
    }
    fun get(k: String,d: String)=shop["tool.$tool.$k",d]
    fun set(k: String,v: String)=shop.set("tool.$tool.$k",v)
    val dialect=shop["dialect","FANUC"]
    val options=modes[tool].orEmpty()
    val mode=get("mode",options.firstOrNull() ?: "")
    val extraOpts=when(tool) {
        "Weight" -> densities.keys.toList()
        "Speed & feed" -> listOf("f mm/r","Feed per minute")
        "Fits ISO 286" -> fitClasses.keys.filter { it.first().isUpperCase() }
        "Ellipse & parabola" -> if(dialect==dialects[0] || dialect==dialects[2]) listOf("Macro (B)","Point list") else listOf("Point list")
        else -> emptyList()
    }
    val def=if(tool=="Fits ISO 286") "H7" else extraOpts.firstOrNull().orEmpty()
    val extra=get("extra",def).takeIf { it in extraOpts } ?: def
    val extra2=get("shaft","g6")
    Column { Bar(tool) {tool=""}
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement=Arrangement.spacedBy(7.dp)) {
            if(tool=="G & M codes") {
                var query by remember { mutableStateOf("") }
                Field("FANUC / GSK 980TDb",query) {query=it}
                val codes="G00 G01 G02 G03 G04 G28 G32 G40 G41 G42 G50 G70 G71 G72 G73 G74 G75 G76 G90 G92 G94 G96 G97 G98 G99 M00 M01 M03 M04 M05 M08 M09 M30 M98 M99".split(' ')
                codes.filter { it.contains(query,true) || t("code.$it").contains(query,true) }.forEach { ReadingLine(it,t("code.$it")) }
                return@Column
            }
            if(tool=="Tip numbers") {
                Box(Modifier.fillMaxWidth().height(240.dp).background(Graphite,Shape),contentAlignment=Alignment.Center) {
                    Box(Modifier.size(98.dp).border(2.dp,Chalk,CircleShape))
                    tipDirections.take(9).forEachIndexed { i,p ->
                        Text(if(i==0) "0/9" else i.toString(),Modifier.offset((p.z*72).dp,(-p.r*72).dp),color=Mint,fontFamily=Mono,fontSize=18.sp)
                    }
                    Text("+X ↑   +Z →",Modifier.align(Alignment.TopEnd).padding(10.dp),color=Chalk)
                }
                Text(t("Rear-turret view: outer turning toward the chuck is tip 3, boring toward the chuck is tip 2."))
                return@Column
            }
            if(options.isNotEmpty()) Pick("Method",options,mode) {set("mode",it)}
            if(extraOpts.isNotEmpty()) Pick(when(tool) {"Weight" -> "Material";"Fits ISO 286" -> "Hole";"Speed & feed" -> "F";else -> "Program"},extraOpts,extra) {set("extra",it)}
            if(tool=="Fits ISO 286") Pick("Shaft",fitClasses.keys.filter { it.first().isLowerCase() },extra2) {set("shaft",it)}
            if(tool=="Taper") Text(t("Enter any three; leave the rest empty."))
            if(tool=="Right triangle") Text(t("Enter any two (one side at least)."))
            val fields=fields(tool,mode,extra)
            val values=fields.map { (label,d) -> get("$mode.$label",d) }
            fields.forEachIndexed { i,(label,_) -> Field(label,values[i]) {set("$mode.$label",it)} }
            val r=remember(tool,mode,values,extra,extra2,dialect,shop["places","3"]) {
                runCatching { calculate(tool,mode,values,extra,extra2,dialect,shop["places","3"].toInt()) }.getOrNull()
            }
            if(r==null) Text(t("Check the values."),color=cs.error)
            else {r.values.forEach { (k,v) -> ReadingLine(k,v) };r.code?.let {CodePanel(it)}}
        }
    }
}
