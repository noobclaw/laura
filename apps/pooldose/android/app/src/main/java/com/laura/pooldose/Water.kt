package com.laura.pooldose

import org.json.*
import java.util.UUID
import java.util.Locale
import kotlin.math.max

val keys = listOf("fc","ph","ta","ch","cya","salt","temp","tds","boron","volume")
val limits = listOf(200.0,14.0,5000.0,10000.0,1000.0,100000.0,140.0,100000.0,500.0,10000000.0)
val defaults = listOf(2.0,7.8,90.0,320.0,70.0,3200.0,66.0,3200.0,0.0,15000.0)
fun num(n: Double, digits: Int = 2) = String.format(Locale.US,"%.${digits}f",n).let {
    if (digits == 0) it else it.trimEnd('0').trimEnd('.')
}
fun parse(s: String) = s.trim().replace(',','.').toDoubleOrNull()?.takeIf { it.isFinite() }
fun display(i: Int,n: Double,m: Boolean) = when {
    m && i==6 -> (n-32)*5/9
    m && i==9 -> n*Chem.liters
    else -> n
}
fun raw(i: Int,n: Double,m: Boolean) = when {
    m && i==6 -> n*9/5+32
    m && i==9 -> n/Chem.liters
    else -> n
}
fun unit(i: Int,m: Boolean) = when(i) {
    1 -> ""
    6 -> if (m) "°C" else "°F"
    9 -> if (m) "L" else "gal"
    else -> "ppm"
}
data class Water(
    val id: String = UUID.randomUUID().toString(), val name: String, val at: Long = 0,
    val swg: Boolean = true, val spa: Boolean = false, val v: List<Double> = defaults, val sample: Boolean = true
) {
    val gal get() = v[9]
    val lsi get() = Chem.lsi(v[1],v[6],v[3],v[2],v[4],max(v[7],v[5]))
    val score get() = String.format(Locale.US,"%+.2f",lsi)
    val fc get() = if (spa) listOf(3,4,5) else Chem.targets(v[4],swg)
    val valid get() = id.matches(Regex("[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}")) && at in 0..32503680000000L &&
        name.isNotBlank() && name.length <= 80 && name.trim().first() !in "=+-@" &&
        name.none { it.isISOControl() } && v.size == 10 &&
        v.indices.all { v[it] in 0.0..limits[it] } && v[1]>0 && v[6]>=32 && gal>=1
    fun goal(i: Int) = when(Chem.fields[i]) {
        "fc" -> fc[1].toDouble()
        "ph" -> 7.6
        "ta" -> 100.0
        "ch" -> 300.0
        "cya" -> if (swg) 70.0 else 40.0
        "salt" -> 3200.0
        else -> 0.0
    }
    fun amount(i: Int,current: Double,target: Double,metric: Boolean): String {
        val delta = if (i in 4..7) current-target else target-current
        val (scale,u) = Chem.convert(Chem.units[i],metric)
        val n = Chem.dose(Chem.products[i],gal,delta,v[2])*scale
        return (if (n>0 && n<.01) "<0.01" else num(n)) + " " + u
    }
    fun level(i: Int): Int {
        val range = listOf(fc[0].toDouble()..(if(spa) 5.0 else fc[1]+2.0),7.2..7.6,80.0..120.0,200.0..400.0,
            if (swg) 60.0..80.0 else 30.0..50.0,if(swg) 2700.0..3600.0 else 0.0..3600.0)[i]
        return when { v[i]<range.start -> -1; v[i]>range.endInclusive -> 1; else -> 0 }
    }
}
object Backup {
    const val header = "id,at,swg,spa,fc,ph,ta,ch,cya,salt,temp,tds,boron,volume,sample,name"
    fun encode(rows: List<Water>,csv: Boolean = false): String {
        if (csv) return header+"\n"+rows.joinToString("\n") {
            val quoted = it.name.replace("\"","\"\"")
            "${it.id},${it.at},${it.swg},${it.spa},${it.v.joinToString(",")},${it.sample},\"$quoted\""
        }
        return JSONArray().apply {
            rows.forEach { put(JSONObject().put("id",it.id).put("name",it.name).put("at",it.at)
                .put("swg",it.swg).put("spa",it.spa).put("sample",it.sample).put("v",JSONArray(it.v))) }
        }.toString()
    }
    fun decode(data: String): List<Water> {
        val text = data.removePrefix("\uFEFF").trim()
        val rows = if (text.startsWith(header)) {
            text.lines().drop(1).map { line ->
                val a = line.split(',',limit=16)
                require(a[15].startsWith('"') && a[15].endsWith('"'))
                val name = a[15].drop(1).dropLast(1).replace("\"\"","\"")
                Water(a[0],name,a[1].toLong(),a[2].toBooleanStrict(),a[3].toBooleanStrict(),a.subList(4,14).map { it.toDouble() },a[14].toBooleanStrict())
            }
        } else {
            val array = JSONArray(text)
            List(array.length()) {
                val obj = array.getJSONObject(it)
                val values = obj.getJSONArray("v")
                Water(obj.getString("id"),obj.getString("name"),obj.getLong("at"),obj.getBoolean("swg"),
                    obj.getBoolean("spa"),List(values.length()) { j -> values.getDouble(j) },obj.getBoolean("sample"))
            }
        }
        val profiles = rows.filter { it.at==0L }.map { it.id }
        val ids = profiles.toSet()
        require(ids.isNotEmpty() && ids.size==profiles.size && rows.all { it.valid && it.id in ids })
        return rows
    }
}
