import XCTest
@testable import VoltRun

final class RunTests: XCTestCase {
    struct Vector: Decodable {
        let id: String
        let expected: [String:Double]
    }
    func testSharedCases() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource:"nec_vectors",withExtension:"json"))
        let data = try Data(contentsOf:url)
        let cases = try JSONDecoder().decode([Vector].self,from:data)
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [[String:Any]])
        XCTAssertEqual(cases.count,15)
        for (v,row) in zip(cases,rows) {
            let x = try XCTUnwrap(row["input"] as? [String:Any])
            var r = Run()
            if let n = x["height"] as? NSNumber { r.height = n.doubleValue }
            if let n = x["angle"] as? NSNumber { r.angle = n.doubleValue }
            if let n = x["deduct"] as? NSNumber { r.deduct = n.doubleValue }
            if let n = x["radius"] as? NSNumber { r.radius = n.doubleValue }
            if let n = x["volts"] as? NSNumber { r.volts = n.doubleValue }
            if let n = x["load"] as? NSNumber { r.load = n.doubleValue }
            if let n = x["feet"] as? NSNumber { r.feet = n.doubleValue }
            if let n = x["pf"] as? NSNumber { r.pf = n.doubleValue }
            if let n = x["eff"] as? NSNumber { r.eff = n.doubleValue }
            if let n = x["hp"] as? NSNumber { r.hp = n.doubleValue }
            if let n = x["phase"] as? NSNumber { r.phase = n.intValue }
            if let n = x["count"] as? NSNumber { r.count = n.intValue }
            if let n = x["ccc"] as? NSNumber { r.ccc = n.intValue }
            if let n = x["ambient"] as? NSNumber { r.ambient = n.intValue }
            r.mode = modes.firstIndex(of:v.id) ?? 0
            r.metal = x["metal"] as? String == "Al" ? 1 : 0
            if let w = x["gauge"] as? String { r.wire = try XCTUnwrap(gauges.firstIndex(of:w)) }
            if let p = x["race"] as? String { r.race = try XCTUnwrap(races.firstIndex(of:p)) }
            if let s = x["trade"] as? String { r.size = try XCTUnwrap(sizes.firstIndex(of:s)) }
            XCTAssertTrue(r.valid,v.id)
            let actual: [String:Double] = [
                "travel": r.travel,
                "shrink": r.shrink,
                "gain": r.gain,
                "drop": r.drop,
                "percent": r.percent,
                "branch": r.percent <= 3 ? 1.0 : 0.0,
                "total": r.percent <= 5 ? 1.0 : 0.0,
                "min3": r.minCM(3),
                "min5": r.minCM(5),
                "fill": r.fill,
                "limit": Double(r.limit),
                "fits": r.fits ? 1.0 : 0.0,
                "kw": r.kw,
                "fla": r.fla,
                "base60": Double(r.base(0)),
                "adjusted60": r.adjusted(0),
                "base75": Double(r.base(1)),
                "adjusted75": r.adjusted(1),
                "base90": Double(r.base(2)),
                "adjusted90": r.adjusted(2)
            ]
            for (key,value) in v.expected {
                XCTAssertEqual(try XCTUnwrap(actual[key]),value,accuracy:1e-7,"\(v.id) \(key)")
            }
        }
    }
    func testEdges() throws {
        XCTAssertEqual(Run(wire:3,metal:1).base(0),35)
        XCTAssertFalse(Run(wire:0,metal:1).valid)
        XCTAssertEqual(Run(ambient:85).factor(2),0.29,accuracy:1e-10)
        XCTAssertEqual(Run(mode:3).rise,10)
        XCTAssertEqual(Run(mode:4).shrink,Run().shrink*2)
        XCTAssertFalse(Run(metal:1,volts:0).valid)
        XCTAssertEqual(Run(ambient:56).adjusted(0),0)
        XCTAssertEqual(Run(ccc:41).bundle,0.35)
        XCTAssertEqual(inches(1.625),"1-5/8″")
        let r = Run(mode:4,wire:17,ccc:41)
        XCTAssertEqual(try JSONDecoder().decode(Run.self,from:JSONEncoder().encode(r)),r)
    }
}
