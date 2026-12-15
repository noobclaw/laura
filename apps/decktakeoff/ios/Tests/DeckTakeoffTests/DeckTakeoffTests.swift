import XCTest
import PDFKit
import SwiftUI
@testable import DeckTakeoff

final class DeckTakeoffTests:XCTestCase {
    let first = DeckRevision(name:"Miller",number:1,deck:Deck())
    func testSharedVectors() throws {
        struct Vector:Decodable {
            let inputs:[String:Int]
            let qty:[Int]
            let total:Int
        }
        let url = try XCTUnwrap(Bundle(for:DeckTakeoffTests.self).url(forResource:"takeoff",withExtension:"json"))
        let cases = try JSONDecoder().decode([Vector].self,from:Data(contentsOf:url))
        XCTAssertEqual(cases.count,36)
        for vector in cases {
            var d = Deck()
            for (key,value) in vector.inputs { d[key] = value }
            let rev = DeckRevision(name:"Vector",number:1,deck:d)
            try rev.verify(rev.lines)
            XCTAssertEqual(rev.lines.map(\.qty),vector.qty)
            XCTAssertEqual(rev.total,vector.total)
        }
    }
    func testCompleteOrder() {
        var d = Deck()
        XCTAssertEqual(d.rows,30)
        XCTAssertEqual(d.lines().map(\.qty),[33,16,4,2,6,6,10,32,496])
        XCTAssertEqual(first.total,581820)
        d["tax"] = 825
        d["markup"] = 1000
        let r = DeckRevision(name:"Miller",number:2,deck:d)
        XCTAssertEqual(r.markup,58182)
        XCTAssertEqual(r.tax,52800)
        XCTAssertEqual(r.total,692802)
        d["fastener"] = 1
        XCTAssertEqual(d.lines().last?.qty,960)
        d["spacing"] = 24
        XCTAssertEqual(d.joists,11)
        d["ply"] = 3
        XCTAssertEqual(d.lines()[2].qty,6)
        d["left"] = 0
        d["right"] = 0
        XCTAssertEqual(d.lines()[6].qty,4)
    }
    func testStockRounding() {
        var d = Deck()
        d["waste"] = 0
        d["stock"] = 12
        XCTAssertEqual(d.lines()[0].qty,60)
        d["stock"] = 16
        XCTAssertEqual(d.lines()[0].qty,38)
        XCTAssertEqual(d.lines().last?.qty,527)
        d["waste"] = 1000
        XCTAssertEqual(d.lines()[0].qty,42)
        d["stock"] = 20
        d["waste"] = 0
        d["direction"] = 1
        XCTAssertEqual(d.joists,12)
        XCTAssertEqual(d.rows,43)
        d["direction"] = 0
        d["length"] = 10*ft
        XCTAssertEqual(d.lines()[0].qty,15)
        d["length"] += 1
        XCTAssertEqual(d.lines()[0].qty,30)
    }
    func testLockedSpecsAndRenderedPDF() throws {
        let data = try JSONEncoder().encode(first)
        let r = try JSONDecoder().decode(DeckRevision.self,from:data)
        XCTAssertEqual(r,first)
        try r.verify(r.lines)
        for (key,n) in ["beam":0,"post":0,"joist":0,"ply":3,"spacing":24,"stock":16,"height":ft,"boardWidth":4*inch,"gap":inch] {
            var d = r.deck
            d[key] = n
            XCTAssertThrowsError(try r.verify(d.lines()))
        }
        let bad = String(decoding:data,as:UTF8.self).replacingOccurrences(of:"2×10",with:"2×8")
        let forged = try JSONDecoder().decode(DeckRevision.self,from:Data(bad.utf8))
        XCTAssertThrowsError(try quotePDF(forged,nil,{ $0 }))
        let pdf = try XCTUnwrap(PDFDocument(data:quotePDF(r,nil,{ $0 })))
        XCTAssertEqual(pdf.pageCount,2)
        for n in 0..<2 {
            let text = try XCTUnwrap(pdf.page(at:n)?.string)
            XCTAssertTrue(text.contains("2×10"))
            XCTAssertFalse(text.contains("2×8"))
        }
    }
    func testDiff() throws {
        var d = first.deck
        d["spacing"] = 12
        d["boards"] = 8600
        let second = DeckRevision(name:"Miller",number:2,deck:d)
        let diff = second.changes(first)
        XCTAssertEqual(diff.first { $0.key == "joists" }?.quantity,5)
        XCTAssertEqual(diff.first { $0.key == "boards" }?.dollars,3300)
        XCTAssertEqual(second.total-first.total,32775)
        XCTAssertEqual(diff.reduce(0) { $0+$1.dollars },32775)
        let pdf = try XCTUnwrap(PDFDocument(data:quotePDF(second,first,{ $0 })))
        XCTAssertTrue(pdf.page(at:1)?.string?.contains("+$327.75") == true)
        d = first.deck
        d["fastener"] = 1
        XCTAssertEqual(DeckRevision(name:"Miller",number:3,deck:d).changes(first).map(\.quantity),[-496,960])
    }
    func testUnits() throws {
        for n in [ft,ft*16+inch*7+3175,4712345,ft*100] {
            XCTAssertEqual(parseNumber(num(n,metre),metre),n)
            let remainder = try XCTUnwrap(parseNumber(num(n%ft,inch),inch))
            XCTAssertEqual(n/ft*ft+remainder,n)
        }
        XCTAssertEqual(parseNumber("1,23",100),123)
        var metric = first.deck
        metric.metric = true
        XCTAssertTrue(DeckRevision(name:"Miller",number:2,deck:metric).changes(first).isEmpty)
        XCTAssertNil(parseNumber("-1",100))
        XCTAssertFalse(valid("length",0))
    }
    @MainActor func testSwiftUIViews() {
        let store = Store()
        for i in 0..<4 {
            store.page = i
            let host = UIHostingController(rootView:Root(s:store))
            host.loadViewIfNeeded()
            host.view.layoutIfNeeded()
            XCTAssertNotNil(host.view)
        }
        _ = DeckStatusPill(title:"Pro").body
        _ = EditValue(s:store,key:"length").body
    }
}
