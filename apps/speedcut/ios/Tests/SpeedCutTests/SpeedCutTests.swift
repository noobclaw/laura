import SwiftUI
import XCTest
@testable import SpeedCut

final class SpeedCutTests: XCTestCase {
    @MainActor
    func testStatusBadgeLayouts() async {
        let shop = Shop()
        shop.work = Workshop()
        let result = shop.cut.solve(shop.machine,guardPower:shop.pro)
        XCTAssertFalse(result.rpmLimited || result.powerLimited)

        // Measuring forces SwiftUI to build both the OK and active machine badges.
        let host = UIHostingController(rootView: VStack {
            Readout(r:result)
            Setups()
        }.environment(shop))
        let size = host.sizeThatFits(in: CGSize(width:390,height:2000))
        XCTAssertGreaterThan(size.height,0)
        XCTAssertTrue(size.height.isFinite)
    }

    struct Fixture: Decodable {
        let kind, id: String
        let input: Input
        let expected: [String:Double]
        struct Input: Decodable {
            let mode, count: Int?
            let metric, thin: Bool?
            let speed, chip, d, z, doc, woc, k, maxRPM, maxHP, torque, x, y, start: Double?
        }
    }
    func testVectors() throws {
        let url = try XCTUnwrap(Bundle(for:Self.self).url(forResource:"cnc_vectors",withExtension:"json"))
        let cases = try JSONDecoder().decode([Fixture].self,from:Data(contentsOf:url))
        XCTAssertEqual(cases.count,15)
        for c in cases {
            let v = c.input
            func check(_ key:String,_ actual:Double) {
                XCTAssertEqual(c.expected[key]!,actual,accuracy:1e-8,"\(c.id) \(key)")
            }
            switch c.kind {
            case "cut":
                let cut = Cut(mode:v.mode!,metric:v.metric!,speed:v.speed!,chip:v.chip!,d:v.d!,z:v.z!,doc:v.doc!,woc:v.woc!,thin:v.thin!)
                let r = cut.solve(Machine(name:"Test",rpm:v.maxRPM!,hp:v.maxHP!,torque:v.torque!),k:v.k)
                check("rpm",r.rpm)
                check("feed",r.feed)
                check("mrr",r.mrr)
                check("factor",r.factor)
                check("power",r.power)
                check("displayPower",r.displayPower)
                check("rpmLimited",r.rpmLimited ? 1 : 0)
                check("powerLimited",r.powerLimited ? 1 : 0)
            case "thread":
                let t = try XCTUnwrap(Catalog.shared.threads.first { $0.name == c.id })
                check("pitchDiameter",t.pd)
                check("minor",t.minor)
                if t.pipe { check("drill",t.drill) }
                else {
                    for p in [50,75] {
                        check("cut\(p)",t.tap(p,false))
                        check("form\(p)",t.tap(p,true))
                    }
                }
            case "bolt":
                for (j,p) in bolts(v.count!,v.d!,v.x!,v.y!,v.start!).enumerated() {
                    check("x\(j)",p.0)
                    check("y\(j)",p.1)
                }
            default: XCTFail(c.kind)
            }
        }
    }
    func testBoundaries() {
        XCTAssertFalse(Cut(d:0).valid)
        XCTAssertFalse(Cut(z:1.5).valid)
        XCTAssertFalse(Cut(woc:0.6).valid)
        var c = Cut(woc:0.25,thin:true)
        c.units(true)
        c.units(false)
        XCTAssertEqual(c.chip,0.004,accuracy:1e-12)
        let machine = Machine(name:"Test",rpm:8100,hp:1)
        XCTAssertEqual(c.solve(machine).factor,1)
        XCTAssertEqual(c.solve(machine,guardPower:false).scale,1)
    }
}
