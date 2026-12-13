import XCTest
@testable import PoolDose

final class ChemTests: XCTestCase {
    func testBackups() throws {
        let pool = Water(name:"Spa, \"海\"")
        var entry = pool
        entry.at = 1_730_000_000_000
        entry.v[0] = 3.25
        for csv in [false,true] {
            let data = try Backup.encode([pool,entry],csv:csv)
            XCTAssertEqual(try Backup.decode(data),[pool,entry])
            XCTAssertThrowsError(try Backup.decode(Backup.encode([entry],csv:csv)))
            XCTAssertThrowsError(try Backup.decode(Backup.encode([pool,pool],csv:csv)))
        }
        XCTAssertThrowsError(try Backup.decode(Data("[]".utf8)))
    }

    func testConversions() {
        for i in keys.indices {
            XCTAssertEqual(raw(i,display(i,defaults[i],true),true),defaults[i],accuracy:1e-8)
        }
        XCTAssertEqual(Chem.convert("lb",true).0,0.45359237,accuracy:1e-8)
        XCTAssertEqual(Chem.convert("fl oz",true).0,29.57353,accuracy:1e-6)
        XCTAssertEqual(Chem.convert("oz wt",true).0,28.349523125,accuracy:1e-8)
    }
    struct Suite: Decodable { let vectors: [Vector] }
    struct Vector: Decodable { let id: String; let checks: [Check] }
    struct Check: Decodable { let op: String; let args: [Double]; let expected: Double }

    func testSharedVectors() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "chemistry_vectors", withExtension: "json"))
        let suite = try JSONDecoder().decode(Suite.self, from: Data(contentsOf: url))
        XCTAssertEqual(suite.vectors.count, 15)
        var count = 0
        for vector in suite.vectors {
            for check in vector.checks {
                let a = check.args
                let n: Double
                switch check.op {
                case "lsi","zone":
                    let lsi = Chem.lsi(a[0],a[1],a[2],a[3],a[4],a[5])
                    n = check.op == "lsi" ? lsi : Double(Chem.zone(lsi))
                case "carbonate": n = Chem.carbonate(a[0],a[3],a[4])
                case "minimum","target","slam":
                    let index = try XCTUnwrap(["minimum","target","slam"].firstIndex(of: check.op))
                    n = Double(Chem.targets(a[0],a[1] == 1)[index])
                case "rect","roundpool","oval","kidney":
                    n = Chem.volume(check.op,a[0],a[1],a[2],a[3])
                default: n = Chem.dose(check.op,a[0],a[1],a[2])
                }
                XCTAssertEqual(n,check.expected,accuracy: 1e-6,vector.id + "/" + check.op)
                count += 1
            }
        }
        XCTAssertEqual(count,49)
        XCTAssertEqual(Chem.zone(-0.3),0)
        XCTAssertEqual(Chem.zone(0.3),0)
    }
}
