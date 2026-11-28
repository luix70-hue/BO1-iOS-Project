import XCTest
@testable import BO1Core

final class EngineConfigurationTests: XCTestCase {
    func testDefaultConfigurationIsConservative() {
        let configuration = EngineConfiguration()

        XCTAssertEqual(configuration.preferredFramesPerSecond, 30)
        XCTAssertEqual(configuration.renderScale, 0.75, accuracy: 0.001)
        XCTAssertEqual(configuration.maximumInFlightFrames, 2)
        XCTAssertEqual(configuration.maximumActiveEnemies, 6)
    }

    func testConfigurationClampsValues() {
        let configuration = EngineConfiguration(
            preferredFramesPerSecond: 120,
            renderScale: 2.0,
            maximumInFlightFrames: 8,
            maximumActiveEnemies: 100
        )

        XCTAssertEqual(configuration.preferredFramesPerSecond, 60)
        XCTAssertEqual(configuration.renderScale, 1.0, accuracy: 0.001)
        XCTAssertEqual(configuration.maximumInFlightFrames, 3)
        XCTAssertEqual(configuration.maximumActiveEnemies, 24)
    }

    func testIPhone12MiniProfileUsesBoundedSimulationBudget() {
        let profile = EngineConfiguration.iPhone12Mini

        XCTAssertEqual(profile.preferredFramesPerSecond, 60)
        XCTAssertEqual(profile.renderScale, 0.75, accuracy: 0.001)
        XCTAssertEqual(profile.maximumInFlightFrames, 2)
        XCTAssertEqual(profile.maximumActiveEnemies, 24)
    }
}
