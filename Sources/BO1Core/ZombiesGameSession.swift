import Foundation

/// Coordinates round progression and timed spawn scheduling for the original survival prototype.
public struct ZombiesGameSession: Sendable {
    private var roundDirector: ZombiesRoundDirector
    private var spawnDirector: EnemySpawnDirector

    public init(
        initialTargetCount: Int = 6,
        targetGrowthPerRound: Int = 2,
        maximumTargetCount: Int = 100,
        maximumActiveEnemies: Int = 6,
        spawnInterval: TimeInterval = 1.5
    ) {
        self.roundDirector = ZombiesRoundDirector(
            initialTargetCount: initialTargetCount,
            targetGrowthPerRound: targetGrowthPerRound,
            maximumTargetCount: maximumTargetCount
        )
        self.spawnDirector = EnemySpawnDirector(
            maximumActiveEnemies: maximumActiveEnemies,
            spawnInterval: spawnInterval
        )
    }

    public var state: ZombiesGameSessionState {
        ZombiesGameSessionState(
            round: roundDirector.state,
            spawnedThisRound: spawnDirector.spawnedCount,
            activeEnemies: spawnDirector.activeCount,
            pendingSpawns: max(0, spawnDirector.totalToSpawn - spawnDirector.spawnedCount),
            isSpawning: spawnDirector.isRunning
        )
    }

    /// Starts a new round only after the previous round has been fully completed.
    @discardableResult
    public mutating func startNextRound() -> ZombiesRoundState? {
        guard let round = roundDirector.startNextRound() else { return nil }
        spawnDirector.begin(round: round)
        return round
    }

    /// Advances the spawn scheduler and returns tickets for the game layer to instantiate.
    public mutating func advance(deltaTime: TimeInterval) -> [SpawnTicket] {
        spawnDirector.advance(deltaTime: deltaTime)
    }

    /// Completes one active enemy. Returns false if there is no active enemy to complete.
    @discardableResult
    public mutating func registerEnemyDefeated() -> Bool {
        guard spawnDirector.registerDefeated() == 1 else { return false }
        _ = roundDirector.registerTargetDefeated()
        return true
    }

    public mutating func reset() {
        roundDirector.reset()
        spawnDirector.reset()
    }
}

public struct ZombiesGameSessionState: Equatable, Sendable {
    public let round: ZombiesRoundState
    public let spawnedThisRound: Int
    public let activeEnemies: Int
    public let pendingSpawns: Int
    public let isSpawning: Bool

    public init(
        round: ZombiesRoundState,
        spawnedThisRound: Int,
        activeEnemies: Int,
        pendingSpawns: Int,
        isSpawning: Bool
    ) {
        self.round = round
        self.spawnedThisRound = spawnedThisRound
        self.activeEnemies = activeEnemies
        self.pendingSpawns = pendingSpawns
        self.isSpawning = isSpawning
    }
}
