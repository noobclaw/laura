import SwiftUI
import StoreKit

let languages = ["en","zh-Hans","zh-Hant","es","de","fr","ja","ko","pt-BR","it"]
let languageNames = ["English","简体中文","繁體中文","Español","Deutsch","Français","日本語","한국어","Português (Brasil)","Italiano"]
let sku = "com.laura.kilnkeep.pro_unlock"

@MainActor final class Store: ObservableObject {

    @Published var page = "pieces"
    @Published var pay = false
    @Published var editing: Record?
    @Published var draft: Record?
    @Published var recipeID = ""
    @Published var working = false
    @Published var lang: String {
        didSet { UserDefaults.standard.set(lang,forKey:"lang") }
    }
    @Published var notice: String?
    @Published private(set) var rows = [Record]()
    @Published private(set) var pro = UserDefaults.standard.bool(forKey:"pro")
    @Published var busy = false
    @Published var product: Product?
    @Published private(set) var damaged = false
    let vault = Vault(root:URL.applicationSupportDirectory.appending(path:"KilnKeep"))
    var pieces: [Record] { rows.filter { $0.kind == "piece" } }
    var recipes: [Record] { rows.filter { $0.kind == "recipe" } }
    var recipe: Record {
        if let selected = draft ?? recipes.first(where:{ $0.id == recipeID }) ?? recipes.first { return selected }
        var sample = blue
        let labels = ["syenite","borate","silica","kaolin","rutile","iron","cobalt"]
        for n in labels.indices { sample.materials[n].name = t(labels[n]) }
        return sample
    }
    var gallery: [Record] {
        let saved = pieces
        if !saved.isEmpty { return saved }
        var samples = examples
        for n in samples.indices { samples[n].name = t(samples[n].art) }
        samples[0].base = t("celadon")
        samples[0].dip = t("oat")
        samples[2].clay = t("stoneware")
        samples[2].base = t("honey")
        samples[3].base = t("satin")
        return samples
    }
    var privacy: URL { URL(string:"https://256btc.com/privacy/kilnkeep/?lang=" + lang)! }
    init() {
        let initial = Bundle.preferredLocalizations(from:languages).first ?? "en"
        let chosen = UserDefaults.standard.string(forKey:"lang") ?? initial
        lang = languages.contains(chosen) ? chosen : "en"
        do {
            rows = try vault.load()
        } catch { damaged = true; notice = "fileerror" }
    }
    func t(_ key: String) -> String {
        let bundle = Bundle.main.path(forResource:lang,ofType:"lproj").flatMap { Bundle(path:$0) } ?? .main
        return bundle.localizedString(forKey:key,value:key,table:nil)
    }

    func premium(_ action: () -> Void) {
        if pro { action() } else { pay = true }
    }
    func edit(_ row: Record) {
        if !pro && (row.kind == "log" || (row.kind == "piece" && pieces.count >= 12 && !pieces.contains { $0.id == row.id })) {
            pay = true
        } else { editing = row }
    }
    func save(_ row: Record) {
        guard row.valid else { notice = "invalid"; return }
        guard pro || (row.kind == "piece" && (pieces.count < 12 || pieces.contains { $0.id == row.id })) else {
            pay = true
            return
        }
        if write([row] + rows.filter { $0.id != row.id }) {
            if row.kind == "recipe" { draft = nil; recipeID = row.id }
            editing = nil
        }
    }
    @discardableResult func write(_ next: [Record], replace: Bool = false) -> Bool {
        guard !damaged || replace else { notice = "fileerror"; return false }
        do {
            try vault.commit(next)
            // Never discard a referenced original before publishing the new catalog.
            for hash in rows.hashes.subtracting(next.hashes) {
                try? FileManager.default.removeItem(at:vault.photo(hash))
            }
            rows = next
            damaged = false
            return true
        } catch { notice = "fileerror"; return false }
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
        else if restoring && !unverified { grant(false) }
        else if case .verified(let tx)? = await StoreKit.Transaction.latest(for:sku), tx.revocationDate != nil { grant(false) }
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
