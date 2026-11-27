import XCTest
@testable import BO1Core

final class CollisionWorldTests: XCTestCase {
    private let wall = CollisionBox(
        minimum: Vector3(x: 1, y: -1, z: -2),
        maximum: Vector3(x: 2, y: 2, z: 2)
    )

    func testMovementStopsAtObstacle() {
        let world = CollisionWorld(obstacles: [wall])
        let result = world.resolve(
            from: Vector3(x: 0, y: 0, z: 0),
            proposed: Vector3(x: 1.5, y: 0, z: 0),
            radius: 0.25
        )
        XCTAssertEqual(result.x, 0)
        XCTAssertEqual(result.z, 0)
    }

    func testMovementCanSlideAlongWall() {
        let world = CollisionWorld(obstacles: [wall])
        let result = world.resolve(
            from: Vector3(x: 0, y: 0, z: 0),
            proposed: Vector3(x: 1.5, y: 0, z: 3),
            radius: 0.25
        )
        XCTAssertEqual(result.x, 0)
        XCTAssertEqual(result.z, 3)
    }

    func testEmptyWorldDoesNotChangeMovement() {
        let proposed = Vector3(x: 2, y: 0, z: -4)
        XCTAssertEqual(
            CollisionWorld.empty.resolve(from: .zero, proposed: proposed, radius: 0.25),
            proposed
        )
    }
}
