import XCTest
@testable import BO1Core

final class EngineSimulationTests: XCTestCase {
    func testClockCapsLargeDeltaAndTracksFrames() {
        var clock = EngineClock(maximumDeltaTime: 0.05)

        let step = clock.advance(realDeltaTime: 1.0)

        XCTAssertEqual(step.deltaTime, 0.05, accuracy: 0.0001)
        XCTAssertEqual(step.elapsedTime, 0.05, accuracy: 0.0001)
        XCTAssertEqual(step.frameIndex, 1)
    }

    func testPausedClockDoesNotAdvance() {
        var clock = EngineClock()
        clock.setPaused(true)

        let step = clock.advance(realDeltaTime: 0.1)

        XCTAssertEqual(step.deltaTime, 0)
        XCTAssertEqual(step.frameIndex, 0)
        XCTAssertTrue(step.isPaused)
    }

    func testVectorNormalization() {
        let vector = Vector3(x: 3, y: 0, z: 4).normalized()
        XCTAssertEqual(vector.length, 1, accuracy: 0.0001)
    }

    func testDiagonalMovementIsNormalized() {
        var motion = PlayerMotion(movementSpeed: 2)
        motion.update(
            input: PlayerInput(moveForward: 1, moveRight: 1),
            deltaTime: 1
        )

        XCTAssertEqual(motion.position.length, 0.5, accuracy: 0.0001)
    }

    func testLookPitchIsClamped() {
        var motion = PlayerMotion(lookSensitivity: 1, maximumPitchRadians: 1)
        motion.update(
            input: PlayerInput(lookDeltaY: -100),
            deltaTime: 1.0 / 60.0
        )

        XCTAssertEqual(motion.pitchRadians, 1, accuracy: 0.0001)
    }
}
