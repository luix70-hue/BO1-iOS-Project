import Foundation
import simd

public struct WeaponInstance: Sendable {
    public fileprivate(set) var weaponID: WeaponID
    public fileprivate(set) var magazineAmmo: Int
    public fileprivate(set) var reserveAmmo: Int

    public init(weaponID: WeaponID) {
        self.weaponID = weaponID
        let definition = WeaponDatabase.all[weaponID]!
        self.magazineAmmo = definition.magazineSize
        self.reserveAmmo = definition.reserveAmmo
    }

    public var definition: WeaponDefinition { WeaponDatabase.all[weaponID]! }
    public var hasReserveAmmo: Bool { reserveAmmo > 0 }
}

public struct WeaponShot: Sendable {
    public let weaponID: WeaponID
    public let origin: SIMD3<Float>
    public let direction: SIMD3<Float>
    public let damage: Float
    public let damageType: WeaponDamageType
    public let explosionRadius: Float
    public let projectileCount: Int
    public let shockwaveRange: Float
    public let shockwaveHalfAngleDegrees: Float
}

public struct MeleeAttack: Sendable {
    public let origin: SIMD3<Float>
    public let direction: SIMD3<Float>
    public let range: Float
    public let damage: Float
}

public struct ViewmodelPose: Sendable {
    public let position: SIMD3<Float>
    public let rotation: SIMD3<Float>
    public let fieldOfView: Float
}

public final class WeaponController {
    public private(set) var inventory: [WeaponInstance] = []
    public private(set) var activeWeaponIndex = 0
    public private(set) var isReloading = false
    public private(set) var isAiming = false
    public private(set) var viewmodelPose = ViewmodelPose(
        position: SIMD3<Float>(0.28, -0.24, -0.55),
        rotation: .zero,
        fieldOfView: 75
    )

    public var onShot: ((WeaponShot) -> Void)?
    public var onMeleeAttack: ((MeleeAttack) -> Void)?
    public var onWeaponChanged: ((WeaponID) -> Void)?

    private var fireHeld = false
    private var shotCooldown: Float = 0
    private var reloadRemaining: Float = 0
    private var recoilOffset = SIMD2<Float>(repeating: 0)
    private var bobPhase: Float = 0
    private var speedColaOwned = false
    private var muleKickOwned = false
    private var movementAmount: Float = 0

    public init(startingWeapon: WeaponID = .m1911) {
        inventory = [WeaponInstance(weaponID: startingWeapon)]
    }

    public var currentWeapon: WeaponInstance? {
        guard inventory.indices.contains(activeWeaponIndex) else { return nil }
        return inventory[activeWeaponIndex]
    }

    public var weaponSlots: Int { muleKickOwned ? 3 : 2 }

    public func synchronizePerks(_ perks: PlayerPerkState) {
        speedColaOwned = perks.ownedPerks.contains(.speedCola)
        muleKickOwned = perks.ownedPerks.contains(.muleKick)
        let limit = weaponSlots
        if inventory.count > limit {
            inventory = Array(inventory.prefix(limit))
            activeWeaponIndex = min(activeWeaponIndex, max(0, inventory.count - 1))
        }
    }

    @discardableResult
    public func equip(_ weaponID: WeaponID, replacingActive: Bool = false) -> Bool {
        guard WeaponDatabase.all[weaponID] != nil else { return false }
        if let existing = inventory.firstIndex(where: { $0.weaponID == weaponID }) {
            activeWeaponIndex = existing
            onWeaponChanged?(weaponID)
            return true
        }
        if inventory.count < weaponSlots {
            inventory.append(WeaponInstance(weaponID: weaponID))
            activeWeaponIndex = inventory.count - 1
            onWeaponChanged?(weaponID)
            return true
        }
        guard replacingActive, !inventory.isEmpty else { return false }
        inventory[activeWeaponIndex] = WeaponInstance(weaponID: weaponID)
        onWeaponChanged?(weaponID)
        return true
    }

    public func applyPackAPunchToActive() -> Bool {
        guard inventory.indices.contains(activeWeaponIndex) else { return false }
        let old = inventory[activeWeaponIndex]
        let upgradedID = WeaponDatabase.packedVariant(for: old.weaponID)
        guard upgradedID != old.weaponID else { return false }
        inventory[activeWeaponIndex] = WeaponInstance(weaponID: upgradedID)
        onWeaponChanged?(upgradedID)
        return true
    }

    public func switchToNextWeapon() {
        guard inventory.count > 1 else { return }
        isReloading = false
        reloadRemaining = 0
        fireHeld = false
        activeWeaponIndex = (activeWeaponIndex + 1) % inventory.count
        if let id = currentWeapon?.weaponID { onWeaponChanged?(id) }
    }

    public func switchToWeapon(at index: Int) {
        guard inventory.indices.contains(index), index != activeWeaponIndex else { return }
        isReloading = false
        reloadRemaining = 0
        fireHeld = false
        activeWeaponIndex = index
        if let id = currentWeapon?.weaponID { onWeaponChanged?(id) }
    }

    public func pressFire(origin: SIMD3<Float>, direction: SIMD3<Float>) {
        fireHeld = true
        guard let definition = currentWeapon?.definition else { return }
        if definition.fireMode == .semiAutomatic {
            fireOnce(origin: origin, direction: direction)
        }
    }

