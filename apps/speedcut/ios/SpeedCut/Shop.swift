import SwiftUI
import StoreKit

let languages = ["en","zh-Hans","zh-Hant","es","de","fr","ja","ko","pt-BR","it"]
let languageNames = ["English","简体中文","繁體中文","Español","Deutsch","Français","日本語","한국어","Português (Brasil)","Italiano"]
let sku = "com.laura.speedcut.pro_unlock"

struct Workshop: Codable {
    var machines = [Machine(name:"Haas VF-2",rpm:8100,hp:30),Machine(name:"Tormach 1100MX",rpm:10000,hp:2,art:1)]
    var active = 0
    var cards = [Cut(),Cut(material:1).preset(2)]
    var cut = Cut()
}

@MainActor @Observable final class Shop {
    var work: Workshop
    var language: String {
        didSet { UserDefaults.standard.set(language,forKey:"language") }
    }
    var tab = 0
    var sheet = ""
    var index = -1
    var thread = 0
    var form = false
    var percent = 75
    var revision = 0
    var message = ""
    var product: Product?
    var busy = false
    private(set) var pro = false
    var machine: Machine { work.machines[work.active] }
    var cut: Cut {
        get { work.cut }
        set { work.cut = newValue }
    }
    var privacy: URL { URL(string:"https://256btc.com/privacy/speedcut/?lang="+language)! }
    init() {
        let prefs = UserDefaults.standard
        let chosen = prefs.string(forKey:"language") ?? Bundle.main.preferredLocalizations.first ?? "en"
        language = languages.contains(chosen) ? chosen : "en"
        if let data = prefs.data(forKey:"shop"), let saved = try? JSONDecoder().decode(Workshop.self,from:data),
           saved.machines.indices.contains(saved.active) {
            work = saved
        } else { work = Workshop() }
        pro = prefs.bool(forKey:"pro")
        if !pro { restrictAccess() }
    }
    func t(_ key:String) -> String {
        let path = Bundle.main.path(forResource:language,ofType:"lproj")
        return (path.flatMap { Bundle(path:$0) } ?? Bundle.main).localizedString(forKey:key,value:key,table:nil)
    }
    func persist() {
        var snapshot = work
        if !snapshot.cut.valid { snapshot.cut = Cut() }
        if let data = try? JSONEncoder().encode(snapshot) { UserDefaults.standard.set(data,forKey:"shop") }
    }
    func open(_ route:String, _ i:Int = -1) { index = i; sheet = route }
    func close() { sheet = ""; revision += 1; persist() }
    func go(_ i:Int) { close(); tab = i }
    func saveTool() {
        if !cut.valid { message = "invalid"; return }
        if !pro && work.cards.count >= 2 { go(3); return }
        work.cards.append(cut)
        go(2)
    }
    private func restrictAccess() {
        if work.active >= 2 { work.active = 0 }
        if thread >= 15 { thread = 0 }
        if cut.mode == 2 {
            let metric = cut.metric
            cut = Cut()
            cut.units(metric)
            revision += 1
        }
        cut.thin = false
        if sheet == "circle" || (sheet == "edit" && index >= 2) { close() }
    }
    func refresh(feedback:Bool = false) async {
        var owned = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let tx) = result, tx.productID == sku, tx.revocationDate == nil { owned = true }
        }
        pro = owned
        UserDefaults.standard.set(owned,forKey:"pro")
        if !owned { restrictAccess() }
        if feedback { message = owned ? "forever" : "notfound" }
    }
    func listen() async {
        for await result in StoreKit.Transaction.updates {
            if case .verified(let tx) = result, tx.productID == sku {
                await refresh()
                await tx.finish()
            }
        }
    }
    func fetch() async {
        product = try? await Product.products(for:[sku]).first { $0.id == sku && $0.type == .nonConsumable }
    }
    func buy(restore:Bool = false) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if restore {
                try await AppStore.sync()
                await refresh(feedback:true)
                return
            }
            if product == nil { await fetch() }
            guard let product else { message = "storeerror"; return }
            switch try await product.purchase() {
            case .success(.verified(let tx)) where tx.productID == sku:
                await refresh(feedback:true)
                await tx.finish()
            case .userCancelled: break
            case .pending: message = "pending"
            default: message = "storeerror"
            }
        } catch { message = "storeerror" }
    }
    func label(_ i:Int) -> String {
        if i == 0 { return cut.metric ? "Vc (m/min)" : "SFM" }
        if cut.mode == 2 && i == 1 { return t("perrev") }
        if cut.mode == 2 && i == 2 { return t("stock") }
        return t(keys[i])
    }
    func toolName(_ c:Cut) -> String {
        let preset = c.preset(c.tool)
        if c.mode == 2 || (abs(preset.d-c.d) < 1e-7 && preset.z == c.z) { return t(tools[c.tool]) }
        return "Ø \(raw(c.d)) \(c.unit) · \(raw(c.z))Z · "+t(operations[c.mode])
    }
    var report: String {
        guard cut.valid else { return t("invalid") }
        let r = cut.solve(machine)
        var rows = ["SpeedCut · "+t("setups"),
                    "\(machine.name) · \(num(machine.rpm)) RPM · \(raw(machine.hp)) HP · \(raw(machine.torque)) lb·ft",
                    t(materials[cut.material])+" · "+t(operations[cut.mode])+" · "+toolName(cut),
                    "[\(cut.unit)]"]
        for i in cut.fields {
            let input = cut.values[i]
            var effective = input
            if i == 0 { effective *= r.rpm/r.requested }
            if i == 1 { effective *= (cut.thin ? r.factor : 1)*r.scale }
            let adjustment = abs(effective-input) > 1e-10 ? " → "+raw(effective) : ""
            rows.append(label(i)+"  "+raw(input)+adjustment)
        }
        rows.append("RCTF ×"+num(cut.thin ? r.factor : 1,3))
        rows.append(num(r.rpm)+" RPM · "+num(r.feed,2)+(cut.metric ? " mm/min" : " IPM"))
        rows.append("MRR "+num(r.mrr,2)+(cut.metric ? " cm³/min" : " in³/min"))
        rows.append(t("spindle")+" "+num(r.power,3)+(cut.metric ? " kW" : " HP"))
        if r.rpmLimited || r.powerLimited { rows.append(t("limited")+(r.rpmLimited ? " RPM" : "")+(r.powerLimited ? " HP" : "")) }
        return (rows+[t("note"),"Made with SpeedCut"]).joined(separator:"\n")
    }
}
