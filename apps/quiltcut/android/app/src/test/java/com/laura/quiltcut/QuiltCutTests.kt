package com.laura.quiltcut

import org.junit.Assert.*
import org.junit.Test
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

class QuiltCutTests {
    private fun quilt(n:Int)=Project(blocks=listOf(Block("square",4.0,4.0,n,0)))
    private fun near(x:Double,y:Double)=assertEquals(x,y,1e-8)

    @Test fun bottomTabsExcludePro() {
        assertEquals(listOf("sampler","cuts","basics"),tabs)
    }

    @Test fun seamsAndTrianglePairs() {
        near(.25,SEAM)
        assertEquals(Size(36.5,48.5),Project().blocks.first().pieces().single().size)
        val half=Block("hst",6.0,6.0,3,0).pieces()
        assertEquals(listOf(2,2),half.map { it.n })
        near(6.875,half.first().size.w)
        near(7.25,Block("qst",6.0,6.0,2,0).pieces().first().size.w)
        val geese=Block("geese",8.0,4.0,3,0).pieces()
        assertEquals(Size(8.5,4.5),geese[0].size)
        assertEquals(6,geese[1].n)
        assertEquals(Size(4.5,4.5),geese[1].size)
    }
    @Test fun sampler() {
        val p=Project()
        val tiles=p.layout()
        assertEquals(19,tiles.size)
        near(12.0,tiles.first().x)
        near(12.0,tiles.first().y)
        near(60.0*72,tiles.sumOf { it.b.w*it.b.h })
        val plans=p.plan()
        assertEquals(5,plans.size)
        assertEquals(91,plans[2].needs.sumOf { it.n })
        assertEquals(9,Block("nine",12.0,12.0,1,0).pieces().sumOf { it.n })
        assertEquals(9,Block("star",12.0,12.0,1,0).pieces().sumOf { it.n })
        assertTrue(plans.all { it.more==0.0 })
    }
    @Test fun stripsAndGrain() {
        val plan=quilt(20).plan().single()
        assertEquals(listOf(9,9,2),plan.left.rows.map { it.n })
        near(13.5,plan.buy)
        near(1.5,plan.left.rows.first().tail)
        val wide=Project(blocks=listOf(Block("panel",48.0,24.0,1,0)))
        assertTrue(wide.plan().single().base.invalid)
        assertEquals(Size(24.5,48.5),wide.copy(rotate=true).plan().single().left.rows.single().size)
    }
    @Test fun rounding() {
        near(4.5,purchase(4.5))
        near(9.0,purchase(4.51))
        near(40.5,purchase(36.01))
        near(45.0,purchase(36.01,true))
        assertEquals("1 1/8 yd",yards(40.5,false))
        assertEquals("0.9144 m",yards(36.0,true))
    }
    @Test fun ruinedUsesActualScrapOnly() {
        var p=quilt(8)
        p=p.cut(p.plan().single(),true)
        val completed=p.plan().single()
        assertTrue(completed.left.rows.isEmpty())
        near(6.0,completed.stock.scraps.single().w)
        p=p.ruin(completed,completed.stock.done.single())
        val redo=p.plan().single()
        assertEquals(7,redo.stock.done.single().good)
        assertEquals(1,redo.left.rows.single().n)
        near(0.0,redo.more)
        near(6.0,redo.left.rows.single().width)
        p=p.cut(redo,false)
        val again=p.plan().single()
        p=p.ruin(again,again.stock.done.single())
        val out=p.plan().single()
        near(4.5,out.more)
        near(4.5,out.buy)
        val bought=p.cut(out,false).plan().single()
        near(9.0,bought.stock.bought)
        assertTrue(bought.left.rows.isEmpty())
    }
    @Test fun onlyUnfinishedAndDamagedReturn() {
        var p=quilt(20)
        p=p.cut(p.plan().first(),true)
        val plan=p.plan().first()
        val updated=p.ruin(plan,plan.stock.done.first())
        assertEquals(12,updated.plan().first().left.rows.sumOf { it.n })
        assertEquals(updated,Json.decodeFromString<Project>(Json.encodeToString(updated)))
    }
    @Test fun offcutsCannotBeCombinedAcrossFabrics() {
        val p=Project(blocks=listOf(Block("square",4.0,4.0,9,0),Block("square",4.0,4.0,1,1)))
        val next=p.cut(p.plan()[0],true)
        val plan=next.plan()[0]
        val updated=next.ruin(plan,plan.stock.done.single()).plan()
        near(4.5,updated[0].more)
        assertEquals(p.plan()[1],updated[1])
    }
    @Test fun backingAndBatting() {
        val b=Project().basics()
        assertEquals(Size(68.0,80.0),b.back)
        assertEquals(2,b.panels)
        near(162.0,b.backing)
        near(139.5,Project(horizontal=true).basics().backing)
        near(153.0,Project(over=4.0).basics().backing)
        assertEquals(3,Project(w=76.0).basics().panels)
    }
    @Test fun bindingAndBorders() {
        val b=Project().basics()
        assertEquals(7,b.binding)
        near(18.0,b.bindBuy)
        near(72.5,b.side)
        near(66.5,b.top)
        assertEquals(8,b.borders)
        near(31.5,b.borderBuy)
        val bias=Project(bias=true).basics()
        assertEquals(15,bias.binding)
        near(29.75,bias.squareSize)
        near(31.5,bias.bindBuy)
    }
    @Test fun biasBandsCanSpanSeveralSquares() {
        val b=Project(w=120.0,h=140.0,wof=36.0,bias=true).basics()
        assertTrue(b.squares>1 && b.squareSize<=36.0)
        val n=b.binding/b.squares
        val useful=n*kotlin.math.sqrt(2.0)*b.squareSize-(n*n/2+2*n)*2.5
        assertTrue(useful*b.squares>=532.0)
        assertTrue(b.bindBuy>=b.squares*b.squareSize)
    }
    @Test fun metricRoundTrip() {
        for(x in listOf(.125,4.5,6.875,12.25,42.0,72.0,110.625)) {
            near(x,inches(display(x,true),true)!!)
            near(x,inches(display(x,false),false)!!)
        }
        assertNull(inches("NaN",true))
        assertNull(inches("-5",false))
        near(10.0,inches("25,4",true)!!)
    }
    @Test fun conserveMaterialAfterEveryCut() {
        var p=Project()
        for(f in p.fabrics.indices) {
            while(true) {
                val plan=p.plan()[f]
                val stock=plan.stock
                val used=stock.done.sumOf { (it.good+it.ruined)*it.size.w*it.size.h }
                near(stock.bought*p.wof,used+stock.scraps.sumOf { it.w*it.h })
                if(plan.left.rows.isEmpty()) break
                assertEquals(0.0,plan.more,1e-7)
                p=p.cut(plan,true)
            }
        }
    }
}
