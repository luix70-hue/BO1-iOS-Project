import Foundation
import simd

public enum ZombieAIState: Sendable {
    case idle, chasing, attacking, defeated
}

public struct ZombieAgent: Identifiable, Sendable {
    public let id: UUID
    public var position: SIMD3<Float>
    public var health: Float
    public var state: ZombieAIState
    public var attackCooldown: Float

    public init(id: UUID = UUID(), position: SIMD3<Float>, health: Float = 150) {
        self.id = id
        self.position = position
        self.health = max(1, health)
        self.state = .idle
        self.attackCooldown = 0
    }
}

/// Small value-type simulation suitable for updating a capped group of agents.
public struct ZombieAI: Sendable {
    public private(set) var agents: [ZombieAgent] = []
    public let maximumAgents: Int

    public init(maximumAgents: Int = 24) {
        self.maximumAgents = min(max(1, maximumAgents), 24)
    }

    @discardableResult
    public mutating func spawn(at position: SIMD3<Float>, health: Float = 150) -> UUID? {
        guard agents.count < maximumAgents else { return nil }
        let agent = ZombieAgent(position: position, health: health)
        agents.append(agent)
        return agent.id
    }

    public mutating func applyDamage(_ amount: Float, to id: UUID) {
        guard let index = agents.firstIndex(where: { $0.id == id }),
              agents[index].state != .defeated else { return }
        agents[index].health -= max(0, amount)
        if agents[index].health <= 0 {
            agents[index].health = 0
            agents[index].state = .defeated
        }
    }

    public mutating func update(deltaTime: Float, playerPosition: SIMD3<Float>,
                                moveSpeed: Float = 1.8, attackRange: Float = 1.25) {
        let dt = min(max(deltaTime, 0), 0.05)
        for index in agents.indices {
            guard agents[index].state != .defeated else { continue }
            let offset = playerPosition - agents[index].position
            let distanceSquared = simd_length_squared(offset)
            let distance = sqrt(max(distanceSquared, 0.000001))
            agents[index].attackCooldown = max(0, agents[index].attackCooldown - dt)
            if distance <= attackRange {
                agents[index].state = .attacking
            } else {
                agents[index].state = .chasing
                agents[index].position += (offset / distance) * (max(0, moveSpeed) * dt)
            }
        }
    }

    public mutating func removeDefeated() {
        agents.removeAll { $0.state == .defeated }
    }

    public mutating func reset() { agents.removeAll(keepingCapacity: true) }
}
