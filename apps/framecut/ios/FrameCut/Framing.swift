import Foundation

typealias Inputs = [String: Double]
let defaults: Inputs = ["rise": 109.5, "tread": 10.5, "target": 7.25, "thickness": 1.0, "flush": 0.0, "pitch": 6.0, "span": 288.0, "ridge": 1.5, "overhang": 12.0, "spacing": 16.0, "seat": 3.5, "depth": 7.25, "width": 36.0, "nominal": 2.0, "boardWidth": 12.0, "stock": 192.0, "count": 12.0, "waste": 0.0]
let minimum: Inputs = ["rise": 24.0, "tread": 7.0, "target": 4.0, "thickness": 0.0, "flush": 0.0, "pitch": 1.0, "span": 24.0, "ridge": 0.0, "overhang": 0.0, "spacing": 12.0, "seat": 1.0, "depth": 3.0, "width": 12.0, "nominal": 1.0, "boardWidth": 1.0, "stock": 1.0, "count": 1.0, "waste": 0.0]
let maximum: Inputs = ["rise": 360.0, "tread": 18.0, "target": 12.0, "thickness": 3.0, "flush": 1.0, "pitch": 24.0, "span": 1440.0, "ridge": 8.0, "overhang": 120.0, "spacing": 48.0, "seat": 8.0, "depth": 24.0, "width": 600.0, "nominal": 16.0, "boardWidth": 48.0, "stock": 3000.0, "count": 9999.0, "waste": 1.0]
let modes = ["common","hip","valley","jack"]

func calculate(_ kind: String, _ x: Inputs) -> Inputs {
    func v(_ key: String) -> Double { x[key]! }
    if (kind == "stair") {
        let risers = max(2.0, floor(v("rise") / v("target") + 0.5))
        let riser = v("rise") / risers
        let treads = risers - 1.0 + v("flush")
        let run = treads * v("tread")
        let unit = hypot(riser, v("tread"))
        let length = unit * risers
        let angle = atan2(riser, v("tread")) * 180.0 / Double.pi
        let seatAngle = 90.0 - angle
        let throat = 11.25 - riser * v("tread") / unit
        let ok = riser <= 7.75 && v("tread") >= 10.0 && throat >= 3.5
        let pass = ok ? 1.0 : 0.0
        let comfort = 2.0 * riser + v("tread")
        let bottom = riser - v("thickness")
        return ["risers": risers, "riser": riser, "treads": treads, "run": run, "unit": unit, "length": length, "angle": angle, "seatAngle": seatAngle, "throat": throat, "pass": pass, "comfort": comfort, "bottom": bottom]
    }
    if (kind == "roof") {
        let p = v("pitch")
        let run = (v("span") - v("ridge")) / 2.0
        let unit = hypot(12.0, p)
        let common = run / 12.0 * unit
        let tail = v("overhang") / 12.0 * unit
        let total = common + tail
        let angle = atan2(p, 12.0) * 180.0 / Double.pi
        let seatAngle = 90.0 - angle
        let hipUnit = sqrt(288.0 + p * p)
        let hipRun = run * sqrt(2.0)
        let hip = run / 12.0 * hipUnit
        let jack = v("spacing") / 12.0 * unit
        let seatCut = v("seat")
        let heel = seatCut * p / 12.0
        let hap = v("depth") * unit / 12.0 - heel
        return ["run": run, "unit": unit, "common": common, "tail": tail, "total": total, "angle": angle, "seatAngle": seatAngle, "hipUnit": hipUnit, "hipRun": hipRun, "hip": hip, "jack": jack, "seatCut": seatCut, "heel": heel, "hap": hap]
    }
    let count = max(3.0, ceil(v("width") / 16.0) + 1.0)
    let boardFeet = v("nominal") * v("boardWidth") * v("feet") / 12.0
    let estimate = count * boardFeet * (1.0 + v("waste") * 0.1)
    return ["count": count, "boardFeet": boardFeet, "estimate": estimate]
}
