import SwiftUI
import StoreKit

let languages = ["en","zh-Hans","zh-Hant","es","de","fr","ja","ko","pt-BR","it"]
let languageNames = ["English","简体中文","繁體中文","Español","Deutsch","Français","日本語","한국어","Português (Brasil)","Italiano"]
let sku = "com.laura.pooldose.pro_unlock"

@MainActor final class Store: ObservableObject {
    @Published var page = "dose"
    @Published var pay = false
    @Published var productIndex = 0
    var nextShock = false
    let tabs = ["dose","calc","logbook","Pro"]
    var previous = "dose"
    func go(_ dest: String) {
        if dest == "Pro" || (!pro && (dest == "addpool" || (dest == "addlog" && logs >= 10))) {
            pay = true
            return
        }
        if tabs.contains(page) { previous = page }
        page = dest
    }
    @Published var lang: String {
        didSet { UserDefaults.standard.set(lang,forKey:"lang") }
    }
    @Published var metric = UserDefaults.standard.bool(forKey:"metric") {
        didSet { UserDefaults.standard.set(metric,forKey:"metric") }
    }
    @Published var notice: String?
    @Published var selected = UserDefaults.standard.string(forKey:"selected") ?? "" {
        didSet { UserDefaults.standard.set(selected,forKey:"selected") }
    }
    @Published var rows = [Water]()
    @Published var review = false
    @Published private(set) var pro = UserDefaults.standard.bool(forKey:"pro")
    @Published var busy = false
    @Published var product: Product?
    private var damaged = false
    private let example = Water(name:"")
    private let file = URL.applicationSupportDirectory.appending(path:"PoolDose/water.json")
    var pool: Water {
        if let active = rows.first(where:{ $0.at == 0 && $0.id == selected }) ?? rows.first(where:{ $0.at == 0 }) { return active }
        var w = example
        w.name = t("backyard")
        return w
    }
    var logs: Int { rows.filter { $0.at > 0 }.count }
    var privacy: URL { URL(string:"https://256btc.com/privacy/pooldose/?lang=" + lang)! }
    init() {
        let initial = Bundle.preferredLocalizations(from:languages).first ?? "en"
        let chosen = UserDefaults.standard.string(forKey:"lang") ?? initial
        lang = languages.contains(chosen) ? chosen : "en"
        do {
            var dir = file.deletingLastPathComponent()
            try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try dir.setResourceValues(values)
            if FileManager.default.fileExists(atPath:file.path) {
                rows = try Backup.decode(Data(contentsOf:file))
            }
        } catch { damaged = true; notice = "fileerror" }
    }
    func t(_ key: String) -> String {
        let bundle = Bundle.main.path(forResource:lang,ofType:"lproj").flatMap { Bundle(path:$0) } ?? .main
        return bundle.localizedString(forKey:key,value:key,table:nil)
    }
    @discardableResult func write(_ next: [Water], restoring: Bool = false) -> Bool {
        guard !damaged || restoring else { notice = "fileerror"; return false }
        do {
            try Backup.encode(next).write(to:file,options:[.atomic,.completeFileProtection])
            rows = next
            damaged = false
            return true
        } catch { notice = "fileerror"; return false }
    }
    func save(_ w: Water, log: Bool) -> Bool {
        guard w.valid else { notice = "invalid"; return false }
        var next = [w] + rows.filter { !($0.id == w.id && $0.at == 0) }
        if log {
            var entry = w
            entry.at = Int64(Date().timeIntervalSince1970*1000)
            next.append(entry)
        }
        guard write(next) else { return false }
        selected = w.id
        if log { completed() }
        return true
    }
    func completed() {
        let prefs = UserDefaults.standard
        let count = prefs.integer(forKey:"actions")+1
        let now = Date().timeIntervalSince1970
        if count >= 3 && now-prefs.double(forKey:"lastReview") >= 90*86400 {
            prefs.set(now,forKey:"lastReview")
            prefs.set(0,forKey:"actions")
            review = true
        } else { prefs.set(count,forKey:"actions") }
    }
    private func grant(_ value: Bool) {
        pro = value
        UserDefaults.standard.set(value,forKey:"pro")
    }
    private func apply(_ tx: StoreKit.Transaction) async {
        guard tx.productID == sku, tx.productType == .nonConsumable else { return }
        grant(tx.revocationDate == nil)
        await tx.finish()
    }
    func listen() async {
        for await result in StoreKit.Transaction.updates {
            if case .verified(let tx) = result { await apply(tx) }
        }
    }
    func refresh(restoring: Bool = false) async {
        var found = false
        var unverified = false
        for await result in StoreKit.Transaction.currentEntitlements {
            switch result {
            case .verified(let tx):
                if tx.productID == sku && tx.productType == .nonConsumable && tx.revocationDate == nil { found = true }
            case .unverified: unverified = true
            }
        }
        if found { grant(true) }
        else if !unverified { grant(false) }
        if restoring { notice = found ? "forever" : unverified ? "storeerror" : "notfound" }
    }
    func loadProduct() async {
        product = try? await Product.products(for:[sku]).first { $0.type == .nonConsumable }
    }
    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do { try await AppStore.sync(); await refresh(restoring:true) }
        catch { notice = "storeerror" }
    }
    func buy() async {
        guard !busy && !pro else { return }
        busy = true
        defer { busy = false }
        if product == nil { await loadProduct() }
        guard let product else { notice = "storeerror"; return }
        do {
            switch try await product.purchase() {
            case .success(.verified(let tx)): await apply(tx)
            case .success(.unverified): notice = "storeerror"
            case .pending: notice = "pending"
            case .userCancelled: break
            @unknown default: notice = "storeerror"
            }
        } catch { notice = "storeerror" }
    }
}
