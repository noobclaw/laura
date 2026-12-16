import SwiftUI
import WebKit
import StoreKit

@main
struct ClueGrid: App {
    var body: some Scene {
        WindowGroup { BoardView().ignoresSafeArea() }
    }
}

struct BoardView: UIViewRepresentable {
    func makeCoordinator() -> DeskBridge { DeskBridge() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "clue")
        #if targetEnvironment(simulator)
        config.userContentController.addUserScript(DeskBridge.diagnostics)
        #endif
        let view = WKWebView(frame: .zero, configuration: config)
        let parchment = UIColor(red: 0.965, green: 0.937, blue: 0.886, alpha: 1)
        view.isOpaque = false
        view.backgroundColor = parchment
        view.scrollView.backgroundColor = parchment
        view.scrollView.isScrollEnabled = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.navigationDelegate = context.coordinator
        context.coordinator.view = view
        guard let entry = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "web") else {
            #if targetEnvironment(simulator)
            context.coordinator.log("Missing web/index.html")
            #endif
            return view
        }
        view.loadFileURL(entry, allowingReadAccessTo: entry.deletingLastPathComponent())
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    static func dismantleUIView(_ view: WKWebView, coordinator: DeskBridge) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: "clue")
        coordinator.updates?.cancel()
    }
}

@MainActor
final class DeskBridge: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    weak var view: WKWebView?
    var updates: Task<Void, Never>?
    private var offers: [Product] = []
    private var pending: [String: StoreKit.Transaction] = [:]

    #if targetEnvironment(simulator)
    // Start before the page's own script so even syntax and resource failures are visible.
    static let diagnostics = WKUserScript(source: """
        (() => {
          const report = message => window.webkit.messageHandlers.clue.postMessage({
            type: 'diag', message: message.slice(0, 4096)
          })
          window.onerror = (message, url, line, column, error) => {
            report('window.onerror ' + url + ':' + line + ':' + column + ' ' + (error?.stack || message))
            return false
          }
          window.addEventListener('error', e => {
            if (e.target !== window) report('Resource error ' + (e.target.src || e.target.href))
          }, true)
          window.addEventListener('unhandledrejection', e => report('Promise rejection ' + e.reason))
          const original = console.error.bind(console)
          console.error = (...args) => {
            original(...args)
            report('console.error ' + args.map(String).join(' '))
          }
        })()
        """, injectionTime: .atDocumentStart, forMainFrameOnly: true)

    private let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]

    func log(_ message: String) {
        let url = cache.appendingPathComponent("cluegrid-diag.log")
        do {
            if !FileManager.default.fileExists(atPath: url.path) {
                try Data().write(to: url)
            }
            let file = try FileHandle(forWritingTo: url)
            defer { try? file.close() }
            try file.seekToEnd()
            try file.write(contentsOf: Data((message + "\n").utf8))
        } catch {
            NSLog("ClueGrid diagnostic write failed: %@", error.localizedDescription)
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        log("didFailProvisionalNavigation: \(error)")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        log("didFail: \(error)")
    }
    #endif

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.isFileURL == true ? .allow : .cancel)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

    private func emit(_ body: [String: Any]) {
        guard let bytes = try? JSONSerialization.data(withJSONObject: body),
              let json = String(data: bytes, encoding: .utf8) else { return }
        view?.evaluateJavaScript("window.clueReceive(\(json))")
    }

    private func deliver(_ result: VerificationResult<StoreKit.Transaction>) {
        guard case .verified(let purchase) = result,
              catalogIDs.contains(purchase.productID), purchase.revocationDate == nil else { return }
        let token = String(purchase.id)
        pending[token] = purchase
        emit(["type":"grant", "id":purchase.productID, "token":token])
    }

    private func reconcile() async {
        for await item in StoreKit.Transaction.unfinished { deliver(item) }
        for await item in StoreKit.Transaction.currentEntitlements { deliver(item) }
    }

    private func share(_ text: String) {
        guard let raw = text.split(separator: ",").last,
              let data = Data(base64Encoded: String(raw)), let image = UIImage(data: data),
              let host = view?.window?.rootViewController else { return }
        let sheet = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = host.view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: host.view.bounds.midX,
            y: host.view.bounds.midY, width: 1, height: 1)
        host.present(sheet, animated: true)
    }

    func userContentController(_ controller: WKUserContentController, didReceive msg: WKScriptMessage) {
        guard msg.frameInfo.isMainFrame, let body = msg.body as? [String:Any],
              let type = body["type"] as? String else { return }
        #if targetEnvironment(simulator)
        if type == "diag", let message = body["message"] as? String {
            log(message)
            return
        }
        if type == "ready" {
            do {
                let pid = String(ProcessInfo.processInfo.processIdentifier)
                try pid.write(to: cache.appendingPathComponent("cluegrid-ready"), atomically: true, encoding: .utf8)
            } catch {
                log("Ready marker write failed: \(error)")
            }
            return
        }
        #endif
        Task {
            do {
                switch type {
                case "catalog":
                    if updates == nil {
                        updates = Task { [weak self] in
                            for await item in StoreKit.Transaction.updates { self?.deliver(item) }
                        }
                    }
                    await reconcile()
                    offers = try await Product.products(for: catalogIDs)
                    emit(["type":"prices","prices":Dictionary(uniqueKeysWithValues: offers.map { p in (p.id, p.displayPrice) })])
                case "buy":
                    guard let id = body["id"] as? String, let item = offers.first(where: { p in p.id == id }) else { return }
                    if case .success(let receipt) = try await item.purchase() { deliver(receipt) }
                case "finish":
                    if let token = body["token"] as? String, let item = pending.removeValue(forKey: token) {
                        await item.finish()
                    }
                case "restore":
                    try await AppStore.sync()
                    await reconcile()
                case "review":
                    if let scene = view?.window?.windowScene { SKStoreReviewController.requestReview(in: scene) }
                case "haptic":
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                case "share":
                    if let png = body["png"] as? String { share(png) }
                case "open":
                    if let path = body["url"] as? String, let url = URL(string: path),
                       ["https", "mailto"].contains(url.scheme ?? "") {
                        _ = await UIApplication.shared.open(url)
                    }
                case "time":
                    var req = URLRequest(url: URL(string: "https://256btc.com/privacy/cluegrid/")!)
                    req.httpMethod = "HEAD"
                    req.cachePolicy = .reloadIgnoringLocalCacheData
                    let (_, response) = try await URLSession.shared.data(for: req)
                    let fmt = DateFormatter()
                    fmt.locale = Locale(identifier: "en_US_POSIX")
                    fmt.dateFormat = "EEE, dd MMM yyyy HH:mm:ss z"
                    if let http = response as? HTTPURLResponse, http.statusCode == 200,
                       let header = http.value(forHTTPHeaderField: "Date"), let date = fmt.date(from: header) {
                        emit(["type":"time","ms":Int(date.timeIntervalSince1970*1000)])
                    }
                default: break
                }
            } catch { if type != "time" { emit(["type":"error"]) } }
        }
    }
}
