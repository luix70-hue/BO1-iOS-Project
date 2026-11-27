import XCTest
@testable import BO1Core

final class WaypointNavigatorTests: XCTestCase {
    func testMovesTowardWaypointAtConfiguredSpeed() {
        var navigator = WaypointNavigator(
            waypoints: [Vector3(x: 2, y: 0, z: 0)],
            movementSpeed: 2
        )

        let halfway = navigator.update(position: .zero, deltaTime: 0.25)
        let position = navigator.update(position: halfway, deltaTime: 0.25)
        XCTAssertEqual(position.x, 1, accuracy: 0.0001)
        XCTAssertEqual(position.z, 0, accuracy: 0.0001)
        XCTAssertFalse(navigator.isComplete)
    }

    func testCompletesWaypointAndContinuesAlongPath() {
        var navigator = WaypointNavigator(
            waypoints: [
                Vector3(x: 1, y: 0, z: 0),
                Vector3(x: 1, y: 0, z: 1)
            ],
            movementSpeed: 2
        )

        let firstStep = navigator.update(position: .zero, deltaTime: 0.25)
        let position = navigator.update(position: firstStep, deltaTime: 0.25)
        XCTAssertEqual(position.x, 1, accuracy: 0.0001)
        XCTAssertEqual(position.z, 0, accuracy: 0.0001)
        XCTAssertFalse(navigator.isComplete)

        let halfway = navigator.update(position: position, deltaTime: 0.25)
        XCTAssertEqual(halfway.x, 1, accuracy: 0.0001)
        XCTAssertEqual(halfway.z, 0.5, accuracy: 0.0001)

        let end = navigator.update(position: halfway, deltaTime: 0.25)
        XCTAssertEqual(end.x, 1, accuracy: 0.0001)
        XCTAssertEqual(end.z, 1, accuracy: 0.0001)
        XCTAssertTrue(navigator.isComplete)
    }

    func testEmptyPathIsAlreadyComplete() {
        var navigator = WaypointNavigator(waypoints: [])
        XCTAssertTrue(navigator.isComplete)
        XCTAssertEqual(navigator.update(position: .zero, deltaTime: 1), .zero)
    }

    func testInvalidDeltaDoesNotMove() {
        var navigator = WaypointNavigator(
            waypoints: [Vector3(x: 5, y: 0, z: 0)],
            movementSpeed: 2
        )
        XCTAssertEqual(navigator.update(position: .zero, deltaTime: .infinity), .zero)
        XCTAssertEqual(navigator.update(position: .zero, deltaTime: -1), .zero)
    }

    func testZeroSpeedDoesNotMove() {
        var navigator = WaypointNavigator(
            waypoints: [Vector3(x: 5, y: 0, z: 0)],
            movementSpeed: 0
        )
        XCTAssertEqual(navigator.update(position: .zero, deltaTime: 1), .zero)
        XCTAssertFalse(navigator.isComplete)
    }
}
