import XCTest
@testable import BO1Core

final class ZombiesGameSessionTests: XCTestCase {
    func testSessionStartsRoundAndIssuesSpawnTickets() {
        var session = ZombiesGameSession(
            initialTargetCount: 3,
            targetGrowthPerRound: 1,
            maximumActiveEnemies: 2,
            spawnInterval: 0.1
        )

        XCTAssertEqual(session.startNextRound()?.targetsRemaining, 3)
        XCTAssertEqual(session.advance(deltaTime: 0.2).count, 2)
        XCTAssertEqual(session.state.activeEnemies, 2)
        XCTAssertEqual(session.state.pendingSpawns, 1)
    }

    func testDefeatingEnemyFreesSlotAndAdvancesRoundProgress() {
        var session = ZombiesGameSession(
            initialTargetCount: 2,
            maximumActiveEnemies: 1,
            spawnInterval: 0.1
        )
        _ = session.startNextRound()
        XCTAssertEqual(session.advance(deltaTime: 0.1).count, 1)

        XCTAssertTrue(session.registerEnemyDefeated())
        XCTAssertEqual(session.state.round.targetsRemaining, 1)
        XCTAssertEqual(session.state.activeEnemies, 0)

        XCTAssertEqual(session.advance(deltaTime: 0.1).count, 1)
        XCTAssertTrue(session.registerEnemyDefeated())
        XCTAssertEqual(session.state.round.targetsRemaining, 0)
        XCTAssertFalse(session.state.round.isActive)
    }

    func testCannotStartNextRoundUntilCurrentRoundIsComplete() {
        var session = ZombiesGameSession(initialTargetCount: 1, spawnInterval: 0.1)
        _ = session.startNextRound()

        XCTAssertNil(session.startNextRound())
        _ = session.advance(deltaTime: 0.1)
        XCTAssertTrue(session.registerEnemyDefeated())

        XCTAssertEqual(session.startNextRound()?.roundNumber, 2)
    }

    func testCannotDefeatEnemyBeforeOneHasSpawned() {
        var session = ZombiesGameSession(initialTargetCount: 2)
        _ = session.startNextRound()

        XCTAssertFalse(session.registerEnemyDefeated())
        XCTAssertEqual(session.state.round.targetsRemaining, 2)
    }

    func testResetClearsRoundAndSpawnState() {
        var session = ZombiesGameSession(initialTargetCount: 2)
        _ = session.startNextRound()
        _ = session.advance(deltaTime: 2)
        session.reset()

        XCTAssertEqual(session.state.round.roundNumber, 0)
        XCTAssertEqual(session.state.activeEnemies, 0)
        XCTAssertEqual(session.state.pendingSpawns, 0)
        XCTAssertFalse(session.state.isSpawning)
    }
}
