import XCTest
@testable import FrameCut

final class FrameCutTests: XCTestCase {
    struct Vector: Decodable {
        let id, kind: String
        let input, expected: [String:Double]
    }
    func testSharedVectors() throws {
        let file = try XCTUnwrap(Bundle(for: Self.self).url(forResource:"framing_vectors",withExtension:"json"))
        let vectors = try JSONDecoder().decode([Vector].self,from: Data(contentsOf:file))
        XCTAssertEqual(vectors.count,15)
        for v in vectors {
            let output = calculate(v.kind,v.input)
            XCTAssertEqual(output.count,v.expected.count)
            for (k,n) in v.expected {
                XCTAssertEqual(try XCTUnwrap(output[k]),n,accuracy:1e-7,v.id+"."+k)
            }
        }
    }
    func testFormatting() {
        XCTAssertEqual(FrameCut.measure(109.5,false,true),"9′ 1-1/2″")
        XCTAssertEqual(FrameCut.measure(11.99,false,true),"1′")
        XCTAssertEqual(FrameCut.measure(7.3,false),"7-5/16″")
        XCTAssertEqual(FrameCut.measure(109.5,true),"2781 mm")
        XCTAssertEqual(decimal(Layout().n("length")),"191.82")
        XCTAssertEqual(Layout().display("length",false),"15′ 11-13/16″")
    }
    func testArchive() throws {
        let job = Job(name:"階段",at:Date(),number:2,versions:[Layout(kind:"roof",mode:"hip"),Layout()])
        let copy = try JSONDecoder().decode(Job.self,from:JSONEncoder().encode(job))
        XCTAssertEqual(copy.name,job.name)
        XCTAssertEqual(copy.versions[0].mode,"hip")
        XCTAssertEqual(copy.versions[0].cuts(false,false,{ $0 })[1].value,"Pro")
        XCTAssertEqual(copy.versions[1].stock().lumber()["count"],4)
    }
    func testProjectLimitAndRevisions() throws {
        let d = Layout()
        var jobs = [Job]()
        for name in ["One","Two","Three"] {
            jobs = try XCTUnwrap(Job.saving(d,as:name,in:jobs,pro:false))
        }
        XCTAssertNil(Job.saving(d,as:"Four",in:jobs,pro:false))
        var edited = d
        edited.values["rise"] = 100
        jobs = try XCTUnwrap(Job.saving(edited,as:"One",in:jobs,pro:false))
        XCTAssertEqual(jobs.count,3)
        XCTAssertEqual(jobs[0].versions.count,1)
        jobs = try XCTUnwrap(Job.saving(d,as:"Four",in:jobs,pro:true))
        jobs = try XCTUnwrap(Job.saving(edited,as:"Four",in:jobs,pro:true))
        XCTAssertEqual(jobs.count,4)
        XCTAssertEqual(jobs[0].number,2)
        XCTAssertEqual(jobs[0].versions.map { $0.n("rise") },[100,109.5])
    }
}
