import Foundation

/// Schedules abstract enemy spawn tickets for the original survival prototype.
/// It does not define enemy appearance, animation, combat, or BO1-specific behavior.
public struct SpawnTicket: Equatable, Sendable {
    public let sequenceNumber: Int

    public init(sequenceNumber: Int) {
        self.sequenceNumber = sequenceNumber
    }
}

public struct EnemySpawnDirector: Sendable {
    public let maximumActiveEnemies: Int
    public let spawnInterval: TimeInterval

    public private(set) var totalToSpawn = 0
    public private(set) var spawnedCount = 0
    public private(set) var activeCount = 0
    public private(set) var isRunning = false

    private var timeUntilSpawn: TimeInterval = 0

    public init(
        maximumActiveEnemies: Int = 6,
        spawnInterval: TimeInterval = 1.5
    ) {
        // Keep the prototype's active-enemy budget bounded for mobile memory and CPU use.
        self.maximumActiveEnemies = min(max(1, maximumActiveEnemies), 24)
        let safeInterval = spawnInterval.isFinite ? spawnInterval : 1.5
        self.spawnInterval = min(max(safeInterval, 0.05), 60)
    }

    /// Begins scheduling the remaining targets in an active round.
    public mutating func begin(round: ZombiesRoundState) {
        totalToSpawn = round.isActive ? max(0, round.targetsRemaining) : 0
        spawnedCount = 0
        activeCount = 0
        timeUntilSpawn = 0
        isRunning = totalToSpawn > 0
    }

    /// Advances the scheduler and returns any newly issued spawn tickets.
    /// A full active-enemy budget pauses the spawn timer instead of building a backlog.
    public mutating func advance(deltaTime: TimeInterval) -> [SpawnTicket] {
        guard isRunning else { return [] }
        let safeDelta = deltaTime.isFinite ? max(0, deltaTime) : 0
        guard safeDelta > 0 else { return [] }

        var remainingTime = safeDelta
        var tickets: [SpawnTicket] = []

        while remainingTime > 0,
              spawnedCount < totalToSpawn,
              activeCount < maximumActiveEnemies {
            let timeNeeded = max(0, spawnInterval - timeUntilSpawn)
            if remainingTime < timeNeeded {
                timeUntilSpawn += remainingTime
                remainingTime = 0
            } else {
                remainingTime -= timeNeeded
                timeUntilSpawn = 0
                spawnedCount += 1
                activeCount += 1
                tickets.append(SpawnTicket(sequenceNumber: spawnedCount))
            }
        }

        if spawnedCount >= totalToSpawn {
            isRunning = false
        }
        return tickets
    }

    /// Releases active slots when encounters are completed.
    @discardableResult
    public mutating func registerDefeated(count: Int = 1) -> Int {
        guard count > 0 else { return 0 }
        let released = min(count, activeCount)
        activeCount -= released
        return released
    }

    public mutating func reset() {
        totalToSpawn = 0
        spawnedCount = 0
        activeCount = 0
        timeUntilSpawn = 0
        isRunning = false
    }
}
