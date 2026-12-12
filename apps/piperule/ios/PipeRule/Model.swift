import SwiftUI

let languages = ["en","zh-Hans","zh-Hant","ja","ko","de","fr","es","pt","it"]
let names = ["English","简体中文","繁體中文","日本語","한국어","Deutsch","Français","Español","Português","Italiano"]
let tabs = ["calc","specs","cuts","settings"]
let modes = ["feet","offset","rolling","coping","trade"]
let trades = ["slope","stair","rafter"]
let scales = [8,16,32,64]
let operators = ["+","−","×","÷"]
typealias M = ImperialMathEngine
typealias P = PipeCalculations

struct Cut: Codable, Identifiable {
    var id = UUID()
    let project, kind: String
    let length: Double
    let precision: Int
    let spec: String
    var display: String { M.format(length,precision) }
    var metric: String { M.mm(length,precision).fixed() + " mm" }
}
struct Reading {
    let value: Double
    var geometry: Geometry?
    var table: [(Double,Double)] = []
    var detail = ""
    var angle = 0.0
}

@MainActor @Observable
final class Model {
    let store = StoreManager()
    var lang = UserDefaults.standard.string(forKey:"lang") ?? "en" {
        didSet { UserDefaults.standard.set(lang,forKey:"lang") }
    }
    var day = UserDefaults.standard.bool(forKey:"day") {
        didSet { UserDefaults.standard.set(day,forKey:"day") }
    }
    var precision = UserDefaults.standard.object(forKey:"precision") as? Int ?? 16 {
        didSet { UserDefaults.standard.set(precision,forKey:"precision") }
    }
    var project = UserDefaults.standard.string(forKey:"project") ?? "01" {
        didSet { UserDefaults.standard.set(project,forKey:"project") }
    }
    var cuts: [Cut] = (try? JSONDecoder().decode([Cut].self,from:UserDefaults.standard.data(forKey:"cuts") ?? Data())) ?? []
    var tab = 0
    var mode = 1
    var trade = 0
    var field = 0
    var editing = false
    var points = 16
    var paywall = false
    var short = false
    var deduct = true
    var replace = true
    var pipe = Catalog.shared[9]
    var schedule = 40
    var values = ["3'6\"","45"]
    var op = ""
    var left = ""
    private var accumulator: Fraction?
    private var committed: [Int:Fraction] = [:]
    var share: [Any] = []
    var sharing = false
    var spec: String { M.format(pipe.nps,16,false)+" Sch \(schedule) · "+(short ? "SR" : "LR") }
    var labels: [String] {
        switch mode {
        case 0: return ["feet"]
        case 1: return ["run","angle"]
        case 2: return ["roll","rise","angle"]
        case 3: return ["main_od","branch","angle"]
        default: return trade == 1 ? ["rise","run","risers"] : ["run","rise"]
        }
    }
    func t(_ key: String) -> String {
        guard let path = Bundle.main.path(forResource:lang,ofType:"lproj"),
              let b = Bundle(path:path) else { return key }
        return b.localizedString(forKey:key,value:nil,table:nil)
    }
    var privacy: URL { URL(string:"https://256btc.com/privacy/piperule/?lang="+lang)! }
    func choose(_ index: Int, _ sub: Int = 0) {
        if !store.pro && Access.locked(index,sub) { paywall = true; return }
        mode = index; trade = sub; field = 0; replace = true; editing = false
        left = ""; op = ""; accumulator = nil; committed = [:]
        switch index {
        case 0: values = ["0"]
        case 1: values = ["3'6\"","45"]
        case 2: values = ["12","16","45"]
        case 3: values = ["8","4","90"]
        default: values = [["144","3"],["105","154","15"],["144","60"]][sub]
        }
    }
    private func operand(_ i: Int) throws -> Fraction {
        let value = try committed[i] ?? M.parse(values[i])
        if i == field, !op.isEmpty, let accumulator { return try accumulator.apply(op,value) }
        return value
    }
    private func commit() throws {
        guard !op.isEmpty else { return }
        let v = try operand(field)
        guard abs(v.value) < 1e9 else { throw Invalid.input }
        committed[field] = v
        var s = v.value.fixed(6)
        while s.last == "0" { s.removeLast() }
        if s.last == "." { s.removeLast() }
        values[field] = s
        op = ""; left = ""; accumulator = nil
    }
    func select(_ index: Int) {
        do { try commit(); field = index; replace = true; editing = true }
        catch { store.status = "invalid" }
    }
    func key(_ k: String) {
        let old = values[field], start = replace ? "" : values[field]
        var next = start + k
        switch k {
        case "CLR": op = ""; left = ""; accumulator = nil; next = "0"
        case "=":
            guard reading != nil else { store.status = "invalid"; return }
            do { try commit(); countCalc(); replace = true; editing = false }
            catch { store.status = "invalid" }
            return
        case "−","+","×","÷":
            do { try commit(); accumulator = try operand(field) }
            catch { return }
            left = values[field]; op = k; replace = true
            committed[field] = nil; values[field] = ""; return
        case "⌫": next = String(old.dropLast())
        case "±": next = old.hasPrefix("-") ? String(old.dropFirst()) : "-"+old
        case "ft": next = old+"'"
        case "in": next = old+"\""
        case "/": next = old+"/"
        case ".": next = start.isEmpty ? "0." : start+"."
        default: break
        }
        if next.count <= 18 {
            committed[field] = nil
            values[field] = next; replace = k == "CLR"
        }
    }
    var reading: Reading? {
        guard let r = try? calculate(), abs(r.value) < 1e10 else { return nil }
        return r
    }
    func calculate() throws -> Reading {
        let f = try values.indices.map(operand)
        guard f.allSatisfy({ abs($0.value) < 1e9 }) else { throw Invalid.input }
        let a = f[0].value, b = f.count > 1 ? f[1].value : 0, c = f.count > 2 ? f[2].value : 0
        switch mode {
        case 0: return Reading(value:f[0].rounded(precision),detail:a.fixed(4)+"″")
        case 1,2:
            let angle = mode == 1 ? b : c
            let take = deduct ? pipe.take(angle,short) : 0
            let g = try mode == 1 ? P.offset(a,angle,take) : P.rolling(a,b,angle,take)
            let arc = P.cutback(short ? pipe.sr90 : pipe.lr90,angle)[1]
            return Reading(value:g.cut,geometry:g,detail:t("arc")+" "+arc.fixed(3)+"″",angle:angle)
        case 3:
            let table = try P.coping(a,b,points,c)
            return Reading(value:table.map(\.1).max() ?? 0,table:table,detail:t("wrap")+" "+(Double.pi*b).fixed(3)+"″")
        default:
            switch trade {
            case 0:
                let s = try P.slope(a,b)
                return Reading(value:b,detail:s[0].fixed(3)+"% · "+s[1].fixed(3)+" in/ft · "+s[2].fixed(2)+"°")
            case 1:
                let s = try P.stair(a,b,c)
                return Reading(value:s[0],detail:t("tread")+" "+M.format(s[1],precision)+" × \(Int(s[2]))")
            default: return Reading(value:try P.rafter(a,b),detail:t("rafter"))
            }
        }
    }
    func save() {
        guard Access.canSave(store.pro,cuts.count) else { paywall = true; return }
        guard let r = reading, M.round(r.value,precision) > 0 else { store.status = "invalid"; return }
        let kind = t(mode == 4 ? trades[trade] : modes[mode])
        let cut = Cut(project:project,kind:kind,length:M.round(r.value,precision),precision:precision,
                      spec:(1...2).contains(mode) ? spec : "")
        persist(cuts+[cut]); tab = 2; countCalc()
    }
    func persist(_ list: [Cut]) {
        do {
            UserDefaults.standard.set(try JSONEncoder().encode(list),forKey:"cuts")
            cuts = list
        } catch { store.status = "failed" }
    }
    func countCalc() {
        let prefs = UserDefaults.standard
        let n = prefs.integer(forKey:"count")+1
        prefs.set(n,forKey:"count")
        let now = Date().timeIntervalSince1970
        if n >= 5 && !cuts.isEmpty && now-prefs.double(forKey:"review") >= 2592000 {
            prefs.set(now,forKey:"review"); store.status = "review"
        }
    }
}
