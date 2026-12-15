import SwiftUI
import StoreKit
import WebKit

@main struct PegBurst: App {
    var body: some Scene { WindowGroup { Cabinet().background(Color.black) } }
}

struct Cabinet: UIViewRepresentable {
    func makeCoordinator() -> Bridge { Bridge() }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let bridge = context.coordinator
        config.userContentController.add(bridge, name:"arcade")
        let view = WKWebView(frame:.zero, configuration:config)
        view.navigationDelegate = bridge
        view.scrollView.isScrollEnabled = false
        bridge.web = view
        do {
            try bridge.server.start { [weak view] ready in
                DispatchQueue.main.async {
                    if ready { view?.load(URLRequest(url:LocalServer.origin)) }
                    else { view?.loadHTMLString("<h1>PegBurst · 48723</h1>", baseURL:nil) }
                }
            }
        } catch { view.loadHTMLString("<h1>PegBurst · 48723</h1>", baseURL:nil) }
        return view
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
    static func dismantleUIView(_ uiView: WKWebView, coordinator: Bridge) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName:"arcade")
        coordinator.updates?.cancel()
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

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = action.request.url
        decisionHandler(url == LocalServer.origin || url?.absoluteString == "about:blank" ? .allow : .cancel)
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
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
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url == LocalServer.origin,
              let m = message.body as? [String:Any], let action = m["action"] as? String else { return }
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
