import Foundation
import simd

public struct WallBuyDefinition: Sendable {
    public let id: String
    public let weaponID: WeaponID
    public let weaponPrice: Int
    public let normalAmmoPrice: Int

    public init(id: String, weaponID: WeaponID, weaponPrice: Int, normalAmmoPrice: Int) {
        self.id = id
        self.weaponID = weaponID
        self.weaponPrice = max(0, weaponPrice)
        self.normalAmmoPrice = max(0, normalAmmoPrice)
    }

    public var upgradedAmmoPrice: Int { 4_500 }
}

public enum WallBuyResult: Equatable {
    case purchasedWeapon(WeaponID)
    case purchasedAmmo(WeaponID)
    case insufficientPoints(required: Int, available: Int)
    case inventoryFull
    case weaponNotOwned
    case noAmmoNeeded
}

public enum WallBuyCatalog {
    public static let all: [WallBuyDefinition] = [
        .init(id: "wall_mp40", weaponID: .mp40, weaponPrice: 1_300, normalAmmoPrice: 650),
        .init(id: "wall_commando", weaponID: .commando, weaponPrice: 1_200, normalAmmoPrice: 600)
    ]
}

public enum PackAPunchResult: Equatable {
    case upgraded(from: WeaponID, to: WeaponID)
    case insufficientPoints(required: Int, available: Int)
    case noWeaponEquipped
    case alreadyUpgraded
}

public enum MysteryBoxPhase: Equatable {
    case closed
    case rolling(remaining: Float)
    case weaponReady(weapon: WeaponID, remaining: Float)
    case teddyBear
}

public enum MysteryBoxResult: Equatable {
    case started
    case insufficientPoints(required: Int, available: Int)
    case busy
    case weaponCollected(WeaponID)
    case inventoryFull
    case boxRelocated
    case nothingToCollect
}

public final class MysteryBoxAndWallBuys {
    public private(set) var boxPosition: SIMD3<Float>
    public private(set) var phase: MysteryBoxPhase = .closed

    public let boxPrice: Int
    public let spinDuration: Float
    public let pickupDuration: Float
    public let teddyBearProbability: Double

    private let weaponPool: [WeaponID]
    private let relocationPoints: [SIMD3<Float>]
    private let randomUnit: () -> Double
    private var selectedWeapon: WeaponID?
    private var relocationIndex = 0

    public init(boxPosition: SIMD3<Float>,
                relocationPoints: [SIMD3<Float>] = [],
                weaponPool: [WeaponID] = [.mp40, .commando, .rayGun, .thunderGun],
                boxPrice: Int = 950,
                spinDuration: Float = 4,
                pickupDuration: Float = 10,
                teddyBearProbability: Double = 0.10,
                randomUnit: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        self.boxPosition = boxPosition
        self.relocationPoints = relocationPoints
        self.weaponPool = weaponPool.filter { WeaponDatabase.all[$0] != nil }
        self.boxPrice = max(0, boxPrice)
        self.spinDuration = max(0.1, spinDuration)
        self.pickupDuration = max(0.1, pickupDuration)
        self.teddyBearProbability = min(1, max(0, teddyBearProbability))
        self.randomUnit = randomUnit
    }

    @discardableResult
    public func purchaseWallWeapon(_ wallBuy: WallBuyDefinition,
                                   player: inout PlayerPerkState,
                                   weapons: WeaponController,
                                   replacingActive: Bool = false) -> WallBuyResult {
        guard player.points >= wallBuy.weaponPrice else {
            return .insufficientPoints(required: wallBuy.weaponPrice, available: player.points)
        }
        guard weapons.inventory.count < weapons.weaponSlots || replacingActive else {
            return .inventoryFull
        }
        guard player.spendPoints(wallBuy.weaponPrice) else {
            return .insufficientPoints(required: wallBuy.weaponPrice, available: player.points)
        }
        guard weapons.equip(wallBuy.weaponID, replacingActive: replacingActive) else {
            player.awardPoints(wallBuy.weaponPrice)
            return .inventoryFull
        }
        return .purchasedWeapon(wallBuy.weaponID)
    }

