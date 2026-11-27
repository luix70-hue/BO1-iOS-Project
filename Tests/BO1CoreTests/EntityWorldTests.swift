import XCTest
@testable import BO1Core

final class EntityWorldTests: XCTestCase {
    func testCreateAssignsDeterministicIDsAndStoresTransform() {
        var world = EntityWorld()
        let first = world.create(position: Vector3(x: 1, y: 2, z: 3))
        let second = world.create()

        XCTAssertEqual(first?.id, 1)
        XCTAssertEqual(second?.id, 2)
        XCTAssertEqual(first?.position, Vector3(x: 1, y: 2, z: 3))
        XCTAssertEqual(world.count, 2)
    }

    func testEntityWorldIntegratesVelocity() {
        var world = EntityWorld()
        let entity = world.create(
            position: .zero,
            velocity: Vector3(x: 2, y: 0, z: -1)
        )!
        world.update(deltaTime: 0.5)

        XCTAssertEqual(
            world.entity(id: entity.id)?.position,
            Vector3(x: 0.5, y: 0, z: -0.25)
        )
    }

    func testUpdateUsesBoundedDeltaAndIgnoresInvalidDelta() {
        var world = EntityWorld()
        let entity = world.create(velocity: Vector3(x: 4, y: 0, z: 0))!

        world.update(deltaTime: .infinity)
        XCTAssertEqual(world.entity(id: entity.id)?.position, .zero)

        world.update(deltaTime: 1)
        let actualX = world.entity(id: entity.id)?.position.x
        XCTAssertNotNil(actualX)
        XCTAssertEqual(actualX!, Float(1), accuracy: Float(0.0001))
    }

    func testUpdateAndRemoveEntity() {
        var world = EntityWorld()
        var entity = world.create()!
        entity.position = Vector3(x: 4, y: 0, z: 2)

        XCTAssertTrue(world.updateEntity(entity))
        XCTAssertEqual(world.entity(id: entity.id)?.position, entity.position)
        XCTAssertEqual(world.remove(id: entity.id), entity)
        XCTAssertNil(world.entity(id: entity.id))
        XCTAssertFalse(world.updateEntity(entity))
    }

    func testEntitiesAreReturnedInIDOrder() {
        var world = EntityWorld()
        _ = world.create()
        _ = world.create()
        XCTAssertEqual(world.allEntities.map(\\.id), [1, 2])
    }

    func testRemoveAllCanResetIDSequence() {
        var world = EntityWorld()
        _ = world.create()
        world.removeAll(keepingIDSequence: false)
        XCTAssertEqual(world.create()?.id, 1)
    }
}
