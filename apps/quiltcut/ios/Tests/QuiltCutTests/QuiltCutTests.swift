import XCTest
import SwiftUI
@testable import QuiltCut

final class QuiltCutTests:XCTestCase {
    func quilt(_ count:Int) -> Project {
        var p=Project()
        p.blocks=[Block("square",4,4,count,0)]
        return p
    }
    func testSeamsAndBlocks() {
        XCTAssertEqual(seam,0.25)
        XCTAssertEqual(Project().blocks[0].pieces()[0].size,Size(36.5,48.5))
        let hst=Block("hst",6,6,3,0).pieces()
        XCTAssertEqual(hst.map(\.n),[2,2])
        XCTAssertEqual(hst[0].size,Size(6.875,6.875))
        XCTAssertEqual(Block("qst",6,6,2,0).pieces()[0].size.w,7.25)
        let geese=Block("geese",8,4,3,0).pieces()
        XCTAssertEqual(geese[0].size,Size(8.5,4.5))
        XCTAssertEqual(geese[1].size,Size(4.5,4.5))
        XCTAssertEqual(geese[1].n,6)
        for kind in ["star","nine"] {
            XCTAssertEqual(Block(kind,12,12,1,0).pieces().reduce(0) { $0+$1.n },9)
        }
        for kind in ["border","sashing","rectangle"] {
            XCTAssertEqual(Block(kind,3,12,1,0).pieces()[0].size,Size(3.5,12.5))
        }
    }
    func testSampler() {
        let p=Project()
        let tiles=p.layout()
        XCTAssertEqual(tiles.count,19)
        XCTAssertEqual(tiles.first?.x,12)
        XCTAssertEqual(tiles.first?.y,12)
        XCTAssertEqual(tiles.reduce(0.0) { $0 + $1.b.w * $1.b.h },4320)
        let plans=p.plan()
        XCTAssertEqual(plans.count,5)
        XCTAssertEqual(plans[2].needs.reduce(0) { $0+$1.n },91)
        XCTAssertTrue(plans.allSatisfy { $0.more==0 })
    }
    func testPackingAndRotation() {
        let plan=quilt(20).plan()[0]
        XCTAssertEqual(plan.left.rows.map(\.n),[9,9,2])
        XCTAssertEqual(plan.buy,13.5)
        XCTAssertEqual(plan.left.rows[0].tail,1.5)
        var wide=Project()
        wide.blocks=[Block("panel",48,24,1,0)]
        XCTAssertTrue(wide.plan()[0].base.invalid)
        wide.rotate=true
        XCTAssertEqual(wide.plan()[0].left.rows[0].size,Size(24.5,48.5))
    }
    func testRounding() {
        XCTAssertEqual(purchase(4.5),4.5)
        XCTAssertEqual(purchase(4.51),9)
        XCTAssertEqual(purchase(36.01),40.5)
        XCTAssertEqual(purchase(36.01,true),45)
        XCTAssertEqual(yards(40.5,false),"1 1/8 yd")
        XCTAssertEqual(yards(36,true),"0.9144 m")
    }
    func testRuinedReplacementUsesOffcutOnlyOnce() {
        var p=quilt(8)
        let first=p.plan()[0]
        p.cut(first,all:true)
        let completed=p.plan()[0]
        XCTAssertTrue(completed.left.rows.isEmpty)
        XCTAssertEqual(completed.stock.scraps.first?.w,6)
        p.ruin(completed,completed.stock.done[0])
        let redo=p.plan()[0]
        XCTAssertEqual(redo.stock.done[0].good,7)
        XCTAssertEqual(redo.left.rows.map(\.n),[1])
        XCTAssertEqual(redo.left.rows[0].width,6)
        XCTAssertEqual(redo.more,0)
        p.cut(redo,all:false)
        let again=p.plan()[0]
        p.ruin(again,again.stock.done[0])
        let out=p.plan()[0]
        XCTAssertEqual(out.more,4.5)
        XCTAssertEqual(out.buy,4.5)
        p.cut(out,all:false)
        XCTAssertEqual(p.plan()[0].stock.bought,9)
        XCTAssertTrue(p.plan()[0].left.rows.isEmpty)
    }
    func testPendingAndRuinedSurviveSaving() throws {
        var p=quilt(20)
        let first=p.plan()[0]
        p.cut(first,all:true)
        let done=p.plan()[0]
        p.ruin(done,done.stock.done[0])
        let stored=try JSONEncoder().encode(p)
        let restored=try JSONDecoder().decode(Project.self,from:stored)
        XCTAssertEqual(restored.plan()[0].left.rows.reduce(0) { $0+$1.n },12)
    }
    func testFabricsRemainSeparate() {
        var p=quilt(9)
        p.blocks.append(Block("square",4,4,1,1))
        let first=p.plan()[0]
        p.cut(first,all:true)
        let done=p.plan()[0]
        p.ruin(done,done.stock.done[0])
        XCTAssertEqual(p.plan()[0].more,4.5)
        XCTAssertEqual(p.plan()[1].left.rows.first?.n,1)
    }
    func testBackingAndBatting() {
        var p=Project()
        let b=p.basics()
        XCTAssertEqual(b.back,Size(68,80))
        XCTAssertEqual(b.panels,2)
        XCTAssertEqual(b.backing,162)
        p.horizontal=true
        XCTAssertEqual(p.basics().backing,139.5)
        p.horizontal=false; p.over=4
        XCTAssertEqual(p.basics().backing,153)
        p.w=76; p.over=8
        XCTAssertEqual(p.basics().panels,3)
    }
    func testBindingAndBorders() {
        var p=Project()
        let b=p.basics()
        XCTAssertEqual(b.binding,7)
        XCTAssertEqual(b.bindBuy,18)
        XCTAssertEqual(b.side,72.5)
        XCTAssertEqual(b.top,66.5)
        XCTAssertEqual(b.borders,8)
        XCTAssertEqual(b.borderBuy,31.5)
        p.bias=true
        XCTAssertEqual(p.basics().binding,15)
        XCTAssertEqual(p.basics().squareSize,29.75)
        XCTAssertEqual(p.basics().bindBuy,31.5)
    }
    func testMultipleBiasSquares() {
        var p=Project()
        p.w=120; p.h=140; p.wof=36; p.bias=true
        let b=p.basics()
        XCTAssertGreaterThan(b.squares,1)
        XCTAssertLessThanOrEqual(b.squareSize,36)
        let n=b.binding/b.squares
        let useful=Double(n)*sqrt(2.0)*b.squareSize-Double(n*n/2+2*n)*2.5
        XCTAssertGreaterThanOrEqual(useful*Double(b.squares),532)
        XCTAssertGreaterThanOrEqual(b.bindBuy,Double(b.squares)*b.squareSize)
    }
    func testUnitSwitching() throws {
        for x in [0.125,4.5,6.875,12.25,42,72,110.625] {
            XCTAssertEqual(try XCTUnwrap(inches(display(x,true),true)),x,accuracy:1e-8)
            XCTAssertEqual(try XCTUnwrap(inches(display(x,false),false)),x,accuracy:1e-8)
        }
        XCTAssertNil(inches("NaN",true))
        XCTAssertNil(inches("-1",false))
        XCTAssertEqual(try XCTUnwrap(inches("25,4",true)),10,accuracy:1e-8)
    }
    func testMaterialConservation() {
        var p=Project()
        for f in p.fabrics.indices {
            while true {
                let plan=p.plan()[f], stock=plan.stock
                let used=stock.done.reduce(0.0) { $0 + Double($1.good+$1.ruined) * $1.size.w * $1.size.h }
                let unused=stock.scraps.reduce(0.0) { $0 + $1.w * $1.h }
                XCTAssertEqual(stock.bought*p.wof,used+unused,accuracy:1e-8)
                if plan.left.rows.isEmpty { break }
                XCTAssertEqual(plan.more,0)
                p.cut(plan,all:true)
            }
        }
    }
    @MainActor func testProGatesPreserveSelectedTab() {
        XCTAssertEqual(tabs,["sampler","cuts","basics"])
        let book=Book()
        book.open("projects")
        book.gated(false) { XCTFail("Locked action ran") }
        XCTAssertEqual(book.modal?.id,Modal.pro.id)
        XCTAssertEqual(book.tab,0)

        for tab in [1,2] {
            book.modal=nil
            book.tab=tab
            book.export(false)
            XCTAssertEqual(book.modal?.id,Modal.pro.id)
            XCTAssertEqual(book.tab,tab)
        }

        book.modal=nil
        var ran=false
        book.gated(true) { ran=true }
        XCTAssertTrue(ran)
        XCTAssertNil(book.modal)
    }
    @MainActor func testNativeScreensAndPDF() throws {
        let book=Book(), store=Store()
        let pages=[AnyView(QuiltRoot()),AnyView(SamplerPage()),AnyView(CutPage()),AnyView(BasicsPage()),
                   AnyView(ProSheet()),AnyView(ProjectEditor(book:book,key:"size",index:-1))]
        for page in pages {
            let host=UIHostingController(rootView:page.environmentObject(book).environmentObject(store))
            host.loadViewIfNeeded()
            XCTAssertNotNil(host.view)
        }
        let data=try Data(contentsOf:book.sheetURL())
        XCTAssertTrue(data.starts(with:Data("%PDF".utf8)))
    }
}
