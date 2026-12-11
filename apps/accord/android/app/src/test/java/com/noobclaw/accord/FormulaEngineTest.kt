package com.noobclaw.accord

import org.junit.Assert.*
import org.junit.Test

class FormulaEngineTest {
    private val book = StarterBook.create()
    private val lines = book.formulas.single().lines
    private fun eq(expected: Double, actual: Double) = assertEquals(expected, actual, 1e-8)

    @Test fun referenceBatchAndThreeUnitsRoundTrip() {
        assertEquals(53, book.materials.size)
        assertEquals(14, families.size)
        val mix = FormulaEngine.mix(lines, book)
        eq(30.0, mix.total)
        eq(6.0, mix.pure)
        eq(20.0, mix.pure / mix.total * 100)
        lines.take(3).zip(listOf(50.0,30.0,20.0)).forEach { (line, percent) ->
            val pure = mix.neat.getValue(line.ref)
            eq(percent, pure * 100 / mix.pure)
            eq(line.grams, FormulaEngine.fromPercent(percent, mix.pure - pure, line.dilution)!!)
            eq(line.grams, FormulaEngine.fromDrops(FormulaEngine.drops(line.grams,25.0),25.0))
        }
        eq(240.0, FormulaEngine.drops(12.0,20.0))
        assertNull(FormulaEngine.fromPercent(100.0,30.0,1.0))
        assertNull(FormulaEngine.fromPercent(-1.0,30.0,1.0))
        eq(0.0,FormulaEngine.fromPercent(0.0,30.0,1.0)!!)
        eq(1.0,FormulaEngine.fromPercent(100.0,0.0,1.0)!!)
    }

    @Test fun dilutionSeparatesSolventsAndAggregatesNeatMaterial() {
        val mix = FormulaEngine.mix(lines + lines[2].copy(grams=2.0),book)
        eq(1.4,mix.neat.getValue(lines[2].ref))
        eq(12.6,mix.carriers.getValue("DPG"))
        eq(13.2,mix.carriers.getValue("Ethanol"))
        eq(mix.total,mix.pure+mix.carriers.values.sum())
        eq(100*1.4/32,mix.percent(lines[2].ref))
    }

    @Test fun allSamplesConserveSharesAndDecayMonotonically() {
        val mix = FormulaEngine.mix(lines,book)
        var last = mix.remaining(0.0)
        for (step in 0..96) {
            val time = step / 4.0
            val current = mix.remaining(time)
            eq(100.0,mix.shares(time).sum())
            assertEquals(100,mix.wholeShares(time).sum())
            current.indices.forEach { assertTrue(current[it] <= last[it]) }
            last=current
        }
        eq(1.5,mix.remaining(0.5)[0]); eq(0.9,mix.remaining(3.0)[1]); eq(0.6,mix.remaining(24.0)[2])
        assertEquals(listOf(0.0,0.0,0.0), FormulaEngine.mix(emptyList(),book).shares(4.0))
    }

    @Test fun bottlePlanIncludesEthanolAndWaterByDensity() {
        val plan=FormulaEngine.bottle(lines,50.0,0.2,0.1)
        val total=50*(0.2*0.95 + 0.8*(0.9*0.789+0.1))
        eq(total*0.2, plan.lines.sumOf { it.grams })
        eq(total*0.8*0.9, plan.alcohol); eq(total*0.8*0.1,plan.water)
        eq(3.0/1.8,plan.lines[0].grams/plan.lines[1].grams)
        eq(9.0,FormulaEngine.scale(lines,90.0)[0].grams)
    }

    @Test fun nestedBasesCarryTheirOwnSolventAndScaleEachChild() {
        val inner=Formula("a","A",listOf(lines[0].copy(grams=30.0),lines[2].copy(grams=10.0)))
        val outer=Formula("b","B",listOf(Line("a",4.0,base=true),lines[1].copy(grams=6.0)))
        val nested=book.copy(formulas=book.formulas+inner+outer)
        val mix=FormulaEngine.mix(listOf(Line("b",20.0,0.5,"TEC",true)),nested)
        eq(20.0,mix.total); eq(3.0,mix.neat.getValue(lines[0].ref))
        eq(0.1,mix.neat.getValue(lines[2].ref)); eq(0.9,mix.carriers.getValue("DPG"))
        eq(10.0,mix.carriers.getValue("TEC"))
    }

    @Test(expected=IllegalArgumentException::class)
    fun cyclicReferenceIsRejectedBeforeSaving() {
        val a=Formula("a","A",listOf(Line("b",1.0,base=true)))
        val b=Formula("b","B",listOf(Line("a",1.0,base=true)))
        FormulaEngine.mix(a.lines,book.copy(formulas=listOf(a,b)))
    }

    @Test fun costAndStockIncludeSolventCarriedByTheStockDilution() {
        val catalog = book.materials.map { it.copy(cost=1.0) } +
            Material("dpg","DPG",Tier.CARRIER,"Other",cost=2.0,solvent="DPG")
        val priced = book.copy(materials=catalog)
        val mix = FormulaEngine.mix(lines,priced)
        val used = FormulaEngine.stockUsage(mix,priced)
        eq(10.8,used.getValue("dpg"))
        eq(1.2,used.getValue("Australian sandalwood oil"))
        eq(13.2,used.getValue("alcohol"))
        eq(40.8,FormulaEngine.cost(mix,priced)!!)
        assertNull(FormulaEngine.cost(mix,book))
    }

    @Test fun comparisonUsesPercentagePointsOfEntireFormula() {
        val a=FormulaEngine.mix(listOf(lines[0].copy(grams=2.0),lines[1].copy(grams=8.0)),book)
        val b=FormulaEngine.mix(listOf(lines[0].copy(grams=5.0),lines[2].copy(grams=5.0)),book)
        val diff=FormulaEngine.diff(a,b).toMap()
        eq(30.0,diff.getValue(lines[0].ref)); eq(-80.0,diff.getValue(lines[1].ref)); eq(5.0,diff.getValue(lines[2].ref))
    }
}
