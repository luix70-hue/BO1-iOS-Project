import XCTest
@testable import BO1Core

final class ZombiesRuntimeTests: XCTestCase {
    func testSpawnTicketsCreatePlaceholderEntities() {
        var runtime = ZombiesRuntime(
            initialTargetCount: 3,
            maximumActiveEnemies: 2,
            spawnInterval: 0.1
        )

        XCTAssertEqual(runtime.startNextRound()?.targetsRemaining, 3)
        let created = runtime.advance(deltaTime: 0.2)

        XCTAssertEqual(created.count, 2)
        XCTAssertEqual(runtime.activeEnemyEntities.count, 2)
        XCTAssertEqual(runtime.state.entityCount, 2)
    }

    func testDefeatingEntityRemovesItAndAdvancesRound() {
        var runtime = ZombiesRuntime(
            initialTargetCount: 2,
            maximumActiveEnemies: 2,
            spawnInterval: 0.1
        )
        _ = runtime.startNextRound()
        let created = runtime.advance(deltaTime: 0.2)
        XCTAssertEqual(created.count, 2)

        XCTAssertTrue(runtime.registerEnemyDefeated(entityID: created[0].id))
        XCTAssertFalse(runtime.registerEnemyDefeated(entityID: created[0].id))
        XCTAssertEqual(runtime.activeEnemyEntities.count, 1)
        XCTAssertEqual(runtime.state.game.round.targetsRemaining, 1)
    }

    func testRemainingSpawnCanEnterAfterAnEntityIsRemoved() {
        var runtime = ZombiesRuntime(
            initialTargetCount: 3,
            maximumActiveEnemies: 1,
            spawnInterval: 0.1
        )
        _ = runtime.startNextRound()
        let first = runtime.advance(deltaTime: 0.1)
        XCTAssertEqual(first.count, 1)

        XCTAssertTrue(runtime.registerEnemyDefeated(entityID: first[0].id))
        let second = runtime.advance(deltaTime: 0.1)
        XCTAssertEqual(second.count, 1)
        XCTAssertEqual(runtime.activeEnemyEntities.count, 1)
    }

    func testUnknownEntityCannotAdvanceRoundProgress() {
        var runtime = ZombiesRuntime(initialTargetCount: 2)
        _ = runtime.startNextRound()

        XCTAssertFalse(runtime.registerEnemyDefeated(entityID: 999))
        XCTAssertEqual(runtime.state.game.round.targetsRemaining, 2)
    }

    func testResetClearsRuntimeEntitiesAndGameState() {
        var runtime = ZombiesRuntime(initialTargetCount: 2, spawnInterval: 0.1)
        _ = runtime.startNextRound()
        _ = runtime.advance(deltaTime: 0.2)
        runtime.reset()

        XCTAssertEqual(runtime.state.entityCount, 0)
        XCTAssertTrue(runtime.activeEnemyEntities.isEmpty)
        XCTAssertEqual(runtime.state.game.round.roundNumber, 0)
    }
}
