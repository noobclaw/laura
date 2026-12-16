import XCTest
import SwiftUI
import UIKit
@testable import ReefLedger

final class ReefLedgerTests: XCTestCase {
    let now: Int64 = 1700000000000
    var seed: Ledger { Ledger.seed(now) }

    func testReefBannerAssetsLoad() {
        XCTAssertNotNil(UIImage(named: "reef0"))
        XCTAssertNotNil(UIImage(named: "reef1"))
        XCTAssertNotNil(UIImage(named: "reef2"))
    }

    func testFreeLimitAndEdit() throws {
        let book = seed
        XCTAssertEqual(book.tanks.map(\.name), ["75g Mixed Reef","20g Frag Tank"])
        XCTAssertTrue(try book.checked().entries.allSatisfy(\.sample))
        let t = Tank(name: "New",volume: 15)
        XCTAssertThrowsError(try book.put(t,pro: false))
        XCTAssertEqual(try book.put(t,pro: true).tanks.count,3)
        XCTAssertEqual(try book.remove(book.tanks[0].id).put(t,pro: false).tanks.count,2)
        XCTAssertEqual(try book.put(book.tanks[1],pro: false),book)
    }

    func testAtomicBatchAndDuplicateBoundary() throws {
        let book = Ledger(tanks: seed.tanks)
        let a = book.tanks[0].id, b = book.tanks[1].id
        let alk = Draft(tank: a,fields: ["Alk":"8,4"])
        let ca = Draft(tank: b,fields: ["Ca":"430"])
        XCTAssertThrowsError(try book.session([alk,ca],kind: "tests",at: now,pro: false))
        XCTAssertThrowsError(try book.session([alk,Draft(tank:b,fields:["pH":"15"])],kind: "tests",at: now,pro: true))
        XCTAssertTrue(book.entries.isEmpty)
        let saved = try book.session([alk,ca],kind: "tests",at: now,pro: true).next
        XCTAssertEqual(saved.entries.count,2)
        XCTAssertTrue(saved.entries.allSatisfy { $0.time == now })
        XCTAssertEqual(saved.latest(a,"Alk"),8.4)
        XCTAssertNil(saved.latest(b,"Alk"))
        XCTAssertEqual(saved.latest(b,"Ca"),430)
        func warnings(_ d: Draft,_ delta: Int64) throws -> Int {
            try saved.session([d],kind: "tests",at: now+delta,pro: false).duplicates.count
        }
        XCTAssertEqual(try warnings(alk,899999),1)
        XCTAssertEqual(try warnings(alk,-899999),1)
        XCTAssertEqual(try warnings(alk,900000),0)
        XCTAssertEqual(try warnings(Draft(tank:b,fields:alk.fields),0),0)
        XCTAssertEqual(try warnings(Draft(tank:a,fields:ca.fields),0),0)
    }

    func testAllParametersMixedUnitsAndConfirmedDuplicate() throws {
        var book = Ledger(tanks: seed.tanks)
        book.tanks[1].useSG = false
        book.tanks[1].fahrenheit = false
        let a = book.tanks[0].id, b = book.tanks[1].id
        let raw = ["1.026","77","8.4","430","1340","4.2","0.04","8.2"]
        let fields = Dictionary(uniqueKeysWithValues: zip(parameters,raw))
        var metric = fields
        metric["salt"] = "35"
        metric["temp"] = "25"
        let drafts = [Draft(tank:a,fields:fields),Draft(tank:b,fields:metric)]
        let batch = try book.session(drafts,kind:"tests",at:now,pro:true).next
        XCTAssertEqual(batch.entries.first?.values.count,8)
        XCTAssertEqual(try XCTUnwrap(batch.latest(a,"temp")),25,accuracy:1e-12)
        XCTAssertEqual(batch.latest(b,"salt"),35)
        XCTAssertEqual(try sg(XCTUnwrap(batch.latest(a,"salt"))),1.026,accuracy:1e-12)
        let changed = try batch.session([Draft(tank:a,fields:["Alk":"8.7"])],kind:"tests",at:now,pro:false)
        XCTAssertEqual(changed.duplicates.count,1)
        XCTAssertEqual(changed.next.latest(a,"Alk"),8.7)
        XCTAssertEqual(batch.latest(a,"Alk"),8.4)
    }

