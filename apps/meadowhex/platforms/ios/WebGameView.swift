import Foundation
import SwiftUI
import UIKit
import WebKit
import StoreKit

@MainActor
struct WebGameView: UIViewRepresentable {
    @Binding var loading: Bool
    func makeCoordinator() -> Coordinator { Coordinator($loading) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let coordinator = context.coordinator
        config.userContentController.add(coordinator, name: "meadow")
        let view = WKWebView(frame: .zero, configuration: config)
        view.scrollView.isScrollEnabled = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.navigationDelegate = coordinator
        coordinator.web = view
        coordinator.start()
        return view
    }
    func updateUIView(_ webView: WKWebView, context: Context) {}
    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName:"meadow")
        coordinator.timeout?.cancel()
        coordinator.server.stop()
    }

    @MainActor final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        weak var web: WKWebView?
        let server = LocalServer()
        let loading: Binding<Bool>
        var timeout: Task<Void, Never>?
        lazy var store = StoreKitBridge { [weak self] payload in
            guard let data = try? JSONSerialization.data(withJSONObject:payload) else { return }
            let json = String(decoding:data, as:UTF8.self)
            self?.web?.evaluateJavaScript("window.meadowReceive?.(" + json + ")")
        }
        init(_ loading: Binding<Bool>) { self.loading = loading }

        func start() {
            retry { [weak self] in self?.server.stop(); self?.start() }
            try? server.start { [weak self] in self?.load() }
        }
        private func retry(_ task: @escaping @MainActor () -> Void) {
            timeout?.cancel()
            timeout = Task { @MainActor in
                do { try await Task.sleep(for: .seconds(25)) } catch { return }
                guard !Task.isCancelled else { return }
                task()
            }
        }
        func load() {
            loading.wrappedValue = true
            web?.load(URLRequest(url: LocalServer.origin, cachePolicy: .reloadIgnoringLocalCacheData))
            retry { [weak self] in self?.load() }
        }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { load() }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
            decisionHandler(action.request.url == LocalServer.origin ? .allow : .cancel)
        }
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, message.frameInfo.securityOrigin.host == "127.0.0.1",
                  message.frameInfo.securityOrigin.port == 41739,
                  let body = message.body as? [String:String], let type = body["type"] else { return }
            let value = body["data"] ?? ""
            switch type {
            case "ready":
                timeout?.cancel()
                loading.wrappedValue = false
                store.connect()
            case "review":
                if let scene = web?.window?.windowScene {
                    if #available(iOS 18.0, *) { AppStore.requestReview(in: scene) }
                    else { SKStoreReviewController.requestReview(in: scene) }
                }
            case "open":
                if let url = URL(string:value), ["https","mailto"].contains(url.scheme ?? "") {
                    UIApplication.shared.open(url)
                }
            case "share":
                guard let encoded = value.split(separator:",").last, let png = Data(base64Encoded:String(encoded)),
                      let image = UIImage(data:png), let root = web?.window?.rootViewController else { return }
                root.present(UIActivityViewController(activityItems:[image], applicationActivities:nil), animated:true)
            case "haptic":
                UIImpactFeedbackGenerator(style:value == "2" ? .medium : .light).impactOccurred()
            default: Task { await store.handle(type,value) }
            }
        }
    }
}
