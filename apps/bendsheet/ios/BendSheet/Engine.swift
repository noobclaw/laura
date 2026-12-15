import Foundation

let profiles = ["bracket","channel","offset","hat","custom"]
let materials = ["steel","304 SS","316 SS","5052 Al","6061 Al","galv","copper","brass"]
let gauges = [8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30]
private let stock = [
    [1644,1495,1345,1196,1046,897,747,673,598,538,478,418,359,329,299,269,239,209,179,164,149,135,120],
    [1719,1563,1406,1250,1094,938,781,703,625,563,500,438,375,344,313,281,250,219,188,172,156,141,125],
    [1285,1144,1019,907,808,720,641,571,508,453,403,359,320,285,253,226,201,179,159,142,126,113,100],
    [1681,1532,1382,1233,1084,934,785,710,635,575,516,456,396,366,336,306,276,247,217,202,187,172,157]
]
func thickness(_ m:Int,_ g:Int) -> Double {
    Double(stock[[0,1,1,2,2,3,2,2][m]][gauges.firstIndex(of:g)!]) * 0.00254
}
func minRadius(_ m:Int,_ t:Double) -> Double { t * [1.0,1.5,1.5,1.0,3.0,1.0,1.5,1.5][m] }
func fmt(_ x:Double,_ n:Int=4) -> String {
    var s=String(format:"%.\(n)f", locale:Locale(identifier:"en_US_POSIX"),x)
    while s.last=="0" && s.contains(".") { s.removeLast() }
    if s.last=="." { s.removeLast() }
    return s
}
func units(_ metric:Bool) -> String { metric ? "mm" : "in" }
func scale(_ metric:Bool) -> Double { metric ? 1 : 25.4 }
func fraction(_ mm:Double) -> String {
    let v=Int((abs(mm)*16/25.4).rounded())
    var a=v%16, b=16
    while a>0 && a%2==0 { a/=2; b/=2 }
    let sign=mm<0 && v>0 ? "-" : ""
    if a==0 { return "\(sign)\(v/16)″" }
    return sign + (v<16 ? "" : "\(v/16)-") + "\(a)/\(b)″"
}
func parseValue(_ input:String,_ factor:Double) -> Double? {
    let s=input.trimmingCharacters(in:CharacterSet(charactersIn:" ″\"")).replacingOccurrences(of:",",with:".")
    var value:Double
    if s.contains("/") {
        let parts=s.components(separatedBy:"/")
        let left=parts[0].split(whereSeparator:{ $0==" " || $0=="-" })
        guard !s.hasPrefix("-"), parts.count==2, (1...2).contains(left.count),
              let d=UInt(parts[1]), d>0, let n=UInt(left.last!),
              let w=UInt(left.count==2 ? left[0] : "0") else { return nil }
        value=Double(w)+Double(n)/Double(d)
    } else {
        guard let v=Double(s) else { return nil }
        value=v
    }
    value *= factor
    return (0...1e7).contains(value) ? value : nil
}
struct Bend {
    let ba,ossb:Double
    var bd:Double { 2*ossb-ba }
}
func bend(_ t:Double,_ r:Double,_ k:Double,_ angle:Double) -> Bend {
    let theta=abs(angle)*Double.pi/180
    return Bend(ba:theta*(r+k*t),ossb:tan(theta/2)*(r+t))
}
struct Solved { let bd,ba,k:Double }
func solve(_ blank:Double,_ a:Double,_ b:Double,_ t:Double,_ r:Double,_ angle:Double) -> Solved? {
    guard blank>0,t>0,r>=0,(1...179).contains(angle) else { return nil }
    let setback=bend(t,r,0,angle).ossb
    let bd=a+b-blank, ba=2*setback-bd
    let k=(ba/(angle*Double.pi/180)-r)/t
    guard min(a,b)>=setback,ba>0,(-1e-10...1.0000000001).contains(k) else { return nil }
    return Solved(bd:bd,ba:ba,k:max(0,min(1,k)))
}
struct Part:Codable,Equatable {
    var profile=0, material=1
    var t=thickness(1,16), r=1.1684, k=0.412, width=76.2
    var legs=[50.8,101.6], angles=[90.0]
    var press="", die=0.0
    var free:Bool { profile==0 && angles==[90] && press.isEmpty }
    func preset(_ i:Int) -> Part {
        var p=self
        p.profile=i
        p.angles=[[90],[90,90],[90,-90],[90,-90,-90,90],[90,-90,90]][i]
        p.legs=(0...p.angles.count).map { $0==(p.angles.count+1)/2 ? 101.6 : 50.8 }
        return p
    }
    func pattern() -> Pattern? {
        guard profiles.indices.contains(profile),materials.indices.contains(material),
              legs.count==angles.count+1,!angles.isEmpty,angles.allSatisfy({ (1...179).contains(abs($0)) }),
              (0...1).contains(k), t>0,r>=0,width>0,legs.allSatisfy({ $0>0 }) else { return nil }
        let bends=angles.map { bend(t,r,k,$0) }
        var straight=legs, lines=[Double](), x=0.0
        for (i,b) in bends.enumerated() {
            guard b.ba>0 else { return nil }
            straight[i]-=b.ossb
            straight[i+1]-=b.ossb
            x+=straight[i]+b.ba
            lines.append(x-b.ba/2)
        }
        guard straight.allSatisfy({ $0 >= -1e-9 }) else { return nil }
        let flat=legs.reduce(0,+)-bends.reduce(0){ $0+$1.bd }
        return Pattern(flat:flat,lines:lines,bends:bends,straight:straight)
    }
    func section(_ p:Pattern) -> [Vertex] {
        var pts=[Vertex(0,0)], heading = profile==3 ? 0.0 : -Double.pi/2
        for (i,d) in p.straight.enumerated() {
            let start=pts.last!
            let end=Vertex(start.x+d*cos(heading),start.y+d*sin(heading))
            pts.append(end)
            if i<angles.count {
                let sweep=angles[i]*Double.pi/180
                let radius=(sweep<0 ? -1.0 : 1.0)*(r+t/2)
                for j in 1...16 {
                    let a=heading+sweep*Double(j)/16
                    pts.append(Vertex(end.x+radius*(sin(a)-sin(heading)),end.y+radius*(cos(heading)-cos(a)),true))
                }
                heading+=sweep
            }
        }
        return pts
    }
}
struct Vertex {
    let x,y:Double
    let arc:Bool
    init(_ x:Double,_ y:Double,_ arc:Bool=false) { self.x=x; self.y=y; self.arc=arc }
}
struct Pattern { let flat:Double, lines:[Double], bends:[Bend], straight:[Double] }
struct Press:Codable,Equatable {
    var name:String
    var material:Int
    var t,r,die,k:Double
    func apply(to p:Part) -> Part {
        var next=p
        next.material=material; next.t=t; next.r=r; next.die=die; next.press=name; next.k=k
        return next
    }
}
struct Job:Codable {
    let name:String
    var versions:[Part]
}
struct Library:Codable {
    var jobs=[Job]()
    var cards=[
        Press(name:"Amada",material:1,t:thickness(1,16),r:1.1684,die:12,k:0.412),
        Press(name:"Trumpf",material:3,t:3.175,r:3.175,die:24,k:0.38)
    ]
    func saving(_ name:String,_ p:Part,_ pro:Bool) -> Library? {
        let old=jobs.first { $0.name==name }
        guard !name.isEmpty,p.pattern() != nil,pro || (p.free && (old != nil || jobs.count<3)) else { return nil }
        var next=self
        next.jobs.removeAll { $0.name==name }
        next.jobs.insert(Job(name:name,versions:(old?.versions ?? [])+[p]),at:0)
        return next
    }
}
struct Delta { let flat,k:Double, lines:[Double?] }
func diff(_ old:Part,_ new:Part) -> Delta {
    let a=old.pattern()!, b=new.pattern()!
    let lines:[Double?]=(0..<max(a.lines.count,b.lines.count)).map { i in
        i<min(a.lines.count,b.lines.count) ? b.lines[i]-a.lines[i] : nil
    }
    return Delta(flat:b.flat-a.flat,k:new.k-old.k,lines:lines)
}
