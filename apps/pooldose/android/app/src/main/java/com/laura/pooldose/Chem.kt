package com.laura.pooldose

import kotlin.math.*

object Chem {
    const val liters = 3.78541
    val shapes = listOf("rect", "roundpool", "oval", "kidney")
    val products = listOf("liquid10","liquid125","hypo65","hypo73","acid31","acid14","ta31","ta14","baking","ash","calcium77","calcium100","stabilizer","salt","boric")
    val fields = listOf("fc","fc","fc","fc","ph","ph","ta","ta","ta","ph","ch","ch","cya","salt","boron")
    val units = listOf("fl oz","fl oz","oz wt","oz wt","fl oz","fl oz","fl oz","fl oz","oz wt","oz wt","oz wt","oz wt","oz wt","lb","lb")

    private fun lookup(x: Double, xs: List<Double>, ys: List<Double>): Double {
        if (x <= xs.first()) return ys.first()
        for (i in 1..xs.lastIndex) if (x <= xs[i])
            return ys[i-1] + (ys[i]-ys[i-1]) * (x-xs[i-1]) / (xs[i]-xs[i-1])
        return ys.last()
    }
    fun carbonate(ph: Double, ta: Double, cya: Double) =
        max(1.0, ta - cya * lookup(ph, listOf(7.0,7.2,7.4,7.6,7.8,8.0), listOf(.22,.26,.30,.33,.35,.36)))
    fun lsi(ph: Double, temp: Double, ch: Double, ta: Double, cya: Double, tds: Double): Double {
        val tf = lookup(temp,listOf(32.0,53.0,66.0,76.0,84.0,94.0,105.0),listOf(0.0,.3,.5,.6,.7,.8,.9))
        val solids = when { tds < 1000 -> 12.1; tds < 3000 -> 12.2; tds < 6000 -> 12.3; else -> 12.4 }
        return ph + tf + log10(max(1.0,ch)) - .4 + log10(carbonate(ph,ta,cya)) - solids
    }
    fun zone(n: Double) = when { n < -.3 -> -1; n > .3 -> 1; else -> 0 }
    fun targets(cya: Double, swg: Boolean) = listOf(
        max(if (swg) 3 else 2, (cya * (if (swg) .05 else .075)).roundToInt()),
        max(if (swg) 5 else 4, (cya * (if (swg) .075 else .115)).roundToInt()),
        max(10, (.4*cya).roundToInt())
    )
    fun volume(shape: String, l: Double, w: Double, depth: Double, b: Double) =
        depth * 7.48052 * when(shape) {
            "rect" -> l*w
            "roundpool" -> PI*l*l/4
            "oval" -> PI*l*w/4
            "kidney" -> .45*(w+b)*l
            else -> error(shape)
        }
    fun dose(product: String, gal: Double, change: Double, ta: Double): Double {
        val factor = when(product) {
            "liquid10" -> 12.8
            "liquid125" -> 10.24
            "hypo65" -> 2.05
            "hypo73" -> 1.83
            "acid31","acid14" -> (if (product == "acid31") 60.0 else 120.0)*(ta/100).coerceIn(.5,2.0)
            "ta31" -> 2.56
            "ta14" -> 5.12
            "baking" -> 2.24
            "ash" -> 30.0*ta/100
            "calcium77" -> 2.0
            "calcium100" -> 1.488
            "stabilizer" -> 1.3
            "salt" -> .0835
            "boric" -> 24.0/50
            else -> error(product)
        }
        return factor * max(0.0,change) * gal / 10000
    }
    fun convert(unit: String, metric: Boolean): Pair<Double,String> = if (!metric) 1.0 to unit else when(unit) {
        "lb" -> .45359237 to "kg"
        "fl oz" -> 29.5735295625 to "mL"
        else -> 28.349523125 to "g"
    }
}