    public func releaseFire() { fireHeld = false }

    public func beginReload() {
        guard !isReloading, inventory.indices.contains(activeWeaponIndex) else { return }
        let instance = inventory[activeWeaponIndex]
        guard instance.magazineAmmo < instance.definition.magazineSize, instance.reserveAmmo > 0 else { return }
        let duration = instance.definition.reloadDuration * (speedColaOwned ? 0.5 : 1.0)
        reloadRemaining = max(0.1, duration)
        isReloading = true
        fireHeld = false
    }

    public func setAiming(_ aiming: Bool) { isAiming = aiming }

    public func performKnifeAttack(origin: SIMD3<Float>, direction: SIMD3<Float>) {
        let normalized = simd_normalize(direction)
        guard simd_length_squared(normalized) > 0.0001 else { return }
        onMeleeAttack?(MeleeAttack(origin: origin, direction: normalized, range: 2.1, damage: 130))
    }

    public func update(deltaTime: Float, movement: SIMD2<Float>, cameraOrigin: SIMD3<Float>,
                       cameraForward: SIMD3<Float>) {
        let dt = min(max(deltaTime, 0), 0.1)
        shotCooldown = max(0, shotCooldown - dt)

        if isReloading {
            reloadRemaining -= dt
            if reloadRemaining <= 0 { finishReload() }
        } else if fireHeld, currentWeapon?.definition.fireMode == .automatic {
            fireOnce(origin: cameraOrigin, direction: cameraForward)
        }

        movementAmount = min(1, simd_length(movement))
        if movementAmount > 0.02 { bobPhase += dt * (7 + movementAmount * 5) }
        else { bobPhase *= max(0, 1 - dt * 8) }

        let adsPosition = SIMD3<Float>(0.02, -0.16, -0.38)
        let hipPosition = SIMD3<Float>(0.28, -0.24, -0.55)
        let bob = SIMD3<Float>(sin(bobPhase) * 0.012 * movementAmount,
                               abs(cos(bobPhase)) * 0.014 * movementAmount, 0)
        let recoilPosition = SIMD3<Float>(0, recoilOffset.y * 0.018, recoilOffset.x * 0.025)
        let targetPosition = (isAiming ? adsPosition : hipPosition) + bob + recoilPosition
        let targetFOV: Float = isAiming ? 55 : 75
        let alpha = 1 - exp(-dt * 12)
        let nextPosition = viewmodelPose.position + (targetPosition - viewmodelPose.position) * alpha
        let targetRotation = SIMD3<Float>(-recoilOffset.y * 0.025, 0, -recoilOffset.x * 0.02)
        let nextRotation = viewmodelPose.rotation + (targetRotation - viewmodelPose.rotation) * alpha
        let nextFOV = viewmodelPose.fieldOfView + (targetFOV - viewmodelPose.fieldOfView) * alpha
        recoilOffset *= exp(-dt * 9)
        viewmodelPose = ViewmodelPose(position: nextPosition, rotation: nextRotation, fieldOfView: nextFOV)
    }

    private func fireOnce(origin: SIMD3<Float>, direction: SIMD3<Float>) {
        guard shotCooldown <= 0, !isReloading, inventory.indices.contains(activeWeaponIndex) else { return }
        var instance = inventory[activeWeaponIndex]
        guard instance.magazineAmmo > 0 else {
            if instance.reserveAmmo > 0 { beginReload() }
            return
        }
        let normalized = simd_normalize(direction)
        guard simd_length_squared(normalized) > 0.0001 else { return }
        instance.magazineAmmo -= 1
        inventory[activeWeaponIndex] = instance
        let definition = instance.definition
        shotCooldown = definition.secondsPerShot
        recoilOffset += definition.recoil
        onShot?(WeaponShot(weaponID: definition.id, origin: origin, direction: normalized,
                           damage: definition.baseDamage, damageType: definition.damageType,
                           explosionRadius: definition.explosionRadius,
                           projectileCount: definition.pelletsOrProjectiles,
                           shockwaveRange: definition.damageType == .shockwave ? 22 : 0,
                           shockwaveHalfAngleDegrees: definition.damageType == .shockwave ? 38 : 0))
    }

    private func finishReload() {
        guard inventory.indices.contains(activeWeaponIndex) else {
            isReloading = false
            return
        }
        var instance = inventory[activeWeaponIndex]
        let needed = max(0, instance.definition.magazineSize - instance.magazineAmmo)
        let loaded = min(needed, instance.reserveAmmo)
        instance.magazineAmmo += loaded
        instance.reserveAmmo -= loaded
        inventory[activeWeaponIndex] = instance
        isReloading = false
        reloadRemaining = 0
    }

    @discardableResult
    public func addReserveAmmo(to weaponID: WeaponID, amount: Int? = nil) -> Bool {
        guard let index = inventory.firstIndex(where: { $0.weaponID == weaponID }) else { return false }
        let definition = inventory[index].definition
        let addition = max(0, amount ?? definition.reserveAmmo)
        var instance = inventory[index]
        instance.reserveAmmo += addition
        inventory[index] = instance
        return true
    }
}
