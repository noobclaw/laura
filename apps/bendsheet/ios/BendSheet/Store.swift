import SwiftUI
import UIKit
import StoreKit

let languages = ["en","zh-Hans","zh-Hant","es","de","fr","ja","ko","pt","it"]
let languageNames = ["English","简体中文","繁體中文","Español","Deutsch","Français","日本語","한국어","Português","Italiano"]
let sku = "com.laura.bendsheet.pro_unlock"

@MainActor final class Store: ObservableObject {

    @Published var coupon=[98.95078,1.5875,50.8,50.8,1.1684,90.0,12.0]
    @Published var metal=1
    @Published var page=0
    @Published var part=Part()
    @Published var title=""
    @Published var library=Library()
    @Published var selected=""
    var project:Job? { library.jobs.first { $0.name==selected } ?? library.jobs.first }
    @Published var lang: String {
        didSet { UserDefaults.standard.set(lang,forKey:"lang") }
    }
    @Published var metric = UserDefaults.standard.bool(forKey:"metric") {
        didSet { UserDefaults.standard.set(metric,forKey:"metric") }
    }
    @Published var notice: String?
    @Published private(set) var pro = UserDefaults.standard.bool(forKey:"pro")
    @Published var busy = false
    @Published var product: Product?
    private var damaged = false
    private let file = URL.applicationSupportDirectory.appending(path:"BendSheet/library.json")
    var privacy: URL { URL(string:"https://256btc.com/privacy/bendsheet/?lang=" + lang)! }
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

                let data=try JSONDecoder().decode(Library.self,from:Data(contentsOf:file))
                guard data.jobs.allSatisfy({ !$0.versions.isEmpty && $0.versions.allSatisfy { $0.pattern() != nil } }),
                      data.cards.allSatisfy({ materials.indices.contains($0.material) && $0.die>0 })
                else { throw CocoaError(.fileReadCorruptFile) }
                library=data
            }
        } catch { damaged = true; notice = "fileerror" }
    }
    func t(_ key: String) -> String {
        let bundle = Bundle.main.path(forResource:lang,ofType:"lproj").flatMap { Bundle(path:$0) } ?? .main
        return bundle.localizedString(forKey:key,value:key,table:nil)
    }
    @discardableResult func write(_ next: Library) -> Bool {
        guard !damaged else { notice = "fileerror"; return false }
        do {
            try JSONEncoder().encode(next).write(to:file,options:[.atomic,.completeFileProtection])
            library = next
            return true
        } catch { notice = "fileerror"; return false }
    }

    func premium(_ action:()->Void) { if pro { action() } else { page=3 } }
    func save(_ name:String) {
        guard let next=library.saving(name,part,pro) else { page=3; return }
        if write(next) { title=name; selected=name; page=2; milestone() }
    }
    func milestone() {
        let defaults=UserDefaults.standard
        let count=defaults.integer(forKey:"milestones")+1
        defaults.set(count,forKey:"milestones")
        if count==3 {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds:700_000_000)
                if let scene=UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where:{ $0.activationState == .foregroundActive }) {
                    SKStoreReviewController.requestReview(in:scene)
                }
            }
        }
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
        product = try? await Product.products(for: ["com.laura.bendsheet.pro_unlock"]).first { $0.type == .nonConsumable }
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
