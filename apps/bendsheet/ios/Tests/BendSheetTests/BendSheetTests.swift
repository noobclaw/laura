import XCTest
import SwiftUI
import UIKit
@testable import BendSheet

final class BendSheetTests:XCTestCase {
    let p=Part(t:2,r:3,k:0.5,legs:[40,60])
    func near(_ a:Double,_ b:Double,file:StaticString=#filePath,line:UInt=#line){
        XCTAssertEqual(a,b,accuracy:1e-9,file:file,line:line)
    }
    func testAllowanceSetbackDeductionAndCenters() throws {
        let g=try XCTUnwrap(p.pattern())
        let b=g.bends[0]
        near(b.ba,2*Double.pi)
        near(b.ossb,5)
        near(b.bd,10-2*Double.pi)
        near(g.flat,90+2*Double.pi)
        near(g.lines[0],35+Double.pi)
        near(g.flat,g.straight.reduce(0,+)+b.ba)
    }
    func testMixedAngleBackgaugeAndDirection() throws {
        var q=p
        q.profile=4; q.legs=[40,60,30]; q.angles=[90,-60]
        let g=try XCTUnwrap(q.pattern())
        let d1=10-2*Double.pi, d2=10/sqrt(3.0)-4*Double.pi/3
        near(g.flat,130-d1-d2)
        near(g.lines[0],40-d1/2)
        near(g.lines[1],100-d1-d2/2)
        let u=p.preset(1), z=p.preset(2)
        near(u.pattern()!.flat,z.pattern()!.flat)
        XCTAssertGreaterThan(u.section(u.pattern()!).last!.y,z.section(z.pattern()!).last!.y)
        for i in profiles.indices { XCTAssertNotNil(p.preset(i).pattern()) }
    }
    func testInverseSolver() throws {
        for a in [30.0,90,125] {
            var q=p
            q.k=0.412; q.angles=[a]
            let g=try XCTUnwrap(q.pattern())
            let result=try XCTUnwrap(solve(g.flat,40,60,2,3,a))
            near(result.bd,g.bends[0].bd)
            near(result.ba,g.bends[0].ba)
            near(result.k,q.k)
        }
    }
    func testInvalidDimensions() {
        var q=p
        q.legs=[1,5]
        XCTAssertNil(q.pattern())
        for a in [0.0,180] { q=p; q.angles=[a]; XCTAssertNil(q.pattern()) }
        q=p; q.k=1.5
        XCTAssertNil(q.pattern())
        XCTAssertNil(solve(1,40,60,2,3,90))
        XCTAssertNil(solve(90,40,60,0,3,90))
    }
    @MainActor func testLosslessUnitSwitching() async throws {
        let x=try XCTUnwrap(parseValue("11-7/16",25.4))
        near(x,11.4375*25.4)
        XCTAssertEqual(fraction(x),"11-7/16″")
        near(try XCTUnwrap(parseValue(fraction(x),25.4)),x)
        near(try XCTUnwrap(parseValue("1/32",25.4)),25.4/32)
        near(try XCTUnwrap(parseValue("1 1/2",25.4)),38.1)
        XCTAssertNil(parseValue("1/0",25.4))
        let store=Store()
        store.part.width=290.510021763
        let raw=store.part.width.bitPattern
        for _ in 0..<200 {
            store.metric.toggle()
            _=store.metric ? store.dim(store.part.width) : fraction(store.part.width)
        }
        XCTAssertEqual(raw,store.part.width.bitPattern)
        near(thickness(1,16),1.5875)
        near(thickness(0,16),1.51892)
    }
    func testDxfHeadersLayersAndScale() throws {
        let q=p.preset(1)
        for metric in [true,false] {
            let data=dxf(q,metric)
            XCTAssertTrue(data.canBeConverted(to:.ascii))
            let lines=data.components(separatedBy:"\r\n").dropLast()
            XCTAssertEqual(lines.count%2,0)
            for i in stride(from:0,to:lines.count,by:2) { XCTAssertNotNil(Int(lines[i])) }
            XCTAssertTrue(data.hasSuffix("0\r\nEOF\r\n"))
            XCTAssertTrue(data.contains("1\r\nAC1009"))
            XCTAssertTrue(data.contains("$INSUNITS\r\n70\r\n"+(metric ? "4" : "1")+"\r\n"))
            XCTAssertTrue(data.contains("6\r\nDASHED"))
            for (layer,n) in ["CUT":4,"BEND":2,"CHECK":3] {
                XCTAssertEqual(data.components(separatedBy:"\r\n8\r\n"+layer+"\r\n").count-1,n)
            }
            let i=try XCTUnwrap(lines.indices.first { $0>0 && lines[$0]=="BEND" && lines[$0-1]=="8" })
            near(try XCTUnwrap(Double(lines[i+2])),q.pattern()!.lines[0]/scale(metric))
            let j=try XCTUnwrap(lines.indices.first { $0>0 && lines[$0]=="CHECK" && lines[$0-1]=="8" })
            near(try XCTUnwrap(Double(lines[j+8])),100/scale(metric))
        }
    }
    func testRevisionPersistenceAndLimits() throws {
        var lib=Library()
        for name in ["a","b","c"] { lib=try XCTUnwrap(lib.saving(name,p,false)) }
        XCTAssertNil(lib.saving("d",p,false))
        XCTAssertNil(lib.saving("a",p.preset(1),false))
        var next=p
        next.k=0.4; next.legs=[42,60]
        lib=try XCTUnwrap(lib.saving("a",next,false))
        let restored=try JSONDecoder().decode(Library.self,from:JSONEncoder().encode(lib))
        XCTAssertEqual(restored.jobs.first?.versions,[p,next])
        let d=diff(p,next)
        near(d.flat,2-Double.pi*0.1)
        near(d.k,-0.1)
        near(try XCTUnwrap(d.lines[0]),2-Double.pi*0.05)
        XCTAssertNil(diff(p,p.preset(1)).lines[1])
        XCTAssertNotNil(lib.saving("d",p.preset(3),true))
        XCTAssertEqual(lib.cards.first?.apply(to:p).press,"Amada")
    }
    func testBrandImageLoads() {
        XCTAssertNotNil(UIImage(named: "brand"))
    }
    @MainActor func testSwiftUIInstantiation() async {
        let store=Store()
        store.part=p.preset(1)
        store.library.jobs=[Job(name:"Channel",versions:[p,store.part])]
        for i in 0..<4 {
            store.page=i
            let host=UIHostingController(rootView:Bench().environmentObject(store))
            host.loadViewIfNeeded()
            host.view.frame=CGRect(x:0,y:0,width:390,height:844)
            host.view.layoutIfNeeded()
            XCTAssertNotNil(host.view)
        }
    }
}
