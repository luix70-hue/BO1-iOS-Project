import XCTest
@testable import BO1Core

final class AdaptiveQualityControllerTests: XCTestCase {
    func testDowngradesOnlyAfterConsecutiveLowSamples() {
        var controller = AdaptiveQualityController(initialTier: .quality)

        XCTAssertEqual(controller.record(measuredFPS: 30).tier, .quality)
        XCTAssertEqual(controller.record(measuredFPS: 30).tier, .balanced)
        XCTAssertEqual(controller.settings.renderScale, 0.85, accuracy: 0.0001)
    }

    func testUpgradesOnlyAfterStableHighFPS() {
        var controller = AdaptiveQualityController(initialTier: .performance)

        for _ in 0..<3 {
            XCTAssertEqual(controller.record(measuredFPS: 60).tier, .performance)
        }
        XCTAssertEqual(controller.record(measuredFPS: 60).tier, .balanced)
        XCTAssertEqual(controller.settings.preferredFramesPerSecond, 60)
    }

    func testMiddleAndInvalidSamplesResetStreaks() {
        var controller = AdaptiveQualityController(initialTier: .quality)

        _ = controller.record(measuredFPS: 30)
        _ = controller.record(measuredFPS: 45)
        XCTAssertEqual(controller.record(measuredFPS: 30).tier, .quality)
        XCTAssertEqual(controller.record(measuredFPS: 0).tier, .quality)
    }

    func testResetRestoresSelectedTierAndCounters() {
        var controller = AdaptiveQualityController(initialTier: .quality)
        _ = controller.record(measuredFPS: 30)
        controller.reset(to: .performance)

        XCTAssertEqual(controller.tier, .performance)
        XCTAssertEqual(controller.settings.renderScale, 0.70, accuracy: 0.0001)
    }
}