    func testConversionPrecision() throws {
        let t = seed.tanks[0]
        for value in [0.0,0.01,1,33.7,35,42] {
            XCTAssertEqual(try ppt(sg(value)),value,accuracy: 1e-10)
            XCTAssertEqual(gallons(liters(value)),value,accuracy: 1e-12)
            XCTAssertEqual(try t.canonical("temp",t.display("temp",value)),value,accuracy: 1e-12)
        }
        XCTAssertEqual(sg(35),1.0264,accuracy: 0.0001)
        XCTAssertEqual(try sg(ppt(1.026)),1.026,accuracy: 1e-12)
    }

    func testEventsAndDeletion() throws {
        let book = seed
        let id = book.tanks[0].id
        XCTAssertThrowsError(try book.session([Draft(tank:id,fields:["%":"101"])],kind:"water",at:now,pro:false))
        XCTAssertThrowsError(try book.session([Draft(tank:id)],kind:"addition",at:now,pro:false))
        let changed = try book.session([Draft(tank:id,fields:["%":"15"])],kind:"water",at:now,pro:false).next
        XCTAssertEqual(changed.entries.last?.values["%"],15)
        XCTAssertFalse(changed.remove(id).entries.contains { $0.tank == id })
    }

    func testCSV() throws {
        let book = seed
        let d = Draft(tank: book.tanks[0].id,note: "=1+1,\"reef\"\r\n珊瑚")
        let next = try book.session([d],kind:"addition",at:now,pro:false).next
        let text = CSV.export(next)
        XCTAssertTrue(text.contains("'=1+1"))
        XCTAssertEqual(try CSV.preview("\u{FEFF}"+text),next)
        XCTAssertThrowsError(try CSV.preview(text+"\"incomplete"))
        XCTAssertThrowsError(try CSV.preview(text.replacingOccurrences(of:"epoch_ms",with:"date")))
    }

    func testArchive() throws {
        let book = seed
        let pass = "long passphrase"
        let data = try Backup.export(book,pass)
        XCTAssertEqual(try Backup.preview(data,pass),book)
        XCTAssertThrowsError(try Backup.preview(data,"incorrect"))
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        object["sha256"] = "AA=="
        let changed = try JSONSerialization.data(withJSONObject:object)
        XCTAssertThrowsError(try Backup.preview(changed,pass))
        let url = try XCTUnwrap(Bundle(for:Self.self).url(forResource:"archive",withExtension:"json"))
        let vector = try Backup.preview(Data(contentsOf:url),"coral-123")
        XCTAssertEqual(vector.latest("reef","salt"),35)
    }

    @MainActor func testLockedTransfersPresentProWithoutLeavingTrends() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = ReefModel(url: dir.appendingPathComponent("test.json"))
        model.pro = false
        model.tab = 2
        XCTAssertFalse(model.showPro)
        for action in ["csvOut", "csvIn", "backup", "restore"] {
            model.transfer(action)
            XCTAssertTrue(model.showPro, action)
            XCTAssertEqual(model.tab, 2, action)
            XCTAssertFalse(model.importing || model.exporting, action)
            XCTAssertTrue(model.passwordAction.isEmpty, action)
            model.showPro = false
        }
        model.transfer("pdf", tank: try XCTUnwrap(model.book.tanks.first))
        XCTAssertTrue(model.exporting)
        XCTAssertFalse(model.showPro)
    }

    @MainActor func testPersistencePDFAndViews() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:dir) }
        let url = dir.appendingPathComponent("test.json")
        let model = ReefModel(url:url)
        XCTAssertFalse(model.failed)
        let book = model.book
        XCTAssertTrue(model.save(book))
        XCTAssertEqual(ReefModel(url:url).book,book)
        let t = try XCTUnwrap(book.tanks.first)
        XCTAssertTrue(model.pdf(t).starts(with:Data("%PDF".utf8)))
        let views = [AnyView(ReefRoot()),AnyView(TanksView()),AnyView(TankEditor(initial:t)),
                     AnyView(LogView()),AnyView(TrendsView()),AnyView(ProView()),
                     AnyView(TrendPlot(t:t,data:book.entries))]
        for view in views {
            let controller = UIHostingController(rootView:view.environmentObject(model))
            controller.loadViewIfNeeded()
            XCTAssertNotNil(controller.view)
        }
    }
}
