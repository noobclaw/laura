import Foundation

let gauges = ["14", "12", "10", "8", "6", "4", "3", "2", "1", "1/0", "2/0", "3/0", "4/0", "250", "300", "350", "400", "500"]
let amps = [[15, 20, 25, 0, 0, 0],
    [20, 25, 30, 15, 20, 25],
    [30, 35, 40, 25, 30, 35],
    [40, 50, 55, 35, 40, 45],
    [55, 65, 75, 40, 50, 55],
    [70, 85, 95, 55, 65, 75],
    [85, 100, 115, 65, 75, 85],
    [95, 115, 130, 75, 90, 100],
    [110, 130, 145, 85, 100, 115],
    [125, 150, 170, 100, 120, 135],
    [145, 175, 195, 115, 135, 150],
    [165, 200, 225, 130, 155, 175],
    [195, 230, 260, 150, 180, 205],
    [215, 255, 290, 170, 205, 230],
    [240, 285, 320, 195, 230, 260],
    [260, 310, 350, 210, 250, 280],
    [280, 335, 380, 225, 270, 305],
    [320, 380, 430, 260, 310, 350]]
let cm = [4110, 6530, 10380, 16510, 26240, 41740, 52620, 66360, 83690, 105600, 133100, 167800, 211600, 250000, 300000, 350000, 400000, 500000]
let thhn = [0.0097, 0.0133, 0.0211, 0.0366, 0.0507, 0.0824, 0.0973, 0.1158, 0.1562, 0.1855, 0.2223, 0.2679, 0.3237, 0.397, 0.4608, 0.5242, 0.5863, 0.7073]
let races = ["EMT", "IMC", "RMC", "PVC40", "PVC80"]
let sizes = ["1/2″", "3/4″", "1″", "1-1/4″", "1-1/2″", "2″"]
let areas = [[0.304, 0.533, 0.864, 1.496, 2.036, 3.356],
    [0.342, 0.586, 0.959, 1.647, 2.225, 3.63],
    [0.314, 0.549, 0.887, 1.526, 2.071, 3.408],
    [0.285, 0.508, 0.832, 1.453, 1.986, 3.291],
    [0.217, 0.409, 0.688, 1.237, 1.711, 2.874]]
let correction = [[129, 120, 115],
    [122, 115, 112],
    [115, 111, 108],
    [108, 105, 104],
    [100, 100, 100],
    [91, 94, 96],
    [82, 88, 91],
    [71, 82, 87],
    [58, 75, 82],
    [41, 67, 76],
    [0, 58, 71],
    [0, 47, 65],
    [0, 33, 58],
    [0, 0, 50],
    [0, 0, 41],
    [0, 0, 29]]
let temps = ["60°C", "75°C", "90°C"]
let modes = ["offset", "saddle", "stub", "rolling", "four"]
let angles = [10.0, 22.5, 30.0, 45.0, 60.0]

struct Run: Codable, Equatable {
    var mode: Int = 0
    var size: Int = 1
    var race: Int = 0
    var wire: Int = 3
    var metal: Int = 0
    var col: Int = 1
    var phase: Int = 1
    var target: Int = 3
    var count: Int = 3
    var ambient: Int = 30
    var ccc: Int = 3
    var height: Double = 6.0
    var angle: Double = 30.0
    var deduct: Double = 6.0
    var radius: Double = 5.0
    var roll: Double = 8.0
    var width: Double = 12.0
    var volts: Double = 240.0
    var load: Double = 40.0
    var feet: Double = 125.0
    var pf: Double = 0.85
    var eff: Double = 0.92
    var hp: Double = 25.0
    var valid: Bool {
        (0...4).contains(mode) &&
            (0...5).contains(size) &&
            (0...4).contains(race) &&
            (0...17).contains(wire) &&
            (0...1).contains(metal) &&
            (0...2).contains(col) &&
            (phase == 1 || phase == 3) &&
            (target == 3 || target == 5) &&
            (1...999).contains(count) &&
            (-50...85).contains(ambient) &&
            (1...999).contains(ccc) &&
            (0.001...1000000.0).contains(height) &&
            (angles).contains(angle) &&
            (0.001...1000000.0).contains(deduct) &&
            (0.001...1000000.0).contains(radius) &&
            (0.001...1000000.0).contains(roll) &&
            (0.001...1000000.0).contains(width) &&
            (0.001...1000000.0).contains(volts) &&
            (0.001...1000000.0).contains(load) &&
            (0.001...1000000.0).contains(feet) &&
            (0.01...1.0).contains(pf) &&
            (0.01...1.0).contains(eff) &&
            (0.001...1000000.0).contains(hp) && !(metal == 1 && wire == 0)
    }
    var rise: Double { mode == 3 ? hypot(height,roll) : height }
    var travel: Double {
        switch mode {
        case 1: return height * 2.5
        case 2: return height - deduct
        default: return rise / sin(angle * .pi / 180)
        }
    }
    var shrink: Double {
        if mode == 1 { return height * 3 / 16 }
        if mode == 2 { return deduct }
        return rise * tan(angle * .pi / 360) * (mode == 4 ? 2 : 1)
    }
    var gain: Double { radius * (2 - .pi / 2) }
    var numerator: Double { (phase == 1 ? 2 : 1.7320508) * (metal == 0 ? 12.9 : 21.2) * load * feet }
    var drop: Double { numerator / Double(cm[wire]) }
    var percent: Double { drop / volts * 100 }
    func minCM(_ goal: Int) -> Double { numerator / (volts * Double(goal) / 100) }
    var fill: Double { Double(count) * thhn[wire] / areas[race][size] * 100 }
    var limit: Int { count == 1 ? 53 : count == 2 ? 31 : 40 }
    var fits: Bool { fill <= Double(limit) }
    var bundle: Double {
        switch ccc {
        case ...3: return 1
        case 4...6: return 0.8
        case 7...9: return 0.7
        case 10...20: return 0.5
        case 21...30: return 0.45
        case 31...40: return 0.4
        default: return 0.35
        }
    }
    func base(_ c: Int) -> Int { amps[wire][metal * 3 + c] }
    func factor(_ c: Int) -> Double { Double(correction[max(0,(ambient - 6) / 5)][c]) / 100 }
    func adjusted(_ c: Int) -> Double { Double(base(c)) * bundle * factor(c) }
    var kw: Double { 1.7320508 * volts * load * pf / 1000 }
    var fla: Double { hp * 746 / (1.7320508 * volts * pf * eff) }
    var conduit: String { sizes[size] + " " + races[race] }
    var conductor: String { wireLabel(wire) + (metal == 0 ? " Cu" : " Al") }
    var advanced: Bool { mode != 0 && mode != 2 || ambient != 30 || ccc != 3 }
}
func wireLabel(_ i: Int) -> String { i < 13 ? "#" + gauges[i] + " AWG" : gauges[i] + " kcmil" }
func fmt(_ d: Double,_ places: Int = 2) -> String {
    String(format:"%.*f",locale:Locale(identifier:"en_US_POSIX"),places,d)
}
func inches(_ d: Double) -> String {
    let n = Int((abs(d) * 16).rounded())
    var a = n % 16, b = 16
    while a > 0 && a % 2 == 0 { a /= 2; b /= 2 }
    let whole = n >= 16 || a == 0 ? String(n / 16) : ""
    return (d < 0 ? "−" : "") + whole + (a == 0 ? "" : (whole.isEmpty ? "" : "-") + "\(a)/\(b)") + "″"
}
