import Foundation

public enum PerkID: String, CaseIterable, Codable, Hashable, Sendable {
    case juggernog, quickRevive, speedCola, doubleTapRootBeer
    case phdFlopper, staminUp, deadshotDaiquiri, muleKick
}

public struct PerkDefinition: Codable, Sendable {
    public let id: PerkID
    public let soloPrice: Int
    public let cooperativePrice: Int

    public static let all: [PerkDefinition] = [
        .init(id: .juggernog, soloPrice: 2_500, cooperativePrice: 2_500),
        .init(id: .quickRevive, soloPrice: 500, cooperativePrice: 1_500),
        .init(id: .speedCola, soloPrice: 3_000, cooperativePrice: 3_000),
        .init(id: .doubleTapRootBeer, soloPrice: 2_000, cooperativePrice: 2_000),
        .init(id: .phdFlopper, soloPrice: 2_000, cooperativePrice: 2_000),
        .init(id: .staminUp, soloPrice: 2_000, cooperativePrice: 2_000),
        .init(id: .deadshotDaiquiri, soloPrice: 1_500, cooperativePrice: 1_500),
        .init(id: .muleKick, soloPrice: 4_000, cooperativePrice: 4_000)
    ]
}

public enum MatchMode: Sendable { case solo, cooperative }
public enum IncomingDamageKind: Sendable { case zombie, fall, selfInflictedExplosion, environmental }

public struct PhDExplosion: Codable, Sendable {
    public let radius: Float
    public let damage: Float
    public let origin: SIMD3<Float>
}

public enum PerkPurchaseResult: Equatable, Sendable {
    case purchased(PerkID)
    case alreadyOwned
    case insufficientPoints(required: Int, available: Int)
    case quickReviveUnavailable
}

public struct PlayerPerkState: Sendable {
    public private(set) var points: Int
    public private(set) var ownedPerks: Set<PerkID>
    public private(set) var health: Float
    public private(set) var maximumHealth: Float
    public private(set) var isDowned: Bool
    public private(set) var quickRevivesRemaining: Int
    public private(set) var carriedEquipment: [String]
    public private(set) var temporaryReviveEffectTimeRemaining: TimeInterval

    public let matchMode: MatchMode
    public let baseMovementSpeed: Float
    public let baseSprintDuration: TimeInterval
    public let baseEquipmentSlots: Int

    public init(points: Int = 500, matchMode: MatchMode, initialHealth: Float = 100,
                baseMovementSpeed: Float = 1, baseSprintDuration: TimeInterval = 5,
                carriedEquipment: [String] = [], baseEquipmentSlots: Int = 2) {
        self.points = max(0, points)
        self.matchMode = matchMode
        self.ownedPerks = []
        self.maximumHealth = 100
        self.health = min(max(0, initialHealth), 100)
        self.isDowned = false
        self.quickRevivesRemaining = matchMode == .solo ? 3 : 0
        self.carriedEquipment = Array(carriedEquipment.prefix(max(1, baseEquipmentSlots)))
        self.temporaryReviveEffectTimeRemaining = 0
        self.baseMovementSpeed = max(0.01, baseMovementSpeed)
        self.baseSprintDuration = max(0, baseSprintDuration)
        self.baseEquipmentSlots = max(1, baseEquipmentSlots)
    }

    public var movementSpeed: Float {
        baseMovementSpeed * (ownedPerks.contains(.staminUp) ? 1.07 : 1)
    }

    public var sprintDuration: TimeInterval {
        baseSprintDuration * (ownedPerks.contains(.staminUp) ? 2 : 1)
    }

    public var maximumEquipmentSlots: Int {
        baseEquipmentSlots + (ownedPerks.contains(.muleKick) ? 1 : 0)
    }

    public var ignoresFallDamage: Bool { ownedPerks.contains(.phdFlopper) }
    public var ignoresSelfExplosionDamage: Bool { ownedPerks.contains(.phdFlopper) }

    @discardableResult
    public mutating func purchase(_ perk: PerkID) -> PerkPurchaseResult {
        guard !ownedPerks.contains(perk) else { return .alreadyOwned }
        if perk == .quickRevive, matchMode == .solo, quickRevivesRemaining == 0 {
            return .quickReviveUnavailable
        }
        guard let definition = PerkDefinition.all.first(where: { $0.id == perk }) else {
            return .quickReviveUnavailable
        }
        let price = matchMode == .solo ? definition.soloPrice : definition.cooperativePrice
        guard points >= price else {
            return .insufficientPoints(required: price, available: points)
        }
        points -= price
        ownedPerks.insert(perk)
        if perk == .juggernog {
            maximumHealth = 250
            health = min(maximumHealth, health + 150)
        }
        return .purchased(perk)
    }

    @discardableResult
    public mutating func spendPoints(_ amount: Int) -> Bool {
        guard amount >= 0, points >= amount else { return false }
        points -= amount
        return true
    }

    public mutating func awardPoints(_ amount: Int) {
        points = max(0, points + amount)
    }

    @discardableResult
    public mutating func carryEquipment(_ equipmentID: String) -> Bool {
        guard carriedEquipment.count < maximumEquipmentSlots else { return false }
        carriedEquipment.append(equipmentID)
        return true
    }

    public mutating func dropEquipment(_ equipmentID: String) {
        carriedEquipment.removeAll { $0 == equipmentID }
    }

    @discardableResult
    public mutating func applyDamage(_ amount: Float, kind: IncomingDamageKind) -> Bool {
        guard amount > 0, !isDowned else { return false }
        if kind == .fall && ignoresFallDamage { return false }
        if kind == .selfInflictedExplosion && ignoresSelfExplosionDamage { return false }
        health = max(0, health - amount)
        if health == 0 {
            if matchMode == .solo,
               ownedPerks.contains(.quickRevive),
               quickRevivesRemaining > 0 {
                performSoloQuickRevive()
                return true
            }
            isDowned = true
            return true
        }
        return false
    }

    private mutating func performSoloQuickRevive() {
        quickRevivesRemaining -= 1
        health = maximumHealth
        isDowned = false
        temporaryReviveEffectTimeRemaining = 10
    }

    public mutating func tick(_ deltaTime: TimeInterval) {
        guard deltaTime > 0, temporaryReviveEffectTimeRemaining > 0 else { return }
        temporaryReviveEffectTimeRemaining = max(0, temporaryReviveEffectTimeRemaining - deltaTime)
    }

    public mutating func completeCooperativeRevive(restoredHealth: Float = 100) {
        guard matchMode == .cooperative, isDowned else { return }
        isDowned = false
        health = min(maximumHealth, max(1, restoredHealth))
    }

    public func phdDiveExplosion(at position: SIMD3<Float>, heightAboveGround: Float,
                                 minimumDiveHeight: Float = 2.5,
                                 radius: Float = 6, damage: Float = 500) -> PhDExplosion? {
        guard ownedPerks.contains(.phdFlopper), heightAboveGround >= minimumDiveHeight else {
            return nil
        }
        return PhDExplosion(radius: radius, damage: damage, origin: position)
    }

    public mutating func resetForNewMatch() {
        ownedPerks.removeAll()
        maximumHealth = 100
        health = 100
        isDowned = false
        quickRevivesRemaining = matchMode == .solo ? 3 : 0
        temporaryReviveEffectTimeRemaining = 0
    }
}
