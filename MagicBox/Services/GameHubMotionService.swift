import CoreMotion
import Foundation
import WebKit

/// Keeps the existing web tilt contract while making sensor delivery stable.
@MainActor
@Observable
final class GameHubMotionService {
    private let motionManager = CMMotionManager()
    private weak var activeWebView: WKWebView?
    private(set) var isMonitoring = false
    private var filteredTilt: Tilt?
    private var pendingTilt: Tilt?
    private var lastTimestamp: TimeInterval?
    private var deliveryID: UUID?
    private var generation = UUID()

    struct Tilt {
        let gamma: Double
        let beta: Double

        static func smoothed(from previous: Tilt, to next: Tilt, elapsed: TimeInterval) -> Tilt {
            // Exponential filtering is independent of sensor update frequency.
            let alpha = 1 - exp(-max(0, elapsed) / 0.045)
            func interpolate(_ a: Double, _ b: Double) -> Double {
                let delta = (b - a).truncatingRemainder(dividingBy: 360)
                let shortest = delta > 180 ? delta - 360 : (delta < -180 ? delta + 360 : delta)
                let value = (a + alpha * shortest).truncatingRemainder(dividingBy: 360)
                return value > 180 ? value - 360 : (value < -180 ? value + 360 : value)
            }
            return Tilt(gamma: interpolate(previous.gamma, next.gamma),
                        beta: interpolate(previous.beta, next.beta))
        }
    }

    func startMonitoring() {
        guard motionManager.isDeviceMotionAvailable else {
            AppAttestTraceLog.log("GameHub motion unavailable on this device")
            return
        }
        guard !isMonitoring else { return }

        resetDelivery()
        let session = generation
        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        isMonitoring = true
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let self, self.isMonitoring, self.generation == session else { return }
            if let error {
                AppAttestTraceLog.logError(error, context: "GameHub motion update")
                return
            }
            guard let motion, self.activeWebView != nil else { return }
            let sample = Tilt(gamma: motion.attitude.roll * 180 / .pi,
                              beta: motion.attitude.pitch * 180 / .pi)
            guard sample.gamma.isFinite, sample.beta.isFinite, motion.timestamp.isFinite else { return }
            if let previous = self.filteredTilt, let timestamp = self.lastTimestamp,
               motion.timestamp > timestamp, motion.timestamp - timestamp < 0.25 {
                self.filteredTilt = Tilt.smoothed(from: previous, to: sample,
                                                  elapsed: motion.timestamp - timestamp)
            } else {
                self.filteredTilt = sample
            }
            self.lastTimestamp = motion.timestamp
            self.pendingTilt = self.filteredTilt
            self.deliverLatestTilt()
        }
        AppAttestTraceLog.log("GameHub motion monitoring started")
    }

    func stopMonitoring() {
        motionManager.stopDeviceMotionUpdates()
        isMonitoring = false
        activeWebView = nil
        resetDelivery()
        AppAttestTraceLog.log("GameHub motion monitoring stopped")
    }

    func attachWebView(_ webView: WKWebView) {
        if activeWebView !== webView {
            if isMonitoring { stopMonitoring() }
            activeWebView = webView
        }
    }

    func detachWebView(_ webView: WKWebView) {
        if activeWebView === webView { stopMonitoring() }
    }

    func handleRequestMotion(for webView: WKWebView) {
        attachWebView(webView)
        startMonitoring()
        let status = isMonitoring ? "granted" : "denied"
        webView.evaluateJavaScript("if (typeof window.__ihexMotionStatus === 'function') window.__ihexMotionStatus('\(status)');", completionHandler: nil)
        AppAttestTraceLog.log("GameHub motion status=\(status)")
    }

    private func resetDelivery() {
        generation = UUID()
        filteredTilt = nil
        pendingTilt = nil
        lastTimestamp = nil
        deliveryID = nil
    }

    private func deliverLatestTilt() {
        guard isMonitoring, deliveryID == nil,
              let webView = activeWebView, let tilt = pendingTilt else { return }
        pendingTilt = nil
        let token = UUID()
        deliveryID = token
        // Only one JavaScript call can be in flight. Drop stale samples, not frames.
        let script = "if (typeof window.__ihexSetTilt === 'function') window.__ihexSetTilt(\(tilt.gamma), \(tilt.beta));"
        webView.evaluateJavaScript(script) { [weak self] _, _ in
            guard let self, self.deliveryID == token else { return }
            self.deliveryID = nil
            self.deliverLatestTilt()
        }
    }
}
