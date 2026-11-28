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

    func testPrototypeExposesAllMeshBatchesForRendering() {
        let level = PrototypeLevel()
        XCTAssertFalse(level.geometries.isEmpty)
        XCTAssertEqual(level.geometry, level.geometries[0])
        XCTAssertTrue(level.geometries.allSatisfy {
            !$0.vertices.isEmpty && !$0.indices.isEmpty && $0.indices.count % 3 == 0
        })
        XCTAssertEqual(
            level.geometries.reduce(0) { $0 + $1.triangleCount },
            level.geometries.reduce(0) { $0 + $1.indices.count / 3 }
        )
    }

    func testPrototypeRoomDefinesCollisionObstacles() {
        let level = PrototypeLevel()
        XCTAssertEqual(level.collisionWorld.obstacles.count, 6)
    }
}
