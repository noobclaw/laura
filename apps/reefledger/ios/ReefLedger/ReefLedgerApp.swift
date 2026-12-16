import SwiftUI
import StoreKit
import UniformTypeIdentifiers

let languages = ["en","zh-Hans","es","de","fr","ja","ko","pt","it","zh-Hant"]
let languageNames = ["English","简体中文","Español","Deutsch","Français","日本語","한국어","Português","Italiano","繁體中文"]
let productID = "com.laura.reefledger.pro_unlock"

func fmt(_ value: Double) -> String {
    var s = String(format: "%.4f", value)
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s
}
func date(_ stamp: Int64) -> String { instant(stamp).formatted(date: .abbreviated, time: .shortened) }

struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText, .pdf] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw LedgerError.invalid }
        data = bytes
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
final class ReefModel: ObservableObject {
    @Published var book: Ledger
    @Published var tab = 0
    @Published var showPro = false
    @Published var failed = false
    @Published var busy = false
    @Published var message = ""
    @Published var language: String {
        didSet { UserDefaults.standard.set(language, forKey: "language") }
    }
    @Published var pro = UserDefaults.standard.bool(forKey: "pro")
    @Published var product: Product?
    @Published var preview: Ledger?
    @Published var output: ExportFile?
    @Published var outputType: UTType = .json
    @Published var exporting = false
    @Published var importing = false
    @Published var passwordAction = ""
    private(set) var jsonImport = false
    private var inputURL: URL?
    private let file: URL
    private var watcher: Task<Void, Never>?

    init(url: URL? = nil) {
        file = url ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ReefLedger/ledger.json")
        language = UserDefaults.standard.string(forKey: "language")
            ?? Bundle.preferredLocalizations(from: languages).first ?? "en"
        book = Ledger(tanks: [])
        do {
            if FileManager.default.fileExists(atPath: file.path) {
                book = try JSONDecoder().decode(Ledger.self, from: Data(contentsOf: file)).checked()
            } else {
                book = Ledger.seed()
                try persist(book)
            }
        } catch { failed = true }
    }

    func tr(_ key: String) -> String {
        let bundle = Bundle.main.path(forResource: language, ofType: "lproj").flatMap { Bundle(path: $0) } ?? .main
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }

    private func persist(_ next: Ledger) throws {
        var folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try folder.setResourceValues(flags)
        try JSONEncoder().encode(next.checked()).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    @discardableResult
    func save(_ next: Ledger, session: Bool = false) -> Bool {
        do {
            try persist(next)
            book = next
            failed = false
            if session {
                let defaults = UserDefaults.standard
                let count = defaults.integer(forKey: "sessions") + 1
                defaults.set(count, forKey: "sessions")
                if count == 3, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                    .first(where: { $0.activationState == .foregroundActive }) {
                    SKStoreReviewController.requestReview(in: scene)
                }
            }
            return true
        } catch {
            message = tr("error")
            return false
        }
    }

    func startStore() async {
        if watcher == nil {
            watcher = Task { [weak self] in
                for await result in StoreKit.Transaction.updates {
                    guard case .verified(let transaction) = result, transaction.productID == productID else { continue }
                    await self?.refresh()
                    await transaction.finish()
                }
            }
        }
        await refresh()
        product = try? await Product.products(for: ["com.laura.reefledger.pro_unlock"]).first
    }

    func refresh() async {
        var owned = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.productID == productID,
               transaction.revocationDate == nil, !transaction.isUpgraded { owned = true }
        }
        pro = owned
        UserDefaults.standard.set(owned, forKey: "pro")
    }

