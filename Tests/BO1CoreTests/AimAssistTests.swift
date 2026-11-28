import XCTest
@testable import BO1Core

final class AimAssistTests: XCTestCase {
    func testSelectsTargetInsideForwardAimCone() {
        let targets = [
            Vector3(x: 0, z: -8),
            Vector3(x: 3, z: 4),
            Vector3(x: 1, z: -10)
        ]
        XCTAssertEqual(
            AimAssist.bestTargetIndex(
                origin: .zero,
                forward: Vector3(x: 0, z: -1),
                targets: targets
            ),
            0
        )
    }

    func testRejectsTargetsBehindOrOutsideRange() {
        let targets = [
            Vector3(x: 0, z: 5),
            Vector3(x: 0, z: -30)
        ]
        XCTAssertNil(
            AimAssist.bestTargetIndex(
                origin: .zero,
                forward: Vector3(x: 0, z: -1),
                targets: targets
            )
        )
    }

    func testPrefersBetterAlignmentBeforeNearerDistance() {
        let targets = [
            Vector3(x: 3, z: -4),
            Vector3(x: 0, z: -9)
        ]
        XCTAssertEqual(
            AimAssist.bestTargetIndex(
                origin: .zero,
                forward: Vector3(x: 0, z: -1),
                targets: targets,
                minimumAlignment: 0.5
            ),
            1
        )
    }

    func testBreaksEqualAlignmentByNearestRange() {
        let targets = [
            Vector3(x: 0, z: -12),
            Vector3(x: 0, z: -4)
        ]
        XCTAssertEqual(
            AimAssist.bestTargetIndex(
                origin: .zero,
                forward: Vector3(x: 0, z: -1),
                targets: targets
            ),
            1
        )
    }

    func testRejectsInvalidDirectionAndNonFiniteTargets() {
        XCTAssertNil(
            AimAssist.bestTargetIndex(
                origin: .zero,
                forward: .zero,
                targets: [Vector3(x: 0, z: -2)]
            )
        )
        XCTAssertNil(
            AimAssist.bestTargetIndex(
                origin: .zero,
                forward: Vector3(x: 0, z: -1),
                targets: [Vector3(x: .infinity, z: -2)]
            )
        )
    }
}
