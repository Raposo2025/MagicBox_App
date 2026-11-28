import XCTest
@testable import MagicBox

final class MotionTiltTests: XCTestCase {
    func testStepResponseAndIndependentAxes() {
        let start = GameHubMotionService.Tilt(gamma: 0, beta: 0)
        let target = GameHubMotionService.Tilt(gamma: 30, beta: -20)
        let next = GameHubMotionService.Tilt.smoothed(from: start, to: target, elapsed: 0.045)
        XCTAssertEqual(next.gamma, 30 * (1 - exp(-1)), accuracy: 0.0001)
        XCTAssertEqual(next.beta, -20 * (1 - exp(-1)), accuracy: 0.0001)
    }

    func testWraparoundUsesShortestArc() {
        let start = GameHubMotionService.Tilt(gamma: 179, beta: -179)
        let target = GameHubMotionService.Tilt(gamma: -179, beta: 179)
        let next = GameHubMotionService.Tilt.smoothed(from: start, to: target, elapsed: 0.045)
        XCTAssertGreaterThan(abs(next.gamma), 178)
        XCTAssertGreaterThan(abs(next.beta), 178)
    }

    func testSamplingRateIndependence() {
        let start = GameHubMotionService.Tilt(gamma: 0, beta: 0)
        let target = GameHubMotionService.Tilt(gamma: 45, beta: -45)
        let midpoint = GameHubMotionService.Tilt.smoothed(from: start, to: target, elapsed: 0.01)
        let twice = GameHubMotionService.Tilt.smoothed(from: midpoint, to: target, elapsed: 0.01)
        let once = GameHubMotionService.Tilt.smoothed(from: start, to: target, elapsed: 0.02)
        XCTAssertEqual(twice.gamma, once.gamma, accuracy: 0.0001)
        XCTAssertEqual(twice.beta, once.beta, accuracy: 0.0001)
    }
}
