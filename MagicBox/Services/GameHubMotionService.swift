import CoreMotion
import Foundation
import WebKit

@MainActor
@Observable
final class GameHubMotionService {
    private let motionManager = CMMotionManager()
    private weak var activeWebView: WKWebView?
    private(set) var isMonitoring = false

    func startMonitoring() {
        guard motionManager.isDeviceMotionAvailable else {
            AppAttestTraceLog.log("GameHub motion unavailable on this device")
            return
        }

        guard !isMonitoring else {
            return
        }

        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let self else { return }

            if let error {
                AppAttestTraceLog.logError(error, context: "GameHub motion update")
                return
            }

            guard let motion, let webView = self.activeWebView else {
                return
            }

            let gamma = motion.attitude.roll * 180.0 / .pi
            let beta = motion.attitude.pitch * 180.0 / .pi
            self.sendTilt(to: webView, gamma: gamma, beta: beta)
        }

        isMonitoring = true
        AppAttestTraceLog.log("GameHub motion monitoring started")
    }

    func stopMonitoring() {
        motionManager.stopDeviceMotionUpdates()
        isMonitoring = false
        activeWebView = nil
        AppAttestTraceLog.log("GameHub motion monitoring stopped")
    }

    func attachWebView(_ webView: WKWebView) {
        activeWebView = webView
    }

    func detachWebView(_ webView: WKWebView) {
        if activeWebView === webView {
            activeWebView = nil
        }
    }

    func handleRequestMotion(for webView: WKWebView) {
        attachWebView(webView)
        startMonitoring()

        if motionManager.isDeviceMotionAvailable, isMonitoring {
            sendMotionStatus(to: webView, status: "granted")
        } else {
            sendMotionStatus(to: webView, status: "denied")
        }
    }

    private func sendMotionStatus(to webView: WKWebView, status: String) {
        let script = "window.__ihexMotionStatus('\(status)');"
        webView.evaluateJavaScript(script, completionHandler: nil)
        AppAttestTraceLog.log("GameHub motion status=\(status)")
    }

    private func sendTilt(to webView: WKWebView, gamma: Double, beta: Double) {
        let script = "window.__ihexSetTilt(\(gamma), \(beta));"
        webView.evaluateJavaScript(script, completionHandler: nil)
    }
}
