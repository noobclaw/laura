import Foundation

struct Machine: Codable {
    var name: String
    var rpm: Double
    var hp: Double
    var torque: Double = 0
    var art: Int = 0
}
let materials = ["aluminum","steel","stainless","titanium"]
let speeds = [800.0,350,180,135]
let coefficients = [0.30,0.75,1.10,1.25]
let tools = ["carbide3","carbide4","twist","carbidedrill","insert","face"]
let operations = ["milling","drilling","turning"]
let keys = ["speed","chip","diameter","flutes","doc","woc"]

struct Cut: Codable {
    var mode = 0
    var metric = false
    var speed = 800.0
    var chip = 0.004
    var d = 0.5
    var z = 3.0
    var doc = 0.5
    var woc = 0.125
    var thin = false
    var material = 0
    var tool = 0
    var values: [Double] { [speed,chip,d,z,doc,woc] }
    var fields: [Int] { mode == 1 ? [0,1,2,3] : mode == 2 ? [0,1,2,4] : Array(0...5) }
    var unit: String { metric ? "mm" : "in" }
    var valid: Bool {
        fields.allSatisfy { (0.0000001...9999999).contains(values[$0]) }
        && z.rounded() == z && (mode != 0 || woc <= d)
    }
    mutating func edit(_ index: Int, _ n: Double) {
        switch index {
        case 0: speed = n
        case 1: chip = n
        case 2: d = n
        case 3: z = n
        case 4: doc = n
        default: woc = n
        }
    }
    mutating func units(_ to: Bool) {
        guard metric != to else { return }
        let length = to ? 25.4 : 1/25.4
        speed = to ? speed*0.3048 : speed/0.3048
        metric = to
        d *= length
        chip *= length
        doc *= length
        woc *= length
    }
    func preset(_ i: Int) -> Cut {
        let m = i == 4 ? 2 : [2,3].contains(i) ? 1 : 0
        let dia = [0.5,0.375,0.25,0.5,1,2][i]
        var c = Cut(mode:m, speed:i == 2 ? 100 : speeds[material],
                    chip:[0.004,0.003,0.002,0.003,0.006,0.005][i],d:dia,z:[3,4,2,2,1,5][i],
                    doc:m == 2 ? 0.05 : i == 5 ? 0.08 : dia,woc:dia/4,material:material,tool:i)
        c.units(metric)
        return c
    }
    var rpmConstant: Double { metric ? 1000 / Double.pi : 3.81971863 }
    func solve(_ machine: Machine, guardPower: Bool = true, k: Double? = nil) -> ResultCut {
        precondition(valid)
        let kc = k ?? coefficients[material]
        let requested = speed*rpmConstant/d
        let rpm = min(machine.rpm,requested)
        let r = woc/d
        let factor = mode == 0 && r < 0.5 ? 1/(2*sqrt(r-r*r)) : 1
        let feed = rpm*(mode == 2 ? 1 : z)*chip*(thin && guardPower ? factor : 1)
        let u = metric ? 25.4 : 1
        let volume: Double
        switch mode {
        case 1: volume = Double.pi*(d/u)*(d/u)*feed/u/4
        case 2: volume = 12*speed/(metric ? 0.3048 : 1)*(rpm/requested)*(chip/u)*(doc/u)
        default: volume = woc/u*doc/u*feed/u
        }
        var cap = machine.hp
        if guardPower && machine.torque > 0 { cap = min(cap,machine.torque*rpm/5252) }
        let ratio = guardPower ? min(1,cap/(volume*kc)) : 1
        let mrr = volume*ratio
        let powerUnit = metric ? 0.7457 : 1
        return ResultCut(rpm:rpm,feed:feed*ratio,mrr:mrr*(metric ? 16.387064 : 1),
            power:mrr*kc*powerUnit,displayPower:(mrr*100).rounded()/100*kc*powerUnit,
            factor:factor,rpmLimited:rpm < requested,powerLimited:volume*kc > cap,
            scale:ratio,requested:requested,rawFeed:feed)
    }
}
struct ResultCut {
    let rpm, feed, mrr, power, displayPower, factor: Double
    let rpmLimited, powerLimited: Bool
    let scale, requested, rawFeed: Double
}
struct ThreadSize: Decodable {
    let name: String
    let major, pitch: Double
    let metric: Bool
    let e1, drill: Double
    var label: String {
        guard !metric, !name.hasPrefix("#"), let dash = name.lastIndex(of:"-") else { return name }
        return String(name[..<dash])+"\""+String(name[dash...])
    }
    var pipe: Bool { e1 > 0 }
    var pd: Double { pipe ? e1 : major-0.6495190528*pitch }
    var minor: Double { pipe ? e1-0.8*pitch : major-1.0825317547*pitch }
    func tap(_ percent: Int, _ form: Bool) -> Double {
        precondition(!pipe && [50,75].contains(percent))
        let height = form ? 0.0068*Double(percent) : metric && percent == 75 ? 1 : 1.299038*Double(percent)/100
        return major-height*pitch
    }
}
struct Catalog: Decodable {
    let threads: [ThreadSize]
    let drills: [String:Double]
    static let shared: Catalog = {
        let url = Bundle.main.url(forResource:"catalog",withExtension:"json")!
        return try! JSONDecoder().decode(Catalog.self,from:Data(contentsOf:url))
    }()
    func nearest(_ n: Double) -> (key:String,value:Double) {
        drills.min { (abs($0.value-n),$0.key) < (abs($1.value-n),$1.key) }!
    }
}
func bolts(_ count:Int,_ d:Double,_ x:Double,_ y:Double,_ start:Double) -> [(Double,Double)] {
    precondition((1...360).contains(count) && d > 0)
    return (0..<count).map { i in
        let a = (start+360*Double(i)/Double(count))*Double.pi/180
        return (x+d*cos(a)/2,y+d*sin(a)/2)
    }
}
