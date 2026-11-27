import XCTest
@testable import BO1Core

final class PrototypeLevelTests: XCTestCase {
    func testPrototypeRoomHasIndexedGeometry() {
        let level = PrototypeLevel()
        XCTAssertFalse(level.geometry.vertices.isEmpty)
        XCTAssertFalse(level.geometry.indices.isEmpty)
        XCTAssertEqual(level.geometry.indices.count % 3, 0)
        XCTAssertEqual(level.geometry.triangleCount, level.geometry.indices.count / 3)
    }

    func testPrototypeRoomDefinesCollisionObstacles() {
        let level = PrototypeLevel()
        XCTAssertEqual(level.collisionWorld.obstacles.count, 6)
    }
}
