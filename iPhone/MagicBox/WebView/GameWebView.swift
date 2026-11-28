import SwiftUI
import WebKit

struct GameWebView: UIViewRepresentable {
    let url: URL
    let hubGameId: String
    let motionService: GameHubMotionService
    let shouldLoad: Bool
    let onError: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(motionService: motionService, onError: onError)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()

        let userContentController = configuration.userContentController
        userContentController.addUserScript(GameHubUserScript.make(gameId: hubGameId))
        userContentController.add(context.coordinator, name: "gameHub")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        context.coordinator.webView = webView
        motionService.attachWebView(webView)
        return webView
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "gameHub")
        if let webView = coordinator.webView {
            coordinator.motionService.detachWebView(webView)
        }
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard shouldLoad, !context.coordinator.didLoad else {
            return
        }

        context.coordinator.didLoad = true
        Task { @MainActor in
            await WebViewCookieSync.syncSessionCookies(
                to: webView.configuration.websiteDataStore.httpCookieStore
            )
            webView.load(URLRequest(url: url))
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var webView: WKWebView?
        var didLoad = false
        let motionService: GameHubMotionService
        private let onError: (String) -> Void

        init(motionService: GameHubMotionService, onError: @escaping (String) -> Void) {
            self.motionService = motionService
            self.onError = onError
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == "gameHub",
                  message.frameInfo.isMainFrame,
                  let body = message.body as? [String: Any],
                  body["type"] as? String == "requestMotion",
                  let webView else {
                return
            }

            AppAttestTraceLog.log("GameHub requestMotion received gameId=\(body["gameId"] as? String ?? "unknown")")
            motionService.handleRequestMotion(for: webView)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
            if let http = navigationResponse.response as? HTTPURLResponse, http.statusCode >= 400 {
                onError("Game failed to load (HTTP \(http.statusCode))")
                return .cancel
            }
            return .allow
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            motionService.detachWebView(webView)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            motionService.detachWebView(webView)
            onError("Game rendering process stopped. Please retry.")
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            motionService.detachWebView(webView)
            onError(error.localizedDescription)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            motionService.detachWebView(webView)
            onError(error.localizedDescription)
        }
    }
}
