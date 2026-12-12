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

import android.content.res.Configuration
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject
import com.laura.piperule.ImperialMathEngine as M
import com.laura.piperule.PipeCalculations as P

val languages = listOf("en","zh-Hans","zh-Hant","ja","ko","de","fr","es","pt","it")
val names = listOf("English","简体中文","繁體中文","日本語","한국어","Deutsch","Français","Español","Português","Italiano")
val tabs = listOf(S.calc,S.specs,S.cuts,S.settings)
val modes = listOf(S.feet,S.offset,S.rolling,S.coping,S.trade)
val trades = listOf(S.slope,S.stair,S.rafter)
val scales = listOf(8,16,32,64)
val operators = listOf("+","−","×","÷")

data class Cut(val project:String,val kind:String,val length:Double,val precision:Int,val spec:String) {
    val display get() = M.format(length,precision)
    val metric get() = M.mm(length,precision).fixed()+" mm"
    fun json() = JSONArray(listOf(project,kind,length,precision,spec))
}
data class Reading(val value:Double, val geometry:Geometry?=null,
                   val table:List<Pair<Double,Double>> = emptyList(), val detail:String="", val angle:Double=0.0)

class Model(val app:Activity) {
    val prefs = app.getSharedPreferences("pipe",Context.MODE_PRIVATE)
    val store = BillingManager(app,prefs)
    val pipes = app.assets.open("asme_pipe_specs.json").bufferedReader().use { Pipe.catalog(it.readText()) }
    var lang by mutableStateOf(prefs.getString("lang","en")!!)
    private val strings = languages.associateWith { tag ->
        val config = Configuration(app.resources.configuration)
        config.setLocale(Locale.forLanguageTag(when(tag) { "zh-Hans" -> "zh-CN"; "zh-Hant" -> "zh-TW"; else -> tag }))
        app.createConfigurationContext(config)
    }
    fun t(id:Int) = strings.getValue(lang).getString(id)
    var day by mutableStateOf(prefs.getBoolean("day",false))
    var precision by mutableIntStateOf(prefs.getInt("precision",16))
    var tab by mutableIntStateOf(0)
    var paywall by mutableStateOf(false)
    var dialog by mutableIntStateOf(0)
    var pipe by mutableStateOf(pipes.first { it.nps == 4.0 })
    var schedule by mutableIntStateOf(40)
    var short by mutableStateOf(false)
    var deduct by mutableStateOf(true)
    var mode by mutableIntStateOf(1)
    var trade by mutableIntStateOf(0)
    var points by mutableIntStateOf(16)
    var field by mutableIntStateOf(0)
    var editing by mutableStateOf(false)
    var values by mutableStateOf(listOf("3'6\"","45"))
    var replace by mutableStateOf(true)
    var op by mutableStateOf("")
    var left by mutableStateOf("")
    private var accumulator by mutableStateOf<Fraction?>(null)
    private var committed by mutableStateOf<Map<Int,Fraction>>(emptyMap())
    var project by mutableStateOf(prefs.getString("project","01")!!)
    var cuts by mutableStateOf(run {
        val rows = JSONArray(prefs.getString("cuts","[]"))
        List(rows.length()) {
            val r = rows.getJSONArray(it)
            Cut(r.getString(0),r.getString(1),r.getDouble(2),r.getInt(3),r.getString(4))
        }
    })
    val spec get() = M.format(pipe.nps,16,false)+" Sch "+schedule+" · "+if(short) "SR" else "LR"
    val labels get() = when(mode) {
        0 -> listOf(S.feet)
        1 -> listOf(S.run,S.angle)
        2 -> listOf(S.roll,S.rise,S.angle)
        3 -> listOf(S.main_od,S.branch,S.angle)
        else -> if(trade==1) listOf(S.rise,S.run,S.risers) else listOf(S.run,S.rise)
    }
    fun choose(index:Int,sub:Int=0) {
        if(!store.pro && Access.locked(index,sub)) { paywall=true; return }
        mode=index; trade=sub; field=0; replace=true; op=""; left=""; accumulator=null; committed=emptyMap();editing=false
        values=when(index) {
            0 -> listOf("0")
            1 -> listOf("3'6\"","45")
            2 -> listOf("12","16","45")
            3 -> listOf("8","4","90")
            else -> listOf(listOf("144","3"),listOf("105","154","15"),listOf("144","60"))[sub]
        }
    }
    private fun operand(i:Int):Fraction {
        val value=committed[i] ?: M.parse(values[i])
        return if(i==field && op.isNotEmpty()) requireNotNull(accumulator).apply(op,value) else value
    }
    private fun commit() {
        if(op.isEmpty()) return
        val v=operand(field)
        require(abs(v.value)<1e9)
        committed=committed+(field to v)
        values=values.toMutableList().also {it[field]=v.value.fixed(6).trimEnd('0').trimEnd('.')}
        op=""; left=""; accumulator=null
    }
    fun select(i:Int) {
        if(runCatching {commit()}.isFailure) {dialog=S.invalid;return}
        field=i; replace=true; editing=true
    }
    fun key(k:String) {
        val old=values[field]
        val start=if(replace) "" else old
        val next=when(k) {
            "CLR" -> { op=""; left=""; accumulator=null; "0" }
            "=" -> {
                if(read()==null) {dialog=S.invalid; return}
                commit()
                countCalc()
                editing=false
                replace=true
                return
            }
            in operators -> {
                val v=runCatching {commit();operand(field)}.getOrNull() ?: return
                accumulator=v; left=values[field]; op=k; replace=true
                committed=committed-field
                values=values.toMutableList().also {it[field]=""}
                return
            }
            "⌫" -> old.dropLast(1)
            "±" -> if(old.startsWith("-")) old.drop(1) else "-"+old
            "ft" -> old+"'"
            "in" -> old+"\""
            "/" -> old+"/"
            "." -> if(start.isEmpty()) "0." else start+"."
            else -> start+k
        }
        if(next.length<=18) {
            committed=committed-field
            values=values.toMutableList().also { it[field]=next }
            replace=k=="CLR"
        }
    }
    fun read():Reading? = runCatching {
        val inputs = values.indices.map(::operand)
        val a=inputs[0].value
        val b=inputs.getOrNull(1)?.value ?: 0.0
        val c=inputs.getOrNull(2)?.value ?: 0.0
        require(inputs.all { abs(it.value)<1e9 })
        when(mode) {
            0 -> Reading(inputs[0].rounded(precision),detail=a.fixed(4)+"″")
            1,2 -> {
                val angle=if(mode==1) b else c
                val take=if(deduct) pipe.take(angle,short) else 0.0
                val g=if(mode==1) P.offset(a,angle,take) else P.rolling(a,b,angle,take)
                val arc=P.cutback(if(short) pipe.sr90 else pipe.lr90,angle)[1]
                Reading(g.cut,g,detail=t(S.arc)+" "+arc.fixed(3)+"″",angle=angle)
            }
            3 -> {
                val table=P.coping(a,b,points,c)
                Reading(table.maxOf { it.second },table=table,detail=t(S.wrap)+" "+(PI*b).fixed(3)+"″")
            }
            else -> when(trade) {
                0 -> {
                    val s=P.slope(a,b)
                    Reading(b,detail=s[0].fixed(3)+"%  ·  "+s[1].fixed(3)+" in/ft  ·  "+s[2].fixed(2)+"°")
                }
                1 -> {
                    val s=P.stair(a,b,c)
                    Reading(s[0],detail=t(S.tread)+" "+M.format(s[1],precision)+" × "+s[2].toInt())
                }
                else -> Reading(P.rafter(a,b),detail=t(S.rafter))
            }
        }.also { require(abs(it.value)<1e10) }
    }.getOrNull()
    private fun persist(list:List<Cut>) {
        prefs.edit().putString("cuts",JSONArray(list.map { it.json() }).toString()).putString("project",project).apply()
        cuts=list
    }
    fun remove(i:Int) = persist(cuts.toMutableList().also { it.removeAt(i) })
    fun save() {
        if(!Access.canSave(store.pro,cuts.size)) {paywall=true;return}
        val r=read()
        if(r==null || M.round(r.value,precision)<=0) {dialog=S.invalid;return}
        val kind=t(if(mode==4) trades[trade] else modes[mode])
        persist(cuts+Cut(project,kind,M.round(r.value,precision),precision,if(mode in 1..2) spec else ""))
        tab=2
        countCalc()
    }
    fun privacy() = open("https://256btc.com/privacy/piperule/?lang="+lang)
    fun open(url:String) {
        runCatching { app.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(url))) }.onFailure { dialog=S.failed }
    }
    private fun countCalc() {
        val n=prefs.getInt("count",0)+1
        prefs.edit().putInt("count",n).apply()
        if(n>=5 && cuts.isNotEmpty() && System.currentTimeMillis()-prefs.getLong("review",0)>2592000000L) {
            prefs.edit().putLong("review",System.currentTimeMillis()).apply()
            dialog=S.review
        }
    }
}
