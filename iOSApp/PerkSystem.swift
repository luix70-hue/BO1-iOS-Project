import Foundation

public enum PerkID: String, CaseIterable, Codable, Sendable {
    case juggernog, quickRevive, speedCola, doubleTapRootBeer
    case phdFlopper, staminUp, deadshotDaiquiri, muleKick
}

public struct PerkDefinition: Codable, Sendable {
    public let id: PerkID
    public let soloPrice: Int
    public let cooperativePrice: Int

    public var priceInSolo: Int { soloPrice }
    public var priceInCoop: Int { cooperativePrice }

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

public enum MatchMode: Sendable {
    case solo
    case cooperative
}

public enum IncomingDamageKind: Sendable {
    case zombie
    case fall
    case selfInflictedExplosion
    case environmental
}

public enum AimTarget: Sendable {
    case torso
    case head
}

public struct WeaponRuntimeState: Codable, Sendable, Identifiable {
    public var id: UUID
    public var displayName: String
    public var baseReloadDuration: TimeInterval
    public var baseFireInterval: TimeInterval
    public var baseHipSpreadRadians: Float
    public var baseIdleSwayRadians: Float
    public var reloadProgress: TimeInterval
    public var isReloading: Bool
    public var isTemporaryReviveWeapon: Bool

    public init(
        id: UUID = UUID(),
        displayName: String,
        baseReloadDuration: TimeInterval,
        baseFireInterval: TimeInterval,
        baseHipSpreadRadians: Float,
        baseIdleSwayRadians: Float,
        reloadProgress: TimeInterval = 0,
        isReloading: Bool = false,
        isTemporaryReviveWeapon: Bool = false
    ) {
        self.id = id
        self.displayName = displayName
        self.baseReloadDuration = max(0, baseReloadDuration)
        self.baseFireInterval = max(0.001, baseFireInterval)
        self.baseHipSpreadRadians = max(0, baseHipSpreadRadians)
        self.baseIdleSwayRadians = max(0, baseIdleSwayRadians)
        self.reloadProgress = max(0, reloadProgress)
        self.isReloading = isReloading
        self.isTemporaryReviveWeapon = isTemporaryReviveWeapon
    }

    public func reloadDuration(hasSpeedCola: Bool) -> TimeInterval {
        baseReloadDuration * (hasSpeedCola ? 0.5 : 1.0)
    }

    public func fireInterval(hasDoubleTap: Bool) -> TimeInterval {
        baseFireInterval / (hasDoubleTap ? (4.0 / 3.0) : 1.0)
    }

    public func hipSpread(hasDeadshot: Bool) -> Float {
        baseHipSpreadRadians * (hasDeadshot ? 0.65 : 1.0)
    }

    public func idleSway(hasDeadshot: Bool) -> Float {
        hasDeadshot ? 0 : baseIdleSwayRadians
    }
}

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
    case weaponSlotsFull
}

public struct PlayerPerkState: Sendable {
    public private(set) var points: Int
    public private(set) var ownedPerks: Set<PerkID>
    public private(set) var health: Float
    public private(set) var maximumHealth: Float
    public private(set) var isDowned: Bool
    public private(set) var quickRevivesRemaining: Int
    public private(set) var weapons: [WeaponRuntimeState]
    public private(set) var temporaryReviveWeaponTimeRemaining: TimeInterval

    public let matchMode: MatchMode
    public let baseMovementSpeed: Float
    public let baseSprintDuration: TimeInterval
    public let weaponSlotLimit: Int

    public init(
        points: Int = 500,
        matchMode: MatchMode,
        initialHealth: Float = 100,
        baseMovementSpeed: Float = 1,
        baseSprintDuration: TimeInterval = 5,
        initialWeapons: [WeaponRuntimeState] = [],
        weaponSlotLimit: Int = 2
    ) {
        self.points = max(0, points)
        self.matchMode = matchMode
        self.ownedPerks = []
        self.maximumHealth = 100
        self.health = min(max(0, initialHealth), 100)
        self.isDowned = false
        self.quickRevivesRemaining = matchMode == .solo ? 3 : 0
        self.weapons = Array(initialWeapons.prefix(max(1, weaponSlotLimit)))
        self.temporaryReviveWeaponTimeRemaining = 0
        self.baseMovementSpeed = max(0.01, baseMovementSpeed)
        self.baseSprintDuration = max(0, baseSprintDuration)
        self.weaponSlotLimit = max(1, weaponSlotLimit)
    }

    public var movementSpeed: Float {
        baseMovementSpeed * (ownedPerks.contains(.staminUp) ? 1.07 : 1)
    }

