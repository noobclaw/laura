package com.laura.piperule

import java.math.BigInteger
import java.util.Locale
import kotlin.math.abs
import kotlin.math.floor

// Keep keypad operands rational until the display or a transcendental operation.
data class Fraction(val n: BigInteger, val d: BigInteger = BigInteger.ONE) {
    init { require(d.signum() > 0) }
    val value get() = n.toDouble()/d.toDouble()
    fun apply(op: String, other: Fraction): Fraction {
        val (a,b) = other
        return when (op) {
            "+" -> Fraction(n*b+a*d,d*b)
            "−" -> Fraction(n*b-a*d,d*b)
            "×" -> Fraction(n*a,d*b)
            "÷", "/" -> Fraction(n*b*a.signum().toBigInteger(),d*a.abs())
            else -> error("operator")
        }
    }
    fun rounded(scale: Int): Double {
        val k = scale.toBigInteger()
        return ((n.abs()*k*2.toBigInteger()+d)/(d*2.toBigInteger())).toDouble()*n.signum()/scale
    }
}

object ImperialMathEngine {
    private val pattern = Regex("""(-)?(?:(\d+(?:\.\d+)?)')?(?:(\d+(?:\.\d+)?)")?(?:(\d+)/(\d+)|(\d+(?:\.\d+)?))?""")
    fun parse(raw: String): Fraction {
        val s = raw.replace(" ","").replace("−","-")
        require(s.length <= 24 && s.any { it.isDigit() })
        val m = requireNotNull(pattern.matchEntire(s)).groupValues
        fun num(i: Int): Fraction {
            val v = m[i].ifEmpty { "0" }.toBigDecimal()
            return Fraction(v.unscaledValue(),BigInteger.TEN.pow(v.scale()))
        }
        val end = if (m[4].isEmpty()) num(6) else num(4).apply("/",num(5))
        require(m[3].isEmpty() || m[6].isEmpty())
        val inches = num(2).apply("×",Fraction(12.toBigInteger())).apply("+",num(3)).apply("+",end)
        return if (m[1].isEmpty()) inches else inches.copy(n = -inches.n)
    }
    fun round(x: Double, d: Int) = Math.copySign(floor(abs(x)*d+0.5)/d,x)
    // A tick is binary-exact. Convert to tenths with the integer 254 before rounding.
    fun mm(x: Double,d: Int) = round(round(x,d)*254,1)/10
    fun format(x: Double,d: Int,feet: Boolean = true): String {
        val ticks = (abs(round(x,d))*d).toLong()
        val ft = if (feet) ticks/(12*d) else 0
        val whole = ticks/d-ft*12
        var top = ticks%d
        var den = d
        while (top > 0 && top%2 == 0L) { top/=2; den/=2 }
        return buildString {
            if (x < 0 && ticks > 0) append("−")
            if (ft > 0) append("$ft′ ")
            if (whole > 0 || top == 0L) append(whole)
            if (top > 0) {
                if (whole > 0) append("-")
                append("$top/$den")
            }
            append("″")
        }
    }
}
fun Double.fixed(digits: Int = 1) = String.format(Locale.US,"%."+digits+"f", this)
