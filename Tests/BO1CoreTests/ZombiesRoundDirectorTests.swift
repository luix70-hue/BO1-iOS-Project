import XCTest
@testable import BO1Core

final class ZombiesRoundDirectorTests: XCTestCase {
    func testFirstRoundStartsWithConfiguredCount() {
        var director = ZombiesRoundDirector(initialTargetCount: 5, targetGrowthPerRound: 3)
        let started = director.startNextRound()

        XCTAssertEqual(started?.roundNumber, 1)
        XCTAssertEqual(started?.targetsRemaining, 5)
        XCTAssertEqual(started?.targetsDefeated, 0)
        XCTAssertEqual(started?.isActive, true)
    }

    func testCannotStartAnotherRoundWhileCurrentRoundIsActive() {
        var director = ZombiesRoundDirector()
        XCTAssertNotNil(director.startNextRound())
        XCTAssertNil(director.startNextRound())
        XCTAssertEqual(director.roundNumber, 1)
    }

    func testRoundCompletesAfterAllTargetsAreRegistered() {
        var director = ZombiesRoundDirector(initialTargetCount: 2, targetGrowthPerRound: 1)
        _ = director.startNextRound()

        XCTAssertFalse(director.registerTargetDefeated())
        XCTAssertTrue(director.registerTargetDefeated())
        XCTAssertFalse(director.state.isActive)
        XCTAssertEqual(director.state.targetsRemaining, 0)
        XCTAssertEqual(director.state.targetsDefeated, 2)
    }

    func testNextRoundIncreasesCountAndResetRestoresInitialState() {
        var director = ZombiesRoundDirector(initialTargetCount: 2, targetGrowthPerRound: 2)
        _ = director.startNextRound()
        _ = director.registerTargetDefeated()
        _ = director.registerTargetDefeated()

        let second = director.startNextRound()
        XCTAssertEqual(second?.roundNumber, 2)
        XCTAssertEqual(second?.targetsRemaining, 4)

        director.reset()
        XCTAssertEqual(director.state, ZombiesRoundState(
            roundNumber: 0,
            targetsRemaining: 0,
            targetsDefeated: 0,
            isActive: false
        ))
    }

    func testTargetCountNeverExceedsConfiguredMaximum() {
        var director = ZombiesRoundDirector(
            initialTargetCount: 8,
            targetGrowthPerRound: 20,
            maximumTargetCount: 10
        )
        _ = director.startNextRound()
        _ = director.registerTargetDefeated()
        while director.registerTargetDefeated() == false && director.state.isActive {}
        let next = director.startNextRound()

        XCTAssertEqual(next?.targetsRemaining, 10)
    }

    func testCannotRegisterDefeatOutsideActiveRound() {
        var director = ZombiesRoundDirector()
        XCTAssertFalse(director.registerTargetDefeated())
        XCTAssertEqual(director.state.roundNumber, 0)
        XCTAssertFalse(director.state.isActive)
    }
}
