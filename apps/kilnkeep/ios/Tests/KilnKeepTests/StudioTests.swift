import XCTest
@testable import KilnKeep

final class StudioTests: XCTestCase {
    struct Vector: Decodable {
        let id: Int
        let op: String
        let input: [Double]
        let labels: [String]
        let expected: [Double]
    }
    func testVectors() throws {
        let url = try XCTUnwrap(Bundle(for:Self.self).url(forResource:"studio_vectors",withExtension:"json"))
        let cases = try JSONDecoder().decode([Vector].self,from:Data(contentsOf:url))
        XCTAssertEqual(cases.count,15)
        for row in cases {
            let i = row.input
            let result: [Double]
            switch row.op {
            case "wet": result = [Studio.wet(i[0],i[1])]
            case "fired": result = [Studio.fired(i[0],i[1])]
            case "measured": result = [Studio.measured(i[0],i[1])]
            case "volume": result = [Studio.volume(i[0],i[1])]
            case "batch":
                let grams = Studio.scale(i[0],[Material("a",i[1]),Material("b",i[2]),Material("c",i[3],true)])
                result = grams + grams.map(Studio.oz) + [Studio.water(grams.reduce(0,+),i[4])]
            case "cones": result = row.labels.flatMap { Studio.cones[$0] ?? [] }.map { Double($0) }
            default: return XCTFail("Unknown operation")
            }
            XCTAssertEqual(result.count,row.expected.count)
            for (a,b) in zip(result,row.expected) { XCTAssertEqual(a,b,accuracy:1e-7,"Vector \(row.id)") }
        }
    }
    func testPortableFixture() throws {
        let root = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let vault = Vault(root:root)
        try vault.prepare()
        let file = try XCTUnwrap(Bundle(for:Self.self).url(forResource:"portable",withExtension:"zip"))
        let rows = try vault.read(file,zip:true)
        let first = try XCTUnwrap(rows.first)
        XCTAssertEqual(first.name,"青磁 / Café")
        XCTAssertEqual(first.photos.first?.stage,"bisque")
        XCTAssertEqual(first.photos.first?.hash,"b5ba04eaef68ecd0e2117b96450301fdc744117eaa21bb29bb14c66842b8cea1")
        let json = try vault.export(rows,zip:false)
        defer { try? FileManager.default.removeItem(at:json.deletingLastPathComponent()) }
        XCTAssertTrue(try vault.read(json,zip:false).hashes.isEmpty)
    }
    func testArchiveAndMerge() throws {
        let root = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let vault = Vault(root:root)
        try vault.prepare()
        let original = Data("角 / Clay".utf8)
        let hash = try vault.attach(original)
        var piece = Record(name:"青磁",photos:[Photo(stage:"bisque",hash:hash)])
        let rows = [piece,blue]
        try vault.commit(rows)
        XCTAssertEqual(try vault.load(),rows)
        let archive = try vault.export(rows,zip:true)
        defer { try? FileManager.default.removeItem(at:archive.deletingLastPathComponent()) }
        let other = Vault(root:root.appending(path:"copy"))
        try other.prepare()
        XCTAssertEqual(try other.read(archive,zip:true),rows)
        XCTAssertEqual(try Data(contentsOf:other.photo(hash)),original)
        var bad = try XCTUnwrap(JSONSerialization.jsonObject(with:vault.encode(rows)) as? [String:Any])
        bad["sha256"] = "bad"
        XCTAssertThrowsError(try vault.decode(JSONSerialization.data(withJSONObject:bad)))
        XCTAssertThrowsError(try vault.attach(Data([0]),expected:hash))
        XCTAssertEqual(merged(rows,rows),rows)
        piece.name = "new"
        let result = merged(rows,[piece])
        XCTAssertEqual(Set(result.map(\.id)).count,3)
        var bytes = try Data(contentsOf:archive)
        let range = try XCTUnwrap(bytes.range(of:original,options:.backwards))
        bytes[range.lowerBound] ^= 1
        try bytes.write(to:archive)
        XCTAssertThrowsError(try other.read(archive,zip:true))
        XCTAssertEqual(try Data(contentsOf:other.photo(hash)),original)
    }
}
