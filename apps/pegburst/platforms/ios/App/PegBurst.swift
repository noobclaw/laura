import SwiftUI
import StoreKit
import WebKit

@main struct PegBurst: App {
    var body: some Scene {
        WindowGroup {
            Cabinet().ignoresSafeArea().background(Color(red: 0.141, green: 0.071, blue: 0.031))
        }
    }
}

struct Cabinet: UIViewRepresentable {
    func makeCoordinator() -> Bridge { Bridge() }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let bridge = context.coordinator
        config.userContentController.add(bridge, name:"arcade")
        let view = WKWebView(frame:.zero, configuration:config)
        view.navigationDelegate = bridge
        view.isOpaque = false
        view.backgroundColor = UIColor(red: 0.141, green: 0.071, blue: 0.031, alpha: 1)
        view.scrollView.backgroundColor = view.backgroundColor
        view.scrollView.isScrollEnabled = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        bridge.attach(view)
        return view
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
    static func dismantleUIView(_ uiView: WKWebView, coordinator: Bridge) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName:"arcade")
        uiView.navigationDelegate = nil
        coordinator.detach()
        coordinator.server.stop()
    }
}

@MainActor final class Bridge: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    let server = LocalServer()
    weak var web: WKWebView?
    let catalog: Set<String> = [
        "com.laura.pegburst.starter_pack",
        "com.laura.pegburst.full_unlock",
        "com.laura.pegburst.table_pack_1",
        "com.laura.pegburst.reroll_pack_s",
        "com.laura.pegburst.multiball_pack",
        "com.laura.pegburst.reroll_pack_m",
        "com.laura.pegburst.reroll_pack_l"
    ]
    var products: [Product] = []
    var pending: [String: StoreKit.Transaction] = [:]
    var updates: Task<Void, Never>?

    private var watchdog: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    private var navigation: WKNavigation?
    private var generation = 0
    private var retries = 0
    private var ready = false
    private var suspended = false
    private weak var retryButton: UIButton?

    func attach(_ view: WKWebView) {
        web = view
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(background), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(foreground), name: UIApplication.willEnterForegroundNotification, object: nil)
        begin()
    }

    func detach() {
        NotificationCenter.default.removeObserver(self)
        invalidateAttempt()
        web?.stopLoading()
        web = nil
        updates?.cancel()
    }

    private func invalidateAttempt() {
        generation += 1
        watchdog?.cancel()
        watchdog = nil
        retryTask?.cancel()
        retryTask = nil
        navigation = nil
    }

    @objc private func background() {
        suspended = true
        invalidateAttempt()
        server.stop()
    }

    @objc private func foreground() {
        guard suspended else { return }
        suspended = false
        retries = 0
        begin(keepPage: ready)
    }

    private func begin(keepPage: Bool = false) {
        guard let web, !suspended else { return }
        invalidateAttempt()
        let attempt = generation
        retryButton?.removeFromSuperview()
        ready = false
        if !keepPage { web.stopLoading() }
        watchdog = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 15_000_000_000) } catch { return }
            guard let self, self.generation == attempt, !self.ready else { return }
            self.failed("No JavaScript ready signal after 15s")
        }
        server.start { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.generation == attempt, let view = self.web else { return }
                switch result {
                case .failure(let error):
                    self.failed("Loopback server: \(error)")
                case .success:
                    if keepPage {
                        // A suspended WebKit process can retain a live, unsaved practice board.
                        view.evaluateJavaScript("document.documentElement.dataset.pegburstReady === '1'") { [weak self] value, _ in
                            guard let self, self.generation == attempt else { return }
                            if value as? Bool == true { self.didRender() }
                            else { self.loadPage() }
                        }
                    } else {
                        self.loadPage()
                    }
                }
            }
        }
    }

    private func loadPage() {
        guard let web else { return }
        let request = URLRequest(url: LocalServer.origin, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        navigation = web.load(request)
        if navigation == nil { failed("WebKit refused the local request") }
    }

    private func didRender() {
        guard !suspended, watchdog != nil else { return }
        ready = true
        retries = 0
        watchdog?.cancel()
        watchdog = nil
        #if targetEnvironment(simulator)
        // Bind CI's pixel check to a real render in this exact app process.
        if let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            do {
                try String(ProcessInfo.processInfo.processIdentifier).write(
                    to: cache.appendingPathComponent("pegburst-ready"), atomically: true, encoding: .utf8)
            } catch { NSLog("PegBurst simulator marker: %@", String(describing: error)) }
        }
        #endif
    }

    private func failed(_ reason: String) {
        ready = false
        NSLog("PegBurst launch attempt %d: %@", retries + 1, reason)
        guard !suspended, retryTask == nil, let web else { return }
        invalidateAttempt()
        web.stopLoading()
        server.stop()
        guard retries < 3 else {
            guard retryButton == nil else { return }
            let button = UIButton(type: .system)
            button.setTitle("↻  PegBurst", for: .normal)
            button.setTitleColor(.systemYellow, for: .normal)
            button.titleLabel?.font = .preferredFont(forTextStyle: .title2)
            button.addTarget(self, action: #selector(retryManually), for: .touchUpInside)
            button.translatesAutoresizingMaskIntoConstraints = false
            web.addSubview(button)
            NSLayoutConstraint.activate([
                button.centerXAnchor.constraint(equalTo: web.centerXAnchor),
                button.centerYAnchor.constraint(equalTo: web.centerYAnchor),
                button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48)
            ])
            retryButton = button
            return
        }
        retries += 1
        let attempt = generation
        let delay = UInt64(retries) * 500_000_000
        retryTask = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: delay) } catch { return }
            guard let self, self.generation == attempt else { return }
            self.begin()
        }
    }

    @objc private func retryManually() {
        retries = 0
        begin()
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = action.request.url
        let allowed = url == LocalServer.origin || url == LocalServer.origin.appendingPathComponent("index.html")
        decisionHandler(allowed ? .allow : .cancel)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard let navigation, navigation === self.navigation else { return }
        failed("Provisional navigation: \(error)")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard let navigation, navigation === self.navigation else { return }
        failed("Navigation: \(error)")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        failed("Web content process terminated")
    }

    func emit(_ message: [String:Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject:message) else { return }
        web?.evaluateJavaScript("window.arcadeEvent?.(" + String(decoding:data,as:UTF8.self) + ")")
    }
    func deliver(_ result: VerificationResult<StoreKit.Transaction>) {
        guard case let .verified(tx) = result, tx.revocationDate == nil, catalog.contains(tx.productID) else { return }
        let token = String(tx.id)
        pending[token] = tx
        emit(["action":"purchase","product":tx.productID,"token":token])
    }
    func restore() async {
        for await result in StoreKit.Transaction.currentEntitlements { deliver(result) }
        for await result in StoreKit.Transaction.unfinished { deliver(result) }
    }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        let origin = message.frameInfo.securityOrigin
        guard message.frameInfo.isMainFrame, origin.protocol == "http",
              origin.host == "127.0.0.1", origin.port == 48723,
              let m = message.body as? [String:Any], let action = m["action"] as? String else { return }
        if action == "ready" { didRender(); return }
        if action == "startupFailed" {
            if watchdog != nil { failed("JavaScript startup failed") }
            return
        }
        guard ready else { return }
        Task {
            do {
                switch action {
                case "products":
                    if updates == nil {
                        updates = Task { [weak self] in
                            for await tx in StoreKit.Transaction.updates { self?.deliver(tx) }
                        }
                    }
                    await restore()
                    guard let ids = m["products"] as? [String], Set(ids) == catalog else { return }
                    products = try await Product.products(for:catalog)
                    emit(["action":"prices","prices":Dictionary(uniqueKeysWithValues:products.map { ($0.id,$0.displayPrice) })])
                case "buy":
                    guard let product = products.first(where:{ $0.id == m["product"] as? String }) else { return }
                    if case .success(let result) = try await product.purchase() { deliver(result) }
                case "finish":
                    if let token = m["token"] as? String, let tx = pending.removeValue(forKey:token) {
                        await tx.finish()
                    }
                case "restore":
                    try await AppStore.sync()
                    await restore()
                case "external":
                    if let str = m["url"] as? String, let url = URL(string:str),
                       ["https","mailto"].contains(url.scheme ?? "") { await UIApplication.shared.open(url) }
                case "review":
                    if let scene = web?.window?.windowScene { SKStoreReviewController.requestReview(in:scene) }
                case "haptic": UIImpactFeedbackGenerator(style:.light).impactOccurred()
                case "share":
                    guard let base = (m["png"] as? String)?.split(separator:",").last,
                          let data = Data(base64Encoded:String(base)), let img = UIImage(data:data),
                          let root = web?.window?.rootViewController else { return }
                    let sheet = UIActivityViewController(activityItems:[img], applicationActivities:nil)
                    sheet.popoverPresentationController?.sourceView = root.view
                    sheet.popoverPresentationController?.sourceRect = CGRect(x:root.view.bounds.midX,y:root.view.bounds.midY,width:1,height:1)
                    root.present(sheet,animated:true)
                default: break
                }
            } catch { emit(["action":"error"]) }
        }
    }
}
