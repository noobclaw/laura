import XCTest
@testable import PipeRule

final class CalculationTests: XCTestCase {
    struct Fixture: Decodable {
        let id: Int
        let kind: String
        let args, expected: [Double]
        let entry: [String]?
    }
    func testGolden() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "golden_test_cases", withExtension: "json"))
        let cases = try JSONDecoder().decode([Fixture].self, from: Data(contentsOf:url))
        XCTAssertEqual(cases.count,15)
        typealias M = ImperialMathEngine
        typealias P = PipeCalculations
        for c in cases {
            let a = c.args[0], b = c.args[1], z = c.args.count > 2 ? c.args[2] : 0
            let d = c.args.count > 3 ? Int(c.args[3]) : 0
            let output: [Double]
            switch c.kind {
            case "add","subtract","multiply","divide":
                let op = ["add":"+","subtract":"−","multiply":"×","divide":"÷"][c.kind]!
                let entries = try XCTUnwrap(c.entry)
                output = [try M.parse(entries[0]).apply(op,M.parse(entries[1])).value]
            case "round": output = [M.round(a,Int(b)),M.mm(a,Int(b))]
            case "offset":
                let p = try XCTUnwrap(Catalog.shared.first { $0.nps == z })
                let g = try P.offset(a,b,p.take(b,false))
                if c.id == 7 { XCTAssertEqual(M.format(g.cut,d),"4′ 6-3/8″") }
                output = [g.rise,g.travel,g.take,g.cut,M.round(g.travel,d),M.round(g.cut,d),M.mm(g.cut,d)]
            case "rolling":
                let p = try XCTUnwrap(Catalog.shared.first { $0.nps == Double(d) })
                let g = try P.rolling(a,b,z,p.take(z,false))
                output = [g.rise,g.travel,g.cut]
            case "cutback": output = P.cutback(a,b)
            case "coping": output = try P.coping(a,b,Int(z)).flatMap { [$0.0,$0.1] }
            case "slope": output = try P.slope(a,b)
            case "stair": output = try P.stair(a,b,z)
            case "rafter": output = [try P.rafter(a,b)]
            default: throw Invalid.input
            }
            XCTAssertEqual(output.count,c.expected.count)
            for (x,y) in zip(output,c.expected) { XCTAssertEqual(x,y,accuracy:1e-9,"Case \(c.id)") }
        }
    }
    func testGates() {
        var count = 3
        XCTAssertFalse(Access.canSave(false,count))
        count -= 1
        XCTAssertTrue(Access.canSave(false,count))
        XCTAssertTrue(Access.canSave(true,3000))
        XCTAssertFalse(Access.canUse(false,4,80))
        XCTAssertTrue(Access.canUse(false,4,40))
        XCTAssertTrue(Access.locked(3,0))
        XCTAssertFalse(Access.locked(4,0))
        XCTAssertTrue(Access.locked(4,2))
        XCTAssertEqual(StoreManager.productID, "com.laura.piperule.pro_unlock")
    }
    func testStoreEvidence() {
        XCTAssertTrue(EntitlementEvidence.verified.resolve(cached:false))
        XCTAssertTrue(EntitlementEvidence.unavailable.resolve(cached:true))
        XCTAssertFalse(EntitlementEvidence.unavailable.resolve(cached:false))
        XCTAssertFalse(EntitlementEvidence.revoked.resolve(cached:true))
        XCTAssertFalse(EntitlementEvidence.synchronizedEmpty.resolve(cached:true))
    }
    @MainActor func testKeypad() throws {
        let model = Model()
        model.choose(0)
        for key in ["3","ft","7","in","3","/","8","+","2","ft","5","in","3","/","4"] {
            model.key(key)
        }
        let r = try XCTUnwrap(model.reading)
        XCTAssertEqual(r.value,73.125)
        model.key("÷")
        model.key("0")
        XCTAssertNil(model.reading)
    }
    func testInvalidGeometry() {
        XCTAssertEqual(ImperialMathEngine.mm(1.75,16),44.5)
        XCTAssertEqual(ImperialMathEngine.mm(-1.75,16),-44.5)
        XCTAssertThrowsError(try PipeCalculations.offset(42,90,2.5))
        XCTAssertThrowsError(try PipeCalculations.coping(4,8,16))
        XCTAssertThrowsError(try ImperialMathEngine.parse("1/0"))
    }
    func testLanguages() throws {
        var keys: Set<String>?
        for language in languages {
            let path = try XCTUnwrap(Bundle.main.path(forResource:language,ofType:"lproj"))
            let strings = try XCTUnwrap(NSDictionary(contentsOfFile:path+"/Localizable.strings") as? [String:String])
            XCTAssertGreaterThan(strings.count,50)
            XCTAssertFalse(strings.values.contains(""))
            if let keys { XCTAssertEqual(Set(strings.keys),keys) }
            keys = Set(strings.keys)
        }
    }
}