    @discardableResult
    public func purchaseWallAmmo(_ wallBuy: WallBuyDefinition,
                                 player: inout PlayerPerkState,
                                 weapons: WeaponController) -> WallBuyResult {
        guard let owned = weapons.inventory.first(where: {
            WeaponDatabase.baseVariant(for: $0.weaponID) == wallBuy.weaponID
        }) else { return .weaponNotOwned }

        let price = owned.definition.isPackAPunched ? wallBuy.upgradedAmmoPrice : wallBuy.normalAmmoPrice
        guard owned.reserveAmmo < owned.definition.reserveAmmo * 2 else { return .noAmmoNeeded }
        guard player.points >= price else {
            return .insufficientPoints(required: price, available: player.points)
        }
        guard player.spendPoints(price) else {
            return .insufficientPoints(required: price, available: player.points)
        }
        _ = weapons.addReserveAmmo(to: owned.weaponID)
        return .purchasedAmmo(owned.weaponID)
    }

    @discardableResult
    public func usePackAPunch(player: inout PlayerPerkState,
                              weapons: WeaponController,
                              price: Int = 5_000) -> PackAPunchResult {
        guard let current = weapons.currentWeapon else { return .noWeaponEquipped }
        let oldID = current.weaponID
        let upgradedID = WeaponDatabase.packedVariant(for: oldID)
        guard upgradedID != oldID else { return .alreadyUpgraded }
        let cost = max(0, price)
        guard player.points >= cost else {
            return .insufficientPoints(required: cost, available: player.points)
        }
        guard player.spendPoints(cost) else {
            return .insufficientPoints(required: cost, available: player.points)
        }
        guard weapons.applyPackAPunchToActive() else {
            player.awardPoints(cost)
            return .alreadyUpgraded
        }
        return .upgraded(from: oldID, to: upgradedID)
    }

    @discardableResult
    public func openBox(player: inout PlayerPerkState) -> MysteryBoxResult {
        guard phase == .closed else { return .busy }
        guard player.points >= boxPrice else {
            return .insufficientPoints(required: boxPrice, available: player.points)
        }
        guard player.spendPoints(boxPrice) else {
            return .insufficientPoints(required: boxPrice, available: player.points)
        }
        guard !weaponPool.isEmpty else {
            player.awardPoints(boxPrice)
            return .busy
        }
        selectedWeapon = weaponPool[Int(randomUnit() * Double(weaponPool.count)) % weaponPool.count]
        phase = .rolling(remaining: spinDuration)
        return .started
    }

    public func tick(deltaTime: Float) {
        let dt = max(0, deltaTime)
        switch phase {
        case .rolling(let remaining):
            let next = remaining - dt
            if next > 0 {
                phase = .rolling(remaining: next)
            } else if randomUnit() < teddyBearProbability {
                selectedWeapon = nil
                phase = .teddyBear
                relocateBox()
            } else if let weapon = selectedWeapon {
                phase = .weaponReady(weapon: weapon, remaining: pickupDuration)
            } else {
                phase = .closed
            }
        case .weaponReady(let weapon, let remaining):
            let next = remaining - dt
            phase = next > 0 ? .weaponReady(weapon: weapon, remaining: next) : .closed
            if next <= 0 { selectedWeapon = nil }
        case .closed, .teddyBear:
            break
        }
    }

    @discardableResult
    public func collectWeapon(using controller: WeaponController,
                              replacingActive: Bool = false) -> MysteryBoxResult {
        guard case .weaponReady(let weapon, _) = phase else { return .nothingToCollect }
        guard controller.equip(weapon, replacingActive: replacingActive) else {
            return .inventoryFull
        }
        selectedWeapon = nil
        phase = .closed
        return .weaponCollected(weapon)
    }

    public func acknowledgeTeddyBear() {
        if phase == .teddyBear { phase = .closed }
    }

    private func relocateBox() {
        guard !relocationPoints.isEmpty else { return }
        relocationIndex = (relocationIndex + 1) % relocationPoints.count
        boxPosition = relocationPoints[relocationIndex]
    }
}
