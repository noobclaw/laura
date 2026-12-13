package com.laura.speedcut

import org.json.JSONObject
import kotlin.math.*

data class Machine(val name: String, val rpm: Double, val hp: Double, val torque: Double = 0.0, val art: Int = 0) {
    fun json() = JSONObject().put("name",name).put("rpm",rpm).put("hp",hp).put("torque",torque).put("art",art)
    companion object {
        fun read(o: JSONObject) = Machine(o.getString("name"),o.getDouble("rpm"),o.getDouble("hp"),o.optDouble("torque",0.0),o.optInt("art"))
    }
}
val materials = listOf("aluminum","steel","stainless","titanium")
val speeds = listOf(800.0,350.0,180.0,135.0)
val coefficients = listOf(.30,.75,1.10,1.25)
val tools = listOf("carbide3","carbide4","twist","carbidedrill","insert","face")
val operations = listOf("milling","drilling","turning")
val keys = listOf("speed","chip","diameter","flutes","doc","woc")

data class Cut(val mode: Int=0, val metric: Boolean=false, val speed: Double=800.0,
    val chip: Double=.004, val d: Double=.5, val z: Double=3.0, val doc: Double=.5,
    val woc: Double=.125, val thin: Boolean=false, val material: Int=0, val tool: Int=0) {
    val values get() = listOf(speed,chip,d,z,doc,woc)
    val fields get() = when(mode) { 1 -> listOf(0,1,2,3); 2 -> listOf(0,1,2,4); else -> (0..5).toList() }
    val unit get() = if(metric) "mm" else "in"
    val valid get() = fields.all { values[it] in 0.0000001..9999999.0 } && z%1==0.0 && (mode!=0 || woc<=d)
    fun edit(index: Int, n: Double) = when(index) {
        0 -> copy(speed=n); 1 -> copy(chip=n); 2 -> copy(d=n)
        3 -> copy(z=n); 4 -> copy(doc=n); else -> copy(woc=n)
    }
    fun units(to: Boolean): Cut {
        if(metric==to) return this
        val l=if(to) 25.4 else 1/25.4
        return copy(metric=to,speed=if(to) speed*.3048 else speed/.3048,
            d=d*l,chip=chip*l,doc=doc*l,woc=woc*l)
    }
    fun preset(i: Int): Cut {
        val mode=when(i){2,3->1; 4->2; else->0}
        val dia=listOf(.5,.375,.25,.5,1.0,2.0)[i]
        return Cut(mode=mode,material=material,tool=i,d=dia,z=listOf(3.0,4.0,2.0,2.0,1.0,5.0)[i],
            chip=listOf(.004,.003,.002,.003,.006,.005)[i],woc=dia/4,
            doc=if(mode==2) .05 else if(i==5) .08 else dia,
            speed=if(i==2) 100.0 else speeds[material]).units(metric)
    }
    val rpmConstant get() = if(metric) 1000/PI else 3.81971863
    fun solve(machine: Machine, guard: Boolean=true, k: Double=coefficients[material]): ResultCut {
        require(valid)
        val requested=speed*rpmConstant/d
        val rpm=min(machine.rpm,requested)
        val r=woc/d
        val factor=if(mode==0 && r<.5) 1/(2*sqrt(r-r*r)) else 1.0
        val feed=rpm*(if(mode==2) 1.0 else z)*chip*(if(thin && guard) factor else 1.0)
        val u=if(metric) 25.4 else 1.0
        val volume=when(mode) {
            1 -> PI*(d/u).pow(2)*feed/u/4
            2 -> 12*speed/(if(metric) .3048 else 1.0)*(rpm/requested)*(chip/u)*(doc/u)
            else -> woc/u*doc/u*feed/u
        }
        val cap=if(guard && machine.torque>0) min(machine.hp,machine.torque*rpm/5252) else machine.hp
        val ratio=if(guard) min(1.0,cap/(volume*k)) else 1.0
        val mrr=volume*ratio
        val powerUnit=if(metric) .7457 else 1.0
        return ResultCut(rpm,feed*ratio,mrr*(if(metric) 16.387064 else 1.0),
            mrr*k*powerUnit,floor(mrr*100+.5)/100*k*powerUnit,factor,
            rpm<requested,volume*k>cap,ratio,requested,feed)
    }
    fun json(): JSONObject = JSONObject().put("mode",mode).put("metric",metric).put("material",material)
        .put("tool",tool).put("thin",thin).also { o -> values.forEachIndexed { i,v -> o.put(keys[i],v) } }
    companion object {
        fun read(o: JSONObject) = Cut(o.getInt("mode"),o.getBoolean("metric"),o.getDouble("speed"),
            o.getDouble("chip"),o.getDouble("diameter"),o.getDouble("flutes"),o.getDouble("doc"),
            o.getDouble("woc"),o.getBoolean("thin"),o.getInt("material"),o.getInt("tool"))
    }
}
data class ResultCut(val rpm: Double,val feed: Double,val mrr: Double,val power: Double,
    val displayPower: Double,val factor: Double,val rpmLimited: Boolean,val powerLimited: Boolean,
    val scale: Double,val requested: Double,val rawFeed: Double)

data class ThreadSize(val name:String,val major:Double,val pitch:Double,val metric:Boolean,val e1:Double,val drill:Double) {
    val label get() = if(metric || name.startsWith("#")) name
        else name.substringBeforeLast("-")+"\"-"+name.substringAfterLast("-")
    val pipe get() = e1>0
    val pd get() = if(pipe) e1 else major-.6495190528*pitch
    val minor get() = if(pipe) e1-.8*pitch else major-1.0825317547*pitch
    fun tap(percent:Int,form:Boolean): Double {
        require(!pipe && percent in listOf(50,75))
        val height=when {
            form -> .0068*percent
            metric && percent==75 -> 1.0
            else -> 1.299038*percent/100
        }
        return major-height*pitch
    }
}
class Catalog(data:JSONObject) {
    val threads=data.getJSONArray("threads").let { a -> List(a.length()) {
        val o=a.getJSONObject(it)
        ThreadSize(o.getString("name"),o.getDouble("major"),o.getDouble("pitch"),o.getBoolean("metric"),o.getDouble("e1"),o.getDouble("drill"))
    } }
    val drills=data.getJSONObject("drills").let { d -> d.keys().asSequence().associateWith { d.getDouble(it) } }
    fun nearest(n:Double) = drills.entries.minWith(compareBy({ abs(it.value-n) }, { it.key }))
}
fun bolts(count:Int,d:Double,x:Double,y:Double,start:Double): List<Pair<Double,Double>> {
    require(count in 1..360 && d>0)
    return List(count) {
        val angle=(start+360.0*it/count)*PI/180
        (x+d*cos(angle)/2) to (y+d*sin(angle)/2)
    }
}
