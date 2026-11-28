import XCTest
@testable import BO1Core

final class EnemySpawnDirectorTests: XCTestCase {
    private func activeRound(_ count: Int) -> ZombiesRoundState {
        ZombiesRoundState(
            roundNumber: 1,
            targetsRemaining: count,
            targetsDefeated: 0,
            isActive: true
        )
    }

    func testActiveEnemyBudgetIsClampedToMobileSafeRange() {
        XCTAssertEqual(EnemySpawnDirector(maximumActiveEnemies: 0).maximumActiveEnemies, 1)
        XCTAssertEqual(EnemySpawnDirector(maximumActiveEnemies: 1000).maximumActiveEnemies, 24)
        XCTAssertEqual(EnemySpawnDirector(maximumActiveEnemies: 12).maximumActiveEnemies, 12)
    }

    func testBeginsWithRoundRemainingCount() {
        var director = EnemySpawnDirector()
        director.begin(round: activeRound(4))

        XCTAssertEqual(director.totalToSpawn, 4)
        XCTAssertEqual(director.spawnedCount, 0)
        XCTAssertEqual(director.activeCount, 0)
        XCTAssertTrue(director.isRunning)
    }

    func testSpawnIntervalControlsTicketTiming() {
        var director = EnemySpawnDirector(maximumActiveEnemies: 4, spawnInterval: 1)
        director.begin(round: activeRound(3))

        XCTAssertTrue(director.advance(deltaTime: 0.5).isEmpty)
        XCTAssertEqual(director.advance(deltaTime: 0.5), [SpawnTicket(sequenceNumber: 1)])
    }

    func testActiveEnemyLimitPausesFurtherSpawning() {
        var director = EnemySpawnDirector(maximumActiveEnemies: 2, spawnInterval: 0.1)
        director.begin(round: activeRound(4))

        XCTAssertEqual(director.advance(deltaTime: 1).count, 2)
        XCTAssertEqual(director.activeCount, 2)
        XCTAssertTrue(director.advance(deltaTime: 1).isEmpty)

        XCTAssertEqual(director.registerDefeated(), 1)
        XCTAssertEqual(director.advance(deltaTime: 0.1), [SpawnTicket(sequenceNumber: 3)])
    }

    func testSchedulerStopsAfterAllTicketsAreIssued() {
        var director = EnemySpawnDirector(maximumActiveEnemies: 5, spawnInterval: 0.1)
        director.begin(round: activeRound(2))

        XCTAssertEqual(director.advance(deltaTime: 1).count, 2)
        XCTAssertFalse(director.isRunning)
        XCTAssertTrue(director.advance(deltaTime: 1).isEmpty)
    }

    func testInactiveRoundDoesNotScheduleSpawns() {
        var director = EnemySpawnDirector()
        director.begin(round: ZombiesRoundState(
            roundNumber: 0,
            targetsRemaining: 10,
            targetsDefeated: 0,
            isActive: false
        ))

        XCTAssertFalse(director.isRunning)
        XCTAssertTrue(director.advance(deltaTime: 10).isEmpty)
    }

    func testInvalidDeltaDoesNotAdvanceScheduler() {
        var director = EnemySpawnDirector(spawnInterval: 1)
        director.begin(round: activeRound(2))

        XCTAssertTrue(director.advance(deltaTime: .infinity).isEmpty)
        XCTAssertTrue(director.advance(deltaTime: -1).isEmpty)
        XCTAssertEqual(director.spawnedCount, 0)
    }
}
