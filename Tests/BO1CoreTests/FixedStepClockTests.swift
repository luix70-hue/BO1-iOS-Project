import XCTest
@testable import BO1Core

final class FixedStepClockTests: XCTestCase {
    func testAccumulatesPartialFramesUntilOneStepIsReady() {
        var clock = FixedStepClock(stepDuration: 0.1)
        XCTAssertEqual(clock.advance(realDelta: 0.04), 0)
        XCTAssertEqual(clock.advance(realDelta: 0.06), 1)
        XCTAssertEqual(clock.accumulatedTime, 0, accuracy: 0.0001)
    }

    func testCapsCatchUpStepsAndDropsExcessBacklog() {
        var clock = FixedStepClock(
            stepDuration: 0.1,
            maximumFrameDelta: 1,
            maximumStepsPerAdvance: 3
        )
        XCTAssertEqual(clock.advance(realDelta: 0.9), 3)
        XCTAssertLessThan(clock.accumulatedTime, 0.1)
        XCTAssertGreaterThan(clock.droppedTime, 0)
    }

    func testClampsLongFrameAndRejectsInvalidDelta() {
        var clock = FixedStepClock(stepDuration: 0.1, maximumFrameDelta: 0.25)
        XCTAssertEqual(clock.advance(realDelta: 1), 2)
        XCTAssertEqual(clock.droppedTime, 0.75, accuracy: 0.0001)
        XCTAssertEqual(clock.advance(realDelta: .infinity), 0)
        XCTAssertEqual(clock.advance(realDelta: -1), 0)
    }

    func testResetClearsAccumulatorAndDroppedTime() {
        var clock = FixedStepClock(stepDuration: 0.1, maximumFrameDelta: 0.2)
        _ = clock.advance(realDelta: 0.5)
        clock.reset()
        XCTAssertEqual(clock.accumulatedTime, 0)
        XCTAssertEqual(clock.droppedTime, 0)
    }
}
