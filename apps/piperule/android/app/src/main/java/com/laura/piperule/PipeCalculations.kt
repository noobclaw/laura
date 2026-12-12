package com.laura.piperule

import org.json.JSONObject
import kotlin.math.*

data class Flange(val od: Double, val boltCircle: Double, val boltCount: Int, val boltDiameter: Double)
data class Pipe(val nps: Double, val od: Double, val wall: Map<Int,Double>,
                val lr45: Double, val lr90: Double, val sr90: Double, val flanges: Map<Int,Flange>) {
    fun take(angle: Double, short: Boolean) = when {
        !short && angle == 45.0 -> lr45
        angle == 90.0 -> if (short) sr90 else lr90
        else -> PipeCalculations.cutback(if (short) sr90 else lr90,angle).first()
    }
    companion object {
        fun catalog(json: String): List<Pipe> {
            val arr = JSONObject(json).getJSONArray("pipes")
            return List(arr.length()) { i ->
                val p = arr.getJSONObject(i)
                val wall = p.getJSONObject("wall")
                Pipe(p.getDouble("nps"),p.getDouble("od"),
                    listOf(10,40,80,160).filterNot { wall.isNull(it.toString()) }
                        .associateWith { wall.getDouble(it.toString()) },
                    p.getDouble("lr45"),p.getDouble("lr90"),p.getDouble("sr90"),
                    listOf(150,300).associateWith {
                        val f = p.getJSONObject("flanges").getJSONObject(it.toString())
                        Flange(f.getDouble("od"),f.getDouble("boltCircle"),f.getInt("boltCount"),f.getDouble("boltDiameter"))
                    })
            }
        }
    }
}
object Access {
    fun canSave(pro: Boolean,count: Int) = pro || count < 3
    fun canUse(pro: Boolean,nps: Double,schedule: Int) = pro || nps <= 4 && schedule == 40
    fun locked(mode: Int,trade: Int) = mode == 2 || mode == 3 || mode == 4 && trade != 0
}

data class Geometry(val run: Double, val rise: Double, val travel: Double, val take: Double) {
    val cut get() = travel - 2*take
}
object PipeCalculations {
    fun cutback(radius: Double,angle: Double): List<Double> {
        val a = Math.toRadians(angle)
        return listOf(radius*tan(a/2),radius*a)
    }
    fun offset(run: Double,angle: Double,take: Double): Geometry {
        require(run > 0 && angle > 0 && angle < 90)
        val a = Math.toRadians(angle)
        return Geometry(run,run*tan(a),run/cos(a),take)
    }
    fun rolling(roll: Double,rise: Double,angle: Double,take: Double): Geometry {
        require(roll >= 0 && rise >= 0 && roll+rise > 0 && angle > 0 && angle <= 90)
        val h = hypot(roll,rise)
        val a = Math.toRadians(angle)
        return Geometry(h/tan(a),h,h/sin(a),take)
    }
    // Intersect a branch generator with the near half of a cylindrical header.
    fun coping(main: Double,branch: Double,n: Int,angle: Double = 90.0): List<Pair<Double,Double>> {
        require(main >= branch && branch > 0 && n in listOf(8,12,16,32) && angle > 0 && angle <= 90)
        val a = Math.toRadians(angle)
        val r = branch/2
        return List(n) { i ->
            val t = 2*PI*i/n
            val h = sqrt(max(0.0,main*main/4-(r*sin(t)).pow(2)))
            PI*branch*i/n to (main/2-h+r*(1-cos(t))*cos(a))/sin(a)
        }
    }
    fun slope(run: Double,rise: Double): List<Double> {
        require(run > 0)
        return listOf(100*rise/run,12*rise/run,Math.toDegrees(atan2(rise,run)))
    }
    fun stair(rise: Double,run: Double,n: Double): List<Double> {
        require(n >= 2 && n == floor(n) && run > 0 && rise > 0)
        return listOf(rise/n,run/(n-1),n-1)
    }
    fun rafter(run: Double,rise: Double): Double {
        require(run > 0 && rise >= 0)
        return hypot(run,rise)
    }
}
