import Foundation

func decimal(_ n: Double) -> String {
    String(format:"%.2f",n).replacingOccurrences(of:"\\.?0+$",with:"",options:.regularExpression)
}
func degrees(_ n: Double) -> String { String(format:"%.1f°",n) }
func fraction(_ value: Int) -> String {
    if value == 0 { return "" }
    var n = value, den = 16
    while n % 2 == 0 { n /= 2; den /= 2 }
    return "\(n)/\(den)"
}
func measure(_ x: Double,_ metric: Bool,_ feet: Bool = false) -> String {
    if metric { return String(Int((x*25.4).rounded()))+" mm" }
    let ticks = Int((abs(x)*16).rounded())
    let ft = feet ? ticks/192 : 0
    let rest = ticks - ft*192
    let whole = rest/16
    let part = fraction(rest%16)
    var value = x < 0 ? "−" : ""
    if ft > 0 {
        value += "\(ft)′"
        if rest == 0 { return value }
        value += " "
    }
    if whole > 0 || part.isEmpty { value += String(whole) }
    if whole > 0 && !part.isEmpty { value += "-" }
    return value + part + "″"
}
struct Cut {
    let icon, label, value: String
    let locked: Bool
    init(_ icon: String,_ label: String,_ value: String,_ locked: Bool = false) {
        self.icon = icon; self.label = label; self.value = value; self.locked = locked
    }
}
struct Layout: Codable {
    var kind = "stair"
    var mode = "common"
    var values = defaults
    var stair: Bool { kind == "stair" }
    var result: Inputs { calculate(kind,values) }
    func n(_ k: String) -> Double { values[k] ?? result[k]! }
    func display(_ k: String,_ mm: Bool) -> String {
        if k == "pitch" { return decimal(n(k))+" / 12" }
        if k == "count" { return decimal(n(k)) }
        return measure(n(k),mm,["rise","run","length","span","common","hip","hipRun","total","stock"].contains(k))
    }
    func cuts(_ mm: Bool,_ pro: Bool,_ t: (String)->String) -> [Cut] {
        func m(_ k: String) -> String { display(k,mm) }
        let angle = degrees(n("angle"))+" / "+degrees(n("seatAngle"))
        if stair {
            return [
                Cut("rise",t("risers"),decimal(n("risers"))+" @ "+m("riser")),
                Cut("run",t("treads"),decimal(n("treads"))+" @ "+m("tread")),
                Cut("ruler",t("length"),m("length")),
                Cut("angle",t("angles"),angle), Cut("rise",t("bottom"),m("bottom")),
                Cut("run",t("run"),m("run")), Cut("ruler",t("throat"),m("throat")),
                Cut("shield","IRC R311.7",t(n("pass")==1 ? "pass" : "check")),
                Cut("rise","2R + T",m("comfort")+" · "+t((24...25).contains(n("comfort")) ? "pass" : "check"))
            ]
        }
        func premium(_ i: String,_ l: String,_ v: String) -> Cut { Cut(i,l,pro ? v : "Pro",!pro) }
        return [
            Cut("common",t("common"),m("common")),
            premium("hip",t("hip")+"/"+t("valley"),m("hip")),
            premium("jack",t("difference"),m("jack")+" @ "+m("spacing")),
            Cut("angle",t("angles"),angle), Cut("run",t("run"),m("run")),
            premium("hip",t("hipRun"),m("hipRun")), premium("common",t("tail"),m("tail")),
            premium("ruler",t("total"),m("total")), premium("run",t("seat"),m("seatCut")),
            premium("rise",t("heel"),m("heel")), premium("rise",t("hap"),m("hap"))
        ]
    }
    var fields: [String] { stair ? ["rise","tread","target","thickness"] : ["pitch","span","ridge","overhang","spacing","seat","depth"] }
    func stock() -> Layout {
        var copy = self
        copy.values["boardWidth"] = stair ? 12 : 8
        let diagonal = mode == "hip" || mode == "valley"
        let length = stair ? n("length") : (diagonal ? n("hip")+n("overhang")*n("hipUnit")/12 : n("total"))
        copy.values["stock"] = 12*ceil(length/12)
        return copy
    }
    func lumber() -> Inputs {
        var x = values
        x["feet"] = n("stock")/12
        var r = calculate("lumber",x)
        if !stair {
            r["count"] = n("count")
            r["estimate"] = r["boardFeet"]! * n("count") * (1+0.1*n("waste"))
        }
        return r
    }
}
