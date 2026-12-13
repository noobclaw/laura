import SwiftUI
import StoreKit

let languages = ["en","zh-Hans","zh-Hant","es","de","fr","ja","ko","pt-BR","it"]
let languageNames = ["English","简体中文","繁體中文","Español","Deutsch","Français","日本語","한국어","Português (Brasil)","Italiano"]
let sku = "com.laura.framecut.pro_unlock"

@MainActor final class Store: ObservableObject {
    @Published var page = "stair"
    @Published var pay = false
    @Published var layout = Layout()
    @Published var title = ""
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
    @Published var jobs = [Job]()
    @Published private(set) var pro = UserDefaults.standard.bool(forKey:"pro")
    @Published var busy = false
    @Published var product: Product?
    private var damaged = false
    private let file = URL.applicationSupportDirectory.appending(path:"FrameCut/projects.json")
    var project: Job? { jobs.first { $0.name == selected } ?? jobs.first }
    var privacy: URL { URL(string:"https://256btc.com/privacy/framecut/?lang=" + lang)! }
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
                jobs = try JSONDecoder().decode([Job].self, from: Data(contentsOf:file))
                guard jobs.allSatisfy({ !$0.versions.isEmpty }) else { jobs = []; throw CocoaError(.fileReadCorruptFile) }
            }
        } catch { damaged = true; notice = "fileerror" }
    }
    func t(_ key: String) -> String {
        let bundle = Bundle.main.path(forResource:lang,ofType:"lproj").flatMap { Bundle(path:$0) } ?? .main
        return bundle.localizedString(forKey:key,value:key,table:nil)
    }
    private func write(_ next: [Job]) -> Bool {
        guard !damaged else { notice = "fileerror"; return false }
        do {
            try JSONEncoder().encode(next).write(to:file,options:[.atomic,.completeFileProtection])
            jobs = next
            return true
        } catch { notice = "fileerror"; return false }
    }
    func open(_ job: Job, _ version: Layout) {
        layout = version
        if !pro { layout.mode = "common" }
        title = job.name
        page = version.kind
    }
    func save(_ name: String) {
        guard let next = Job.saving(layout,as:name,in:jobs,pro:pro) else { pay = true; return }
        guard write(next) else { return }
        title = name
        selected = name
        page = "projects"
    }
    func delete(_ job: Job) {
        if write(jobs.filter { $0.name != job.name }) && title == job.name { title = "" }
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

struct Job: Codable {
    let name: String
    let at: Date
    let number: Int
    let versions: [Layout]

    static func saving(_ data: Layout, as name: String, in jobs: [Job], pro: Bool) -> [Job]? {
        let prior = jobs.first { $0.name == name }
        guard pro || prior != nil || jobs.count < 3 else { return nil }
        let past = prior?.versions ?? []
        // Preserve an existing archive if the store cannot confirm a previous unlock.
        let retain = pro || past.count > 1
        let job = Job(name:name, at:Date(), number:(prior?.number ?? 0)+1,
                      versions:[data] + (retain ? past : []))
        return [job] + jobs.filter { $0.name != name }
    }
}
