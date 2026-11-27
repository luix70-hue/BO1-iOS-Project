import Foundation

/// Owns the round progression rules for an original, project-owned survival prototype.
/// This is not a reproduction of Black Ops 1's proprietary game logic.
public struct ZombiesRoundState: Equatable, Sendable {
    public let roundNumber: Int
    public let targetsRemaining: Int
    public let targetsDefeated: Int
    public let isActive: Bool

    public init(roundNumber: Int, targetsRemaining: Int, targetsDefeated: Int, isActive: Bool) {
        self.roundNumber = roundNumber
        self.targetsRemaining = targetsRemaining
        self.targetsDefeated = targetsDefeated
        self.isActive = isActive
    }
}

public struct ZombiesRoundDirector: Sendable {
    public let initialTargetCount: Int
    public let targetGrowthPerRound: Int
    public let maximumTargetCount: Int

    public private(set) var roundNumber = 0
    public private(set) var targetsRemaining = 0
    public private(set) var targetsDefeated = 0
    public private(set) var isActive = false

    public init(
        initialTargetCount: Int = 6,
        targetGrowthPerRound: Int = 2,
        maximumTargetCount: Int = 100
    ) {
        self.initialTargetCount = max(1, initialTargetCount)
        self.targetGrowthPerRound = max(0, targetGrowthPerRound)
        self.maximumTargetCount = max(1, maximumTargetCount)
    }

    /// Starts the next round only when the previous round is complete.
    @discardableResult
    public mutating func startNextRound() -> ZombiesRoundState? {
        guard !isActive else { return nil }

        roundNumber += 1
        let growth = (roundNumber - 1).multipliedReportingOverflow(by: targetGrowthPerRound)
        let rawCount = growth.overflow ? maximumTargetCount : initialTargetCount.addingReportingOverflow(growth.partialValue).partialValue
        targetsRemaining = min(maximumTargetCount, max(1, rawCount))
        targetsDefeated = 0
        isActive = true
        return state
    }

    /// Records one completed target encounter. Returns true when this round ends.
    @discardableResult
    public mutating func registerTargetDefeated() -> Bool {
        guard isActive, targetsRemaining > 0 else { return false }

        targetsRemaining -= 1
        targetsDefeated += 1
        if targetsRemaining == 0 {
            isActive = false
            return true
        }
        return false
    }

    public var state: ZombiesRoundState {
        ZombiesRoundState(
            roundNumber: roundNumber,
            targetsRemaining: targetsRemaining,
            targetsDefeated: targetsDefeated,
            isActive: isActive
        )
    }

    public mutating func reset() {
        roundNumber = 0
        targetsRemaining = 0
        targetsDefeated = 0
        isActive = false
    }
}