    public var sprintDuration: TimeInterval {
        baseSprintDuration * (ownedPerks.contains(.staminUp) ? 2 : 1)
    }

    public var aimTarget: AimTarget {
        ownedPerks.contains(.deadshotDaiquiri) ? .head : .torso
    }

    public var ignoresFallDamage: Bool { ownedPerks.contains(.phdFlopper) }
    public var ignoresSelfExplosionDamage: Bool { ownedPerks.contains(.phdFlopper) }
    public var maximumWeaponSlots: Int {
        weaponSlotLimit + (ownedPerks.contains(.muleKick) ? 1 : 0)
    }

    public mutating func awardPoints(_ amount: Int) {
        points = max(0, points + amount)
    }

    @discardableResult
    public mutating func purchase(_ perk: PerkID) -> PerkPurchaseResult {
        guard !ownedPerks.contains(perk) else { return .alreadyOwned }
        if perk == .quickRevive, matchMode == .solo, quickRevivesRemaining == 0 {
            return .quickReviveUnavailable
        }
        if perk == .muleKick, weapons.count > weaponSlotLimit {
            return .weaponSlotsFull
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

    public mutating func addWeapon(_ weapon: WeaponRuntimeState) -> Bool {
        guard weapons.count < maximumWeaponSlots else { return false }
        weapons.append(weapon)
        return true
    }

    public mutating func replaceWeapon(at index: Int, with weapon: WeaponRuntimeState) {
        guard weapons.indices.contains(index) else { return }
        weapons[index] = weapon
    }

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
            loseMuleKickWeaponIfNeeded()
            return true
        }
        return false
    }

    private mutating func performSoloQuickRevive() {
        quickRevivesRemaining -= 1
        health = maximumHealth
        isDowned = false
        temporaryReviveWeaponTimeRemaining = 10
        let temporary = WeaponRuntimeState(
            displayName: "Temporary Dual Explosive Sidearms",
            baseReloadDuration: 1.2,
            baseFireInterval: 0.12,
            baseHipSpreadRadians: 0.08,
            baseIdleSwayRadians: 0,
            isTemporaryReviveWeapon: true
        )
        if let index = weapons.firstIndex(where: { $0.isTemporaryReviveWeapon }) {
            weapons[index] = temporary
        } else if weapons.count < maximumWeaponSlots {
            weapons.append(temporary)
        } else if !weapons.isEmpty {
            weapons[0] = temporary
        }
    }

    public mutating func tick(_ deltaTime: TimeInterval) {
        guard deltaTime > 0 else { return }
        if temporaryReviveWeaponTimeRemaining > 0 {
            temporaryReviveWeaponTimeRemaining = max(0, temporaryReviveWeaponTimeRemaining - deltaTime)
            if temporaryReviveWeaponTimeRemaining == 0 {
                weapons.removeAll(where: { $0.isTemporaryReviveWeapon })
            }
        }
    }

    public mutating func completeCooperativeRevive(restoredHealth: Float = 100) {
        guard matchMode == .cooperative, isDowned else { return }
        isDowned = false
        health = min(maximumHealth, max(1, restoredHealth))
    }

    public func weaponReloadDuration(at index: Int) -> TimeInterval? {
        guard weapons.indices.contains(index) else { return nil }
        return weapons[index].reloadDuration(hasSpeedCola: ownedPerks.contains(.speedCola))
    }

    public func weaponFireInterval(at index: Int) -> TimeInterval? {
        guard weapons.indices.contains(index) else { return nil }
        return weapons[index].fireInterval(hasDoubleTap: ownedPerks.contains(.doubleTapRootBeer))
    }

    public func weaponHipSpread(at index: Int) -> Float? {
        guard weapons.indices.contains(index) else { return nil }
        return weapons[index].hipSpread(hasDeadshot: ownedPerks.contains(.deadshotDaiquiri))
    }

    public func weaponIdleSway(at index: Int) -> Float? {
        guard weapons.indices.contains(index) else { return nil }
        return weapons[index].idleSway(hasDeadshot: ownedPerks.contains(.deadshotDaiquiri))
    }

    public func phdDiveExplosion(at position: SIMD3<Float>, heightAboveGround: Float,
                                 minimumDiveHeight: Float = 2.5,
                                 radius: Float = 6,
                                 damage: Float = 500) -> PhDExplosion? {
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
        temporaryReviveWeaponTimeRemaining = 0
        weapons.removeAll(where: { $0.isTemporaryReviveWeapon })
    }

    private mutating func loseMuleKickWeaponIfNeeded() {
        guard weapons.count > weaponSlotLimit else { return }
        weapons.removeLast()
    }
}
