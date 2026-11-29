import XCTest
@testable import BO1Core

final class EngineClockBoundaryTests: XCTestCase {
    func testNegativeAndNonFiniteDeltasDoNotAdvanceSimulationTime() {
        var clock = EngineClock(maximumDeltaTime: 1.0 / 60.0)
        let invalidDeltas: [TimeInterval] = [-1, .nan, .infinity, -.infinity]

        for (index, delta) in invalidDeltas.enumerated() {
            let step = clock.advance(realDeltaTime: delta)

            XCTAssertEqual(step.deltaTime, 0, accuracy: 0.000_001)
            XCTAssertEqual(step.elapsedTime, 0, accuracy: 0.000_001)
            XCTAssertEqual(step.frameIndex, UInt64(index + 1))
            XCTAssertFalse(step.isPaused)
        }
    }

    func testPauseDoesNotAccumulateTimeAndResumeUsesFreshDelta() {
        var clock = EngineClock(maximumDeltaTime: 1.0 / 60.0)
        let first = clock.advance(realDeltaTime: 1.0 / 60.0)

        clock.setPaused(true)
        let paused = clock.advance(realDeltaTime: 0.5)

        XCTAssertEqual(paused.deltaTime, 0, accuracy: 0.000_001)
        XCTAssertEqual(paused.elapsedTime, first.elapsedTime, accuracy: 0.000_001)
        XCTAssertEqual(paused.frameIndex, first.frameIndex)
        XCTAssertTrue(paused.isPaused)

        clock.setPaused(false)
        let resumed = clock.advance(realDeltaTime: 1.0 / 60.0)

        XCTAssertEqual(resumed.elapsedTime, 2.0 / 60.0, accuracy: 0.000_001)
        XCTAssertEqual(resumed.frameIndex, 2)
        XCTAssertFalse(resumed.isPaused)
    }

    func testResetClearsPauseElapsedTimeAndFrameIndex() {
        var clock = EngineClock(maximumDeltaTime: 1.0 / 60.0)
        _ = clock.advance(realDeltaTime: 1.0 / 60.0)
        clock.setPaused(true)

        clock.reset()
        let step = clock.advance(realDeltaTime: 1.0 / 60.0)

        XCTAssertEqual(step.deltaTime, 1.0 / 60.0, accuracy: 0.000_001)
        XCTAssertEqual(step.elapsedTime, 1.0 / 60.0, accuracy: 0.000_001)
        XCTAssertEqual(step.frameIndex, 1)
        XCTAssertFalse(step.isPaused)
    }
}
