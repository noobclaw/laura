import SwiftUI
import StoreKit

let languages = ["en","zh-Hans","zh-Hant","es","de","fr","ja","ko","pt","it"]
let languageNames = ["English","简体中文","繁體中文","Español","Deutsch","Français","日本語","한국어","Português (Brasil)","Italiano"]
let sku = "com.laura.decktakeoff.pro_unlock"

@MainActor final class Store: ObservableObject {
    @Published var page = 0
    @Published var editing = false
    @Published var draft = Deck()
    @Published var client = ""
    @Published var current: DeckRevision?
    @Published private(set) var history = [DeckRevision]()
    @Published var lang: String {
        didSet { UserDefaults.standard.set(lang,forKey:"lang") }
    }
    @Published var notice: String?
    @Published private(set) var pro = UserDefaults.standard.bool(forKey:"pro")
    @Published var busy = false
    @Published var product: Product?
    private struct Workspace:Codable {
        let draft:Deck
        let selected:String?
        let client:String
    }
    private var workspace:URL { file.deletingLastPathComponent().appending(path:"draft.json") }
    private var damaged = false
    private let file = URL.applicationSupportDirectory.appending(path:"DeckTakeoff/projects.json")
    var privacy: URL { URL(string:"https://256btc.com/privacy/decktakeoff/?lang=" + lang)! }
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
                let saved = try JSONDecoder().decode([DeckRevision].self,from:Data(contentsOf:file))
                for rev in saved { try rev.verify(rev.lines) }
                history = saved
                if let rev = saved.first { open(rev) }
            }
        } catch { damaged = true; notice = "fileerror" }
        if FileManager.default.fileExists(atPath:workspace.path) {
            do {
                let value = try JSONDecoder().decode(Workspace.self,from:Data(contentsOf:workspace))
                guard value.draft.isValid else { throw QuoteError.mismatch }
                draft = value.draft
                current = history.first { $0.id == value.selected }
                client = value.client
            } catch { notice = "fileerror" }
        }
    }
    func rememberWorkspace() {
        guard !damaged else { return }
        do {
            let state = Workspace(draft:draft,selected:current?.id,client:client)
            try JSONEncoder().encode(state).write(to:workspace,options:[.atomic,.completeFileProtection])
        } catch { notice = "fileerror" }
    }
    func t(_ key: String) -> String {
        let bundle = Bundle.main.path(forResource:lang,ofType:"lproj").flatMap { Bundle(path:$0) } ?? .main
        return bundle.localizedString(forKey:key,value:key,table:nil)
    }
    func open(_ rev:DeckRevision) {
        draft = rev.deck
        client = rev.name
        current = rev
        editing = false
        page = 0
    }
    func save() {
        guard pro else { page = 3; return }
        let name = client.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty else { notice = "client"; return }
        guard !damaged else { notice = "fileerror"; return }
        let number = (history.first { $0.name == name }?.number ?? 0)+1
        let snap = DeckRevision(name:name,number:number,deck:draft)
        do {
            try snap.verify(snap.lines)
            let next = [snap] + history
            try JSONEncoder().encode(next).write(to:file,options:[.atomic,.completeFileProtection])
            history = next
            current = snap
            client = name
            editing = false
            rememberWorkspace()
            recordAction()
        } catch { notice = "fileerror" }
    }
    func recordAction() {
        let count = UserDefaults.standard.integer(forKey:"actions")+1
        UserDefaults.standard.set(count,forKey:"actions")
        if count == 3 { UserDefaults.standard.set(true,forKey:"reviewDue") }
        requestReview()
    }
    func requestReview() {
        Task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard UserDefaults.standard.bool(forKey:"reviewDue"),
                  let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                    .first(where:{ $0.activationState == .foregroundActive }),
                  scene.windows.first(where:{ $0.isKeyWindow })?.rootViewController?.presentedViewController == nil else { return }
            UserDefaults.standard.removeObject(forKey:"reviewDue")
            SKStoreReviewController.requestReview(in:scene)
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

