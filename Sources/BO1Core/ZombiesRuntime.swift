import Foundation

/// Connects abstract round spawn tickets to original placeholder 3D entities.
public struct ZombiesRuntime: Sendable {
    private var session: ZombiesGameSession
    private var entities = EntityWorld()
    private var enemyEntityIDs: Set<UInt64> = []

    public init(
        initialTargetCount: Int = 6,
        targetGrowthPerRound: Int = 2,
        maximumTargetCount: Int = 100,
        maximumActiveEnemies: Int = 6,
        spawnInterval: TimeInterval = 1.5
    ) {
        self.session = ZombiesGameSession(
            initialTargetCount: initialTargetCount,
            targetGrowthPerRound: targetGrowthPerRound,
            maximumTargetCount: maximumTargetCount,
            maximumActiveEnemies: maximumActiveEnemies,
            spawnInterval: spawnInterval
        )
    }

    public var state: ZombiesRuntimeState {
        ZombiesRuntimeState(
            game: session.state,
            entityCount: entities.count
        )
    }

    public var activeEnemyEntities: [Entity3D] {
        entities.allEntities.filter { enemyEntityIDs.contains($0.id) }
    }

    @discardableResult
    public mutating func startNextRound() -> ZombiesRoundState? {
        session.startNextRound()
    }

    /// Issues spawn tickets and creates one placeholder entity for each ticket.
    @discardableResult
    public mutating func advance(deltaTime: TimeInterval) -> [Entity3D] {
        let tickets = session.advance(deltaTime: deltaTime)
        guard !tickets.isEmpty else { return [] }

        var created: [Entity3D] = []
        for ticket in tickets {
            let angle = Float(ticket.sequenceNumber) * 2.3999632
            let radius: Float = 3.5
            let position = Vector3(
                x: cos(angle) * radius,
                y: 0,
                z: sin(angle) * radius
            )
            guard let entity = entities.create(position: position) else { continue }
            enemyEntityIDs.insert(entity.id)
            created.append(entity)
        }
        return created
    }

    /// Removes an active enemy entity and advances round progress exactly once.
    @discardableResult
    public mutating func registerEnemyDefeated(entityID: UInt64) -> Bool {
        guard enemyEntityIDs.contains(entityID) else { return false }
        guard session.registerEnemyDefeated() else { return false }

        enemyEntityIDs.remove(entityID)
        _ = entities.remove(id: entityID)
        return true
    }

    public mutating func updateEntities(deltaTime: TimeInterval) {
        entities.update(deltaTime: deltaTime)
    }

    public mutating func reset() {
        session.reset()
        entities.removeAll(keepingIDSequence: false)
        enemyEntityIDs.removeAll()
    }
}

public struct ZombiesRuntimeState: Equatable, Sendable {
    public let game: ZombiesGameSessionState
    public let entityCount: Int

    public init(game: ZombiesGameSessionState, entityCount: Int) {
        self.game = game
        self.entityCount = entityCount
    }
}