    func buy(restore: Bool) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if restore {
                try await AppStore.sync()
                await refresh()
                message = pro ? "✓ Pro" : tr("none")
                return
            }
            if product == nil { product = try await Product.products(for: [productID]).first }
            guard let product else { throw LedgerError.invalid }
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                try check(transaction.productID == productID && transaction.revocationDate == nil)
                await refresh()
                await transaction.finish()
            case .success(.unverified): message = tr("store")
            case .pending: message = tr("pending")
            case .userCancelled: break
            @unknown default: message = tr("store")
            }
        } catch { message = tr("store") }
    }

    func transfer(_ key: String, tank: Tank? = nil) {
        guard key == "pdf" || pro else { showPro = true; return }
        switch key {
        case "backup": passwordAction = key
        case "csvOut": publish(Data(CSV.export(book).utf8), .commaSeparatedText)
        case "pdf": if let tank { publish(pdf(tank), .pdf) }
        default: jsonImport = key == "restore"; importing = true
        }
    }

    private func publish(_ bytes: Data, _ type: UTType) {
        output = ExportFile(data: bytes)
        outputType = type
        exporting = true
    }

    var inputTypes: [UTType] { jsonImport ? [.json] : [.commaSeparatedText, .plainText, .text] }
    func receive(_ result: Result<URL, Error>) {
        do {
            inputURL = try result.get()
            if jsonImport { passwordAction = "restore" }
            else { process("") }
        } catch { message = tr("error") }
    }

    func process(_ pass: String) {
        guard pro, !busy else { return }
        let writing = passwordAction == "backup"
        let url = inputURL
        inputURL = nil
        passwordAction = ""
        let snapshot = book
        busy = true
        Task {
            defer { busy = false }
            do {
                if writing {
                    let data = try await Task.detached { try Backup.export(snapshot, pass) }.value
                    publish(data, .json)
                } else if let url {
                    preview = try await Task.detached {
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                        try check(size <= 32 * 1024 * 1024)
                        let bytes = try Data(contentsOf: url)
                        if !pass.isEmpty { return try Backup.preview(bytes, pass) }
                        guard let csv = String(data: bytes, encoding: .utf8) else { throw LedgerError.invalid }
                        return try CSV.preview(csv)
                    }.value
                }
            } catch { message = tr("error") }
        }
    }

    func describe(_ e: Entry, _ t: Tank) -> String {
        let parts = (parameters + ["%"]).compactMap { k -> String? in
            guard let v = e.values[k] else { return nil }
            return k == "%" ? fmt(v)+"%" : tr(k)+" "+fmt(t.display(k,v))+" "+t.unit(k)
        }
        return (parts + [e.note]).filter { !$0.isEmpty }.joined(separator: " · ")
    }

    func pdf(_ t: Tank) -> Data {
        let events = book.entries.reversed().filter { $0.tank == t.id }.sorted { $0.time > $1.time }
        var lines = [t.name, tr("volume")+"  "+fmt(t.display("volume",t.volume))+" "+t.unit("volume")]
        for (index, key) in gear.enumerated() { lines.append(tr(key)+"  "+t.hardware[index]) }
        for k in parameters {
            var line = tr(k)+"  —"
            if let e = events.first(where: { $0.values[k] != nil }), let v = e.values[k] {
                line = tr(k)+"  "+fmt(t.display(k,v))+" "+t.unit(k)+"    "+date(e.time)
                if e.sample { line += " · "+tr("sample") }
            }
            lines.append(line)
        }
        for e in events.filter({ $0.kind != "tests" }).prefix(5) {
            let line = date(e.time)+"   "+tr(e.kind)+" "+describe(e,t)
            lines.append(line + (e.sample ? " · "+tr("sample") : ""))
        }
        return UIGraphicsPDFRenderer(bounds: CGRect(x: 0,y: 0,width: 595,height: 842)).pdfData { ctx in
            ctx.beginPage()
            ("ReefLedger" as NSString).draw(at: CGPoint(x: 36,y: 32), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 26), .foregroundColor: UIColor.systemTeal])
            let style = NSMutableParagraphStyle()
            style.lineBreakMode = .byTruncatingTail
            for (i,line) in lines.enumerated() {
                (line as NSString).draw(in: CGRect(x: 36,y: 75+i*36,width: 523,height: 30),
                    withAttributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.black, .paragraphStyle: style])
            }
        }
    }
}

@main
struct ReefLedgerApp: App {
    @StateObject private var model = ReefModel()
    var body: some Scene {
        WindowGroup {
            ReefRoot().environmentObject(model).preferredColorScheme(.dark)
                .environment(\.locale, Locale(identifier: model.language))
                .task { await model.startStore() }
        }
    }
}
