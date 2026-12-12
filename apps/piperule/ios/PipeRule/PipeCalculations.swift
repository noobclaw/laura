import Foundation

struct Flange: Decodable {
    let od, boltCircle, boltDiameter: Double
    let boltCount: Int
}
struct Catalog: Decodable {
    let pipes: [Pipe]
    static let shared = try! JSONDecoder().decode(Catalog.self, from:
        Data(contentsOf: Bundle.main.url(forResource: "asme_pipe_specs", withExtension: "json")!)).pipes
}
struct Pipe: Decodable {
    let nps, od, lr45, lr90, sr90: Double
    let wall: [String:Double?]
    let flanges: [String:Flange]
    func take(_ angle: Double, _ short: Bool) -> Double {
        if angle == 45 && !short { return lr45 }
        if angle == 90 { return short ? sr90 : lr90 }
        return PipeCalculations.cutback(short ? sr90 : lr90, angle)[0]
    }
}
enum Access {
    static func canSave(_ pro: Bool, _ count: Int) -> Bool { pro || count < 3 }
    static func canUse(_ pro: Bool, _ nps: Double, _ schedule: Int) -> Bool {
        pro || nps <= 4 && schedule == 40
    }
    static func locked(_ mode: Int, _ trade: Int) -> Bool {
        mode == 2 || mode == 3 || mode == 4 && trade != 0
    }
}
struct Geometry {
    let run, rise, travel, take: Double
    var cut: Double { travel - 2*take }
}
enum PipeCalculations {
    static func cutback(_ radius: Double, _ angle: Double) -> [Double] {
        let a = angle * .pi / 180
        return [radius*tan(a/2),radius*a]
    }
    static func offset(_ run: Double, _ angle: Double, _ take: Double) throws -> Geometry {
        guard run > 0, angle > 0, angle < 90 else { throw Invalid.input }
        let a = angle * .pi / 180
        return Geometry(run: run, rise: run*tan(a), travel: run/cos(a), take: take)
    }
    static func rolling(_ roll: Double, _ rise: Double, _ angle: Double, _ take: Double) throws -> Geometry {
        guard roll >= 0, rise >= 0, roll+rise > 0, angle > 0, angle <= 90 else { throw Invalid.input }
        let h = hypot(roll,rise), a = angle * .pi / 180
        return Geometry(run: h/tan(a), rise: h, travel: h/sin(a), take: take)
    }
    static func coping(_ main: Double, _ branch: Double, _ n: Int, _ angle: Double = 90) throws -> [(Double,Double)] {
        guard main >= branch, branch > 0, [8,12,16,32].contains(n), angle > 0, angle <= 90 else { throw Invalid.input }
        let r = branch/2, a = angle * .pi / 180
        var result: [(Double,Double)] = []
        for i in 0..<n {
            let t = 2 * Double.pi * Double(i)/Double(n)
            let h = sqrt(max(0, main*main/4 - pow(r*sin(t),2)))
            let y = (main/2-h+r*(1-cos(t))*cos(a))/sin(a)
            result.append((r*t,y))
        }
        return result
    }
    static func slope(_ run: Double, _ rise: Double) throws -> [Double] {
        guard run > 0 else { throw Invalid.input }
        return [100*rise/run,12*rise/run,atan2(rise,run)*180 / .pi]
    }
    static func stair(_ rise: Double, _ run: Double, _ n: Double) throws -> [Double] {
        guard n >= 2, n.rounded() == n, run > 0, rise > 0 else { throw Invalid.input }
        return [rise/n,run/(n-1),n-1]
    }
    static func rafter(_ run: Double, _ rise: Double) throws -> Double {
        guard run > 0, rise >= 0 else { throw Invalid.input }
        return hypot(run,rise)
    }
}
