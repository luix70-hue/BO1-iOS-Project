import Foundation
import simd

public enum WeaponID: String, CaseIterable, Hashable, Codable, Sendable {
    case m1911, mustangAndSally, mp40, afterburner, commando, predator
    case rayGun, portersX2RayGun, thunderGun, zeusCannon
}

public enum WeaponFireMode: Sendable { case semiAutomatic, automatic }
public enum WeaponDamageType: Sendable { case bullet, explosive, energy, shockwave }

public struct WeaponDefinition: Sendable {
    public let id: WeaponID
    public let displayName: String
    public let baseDamage: Float
    public let headshotMultiplier: Float
    public let roundsPerMinute: Float
    public let magazineSize: Int
    public let reserveAmmo: Int
    public let reloadDuration: Float
    public let recoil: SIMD2<Float>
    public let fireMode: WeaponFireMode
    public let damageType: WeaponDamageType
    public let wallBuyPrice: Int?
    public let isPackAPunched: Bool
    public let pelletsOrProjectiles: Int
    public let explosionRadius: Float

    public var secondsPerShot: Float { 60 / max(1, roundsPerMinute) }
    public var headshotDamage: Float { baseDamage * headshotMultiplier }
}

public enum WeaponDatabase {
    public static let all: [WeaponID: WeaponDefinition] = [
        .m1911: .init(id: .m1911, displayName: "M1911", baseDamage: 20, headshotMultiplier: 4,
            roundsPerMinute: 400, magazineSize: 8, reserveAmmo: 32, reloadDuration: 1.8,
            recoil: SIMD2(0.8, 0.55), fireMode: .semiAutomatic, damageType: .bullet,
            wallBuyPrice: nil, isPackAPunched: false, pelletsOrProjectiles: 1, explosionRadius: 0),
        .mustangAndSally: .init(id: .mustangAndSally, displayName: "Mustang & Sally", baseDamage: 150,
            headshotMultiplier: 1, roundsPerMinute: 240, magazineSize: 8, reserveAmmo: 80,
            reloadDuration: 2.4, recoil: SIMD2(1.2, 0.8), fireMode: .semiAutomatic,
            damageType: .explosive, wallBuyPrice: nil, isPackAPunched: true,
            pelletsOrProjectiles: 2, explosionRadius: 5.0),
        .mp40: .init(id: .mp40, displayName: "MP40", baseDamage: 30, headshotMultiplier: 4,
            roundsPerMinute: 600, magazineSize: 32, reserveAmmo: 192, reloadDuration: 2.6,
            recoil: SIMD2(0.42, 0.22), fireMode: .automatic, damageType: .bullet,
            wallBuyPrice: 1300, isPackAPunched: false, pelletsOrProjectiles: 1, explosionRadius: 0),
        .afterburner: .init(id: .afterburner, displayName: "The Afterburner", baseDamage: 40,
            headshotMultiplier: 4, roundsPerMinute: 750, magazineSize: 64, reserveAmmo: 320,
            reloadDuration: 2.8, recoil: SIMD2(0.35, 0.18), fireMode: .automatic,
            damageType: .bullet, wallBuyPrice: nil, isPackAPunched: true,
            pelletsOrProjectiles: 1, explosionRadius: 0),
        .commando: .init(id: .commando, displayName: "Commando", baseDamage: 40, headshotMultiplier: 4,
            roundsPerMinute: 750, magazineSize: 30, reserveAmmo: 240, reloadDuration: 2.4,
            recoil: SIMD2(0.32, 0.2), fireMode: .automatic, damageType: .bullet,
            wallBuyPrice: 1200, isPackAPunched: false, pelletsOrProjectiles: 1, explosionRadius: 0),
        .predator: .init(id: .predator, displayName: "Predator", baseDamage: 50, headshotMultiplier: 4,
            roundsPerMinute: 800, magazineSize: 40, reserveAmmo: 320, reloadDuration: 2.5,
            recoil: SIMD2(0.28, 0.17), fireMode: .automatic, damageType: .bullet,
            wallBuyPrice: nil, isPackAPunched: true, pelletsOrProjectiles: 1, explosionRadius: 0),
        .rayGun: .init(id: .rayGun, displayName: "Ray Gun", baseDamage: 100, headshotMultiplier: 1,
            roundsPerMinute: 180, magazineSize: 20, reserveAmmo: 160, reloadDuration: 3.0,
            recoil: SIMD2(0.75, 0.42), fireMode: .semiAutomatic, damageType: .energy,
            wallBuyPrice: nil, isPackAPunched: false, pelletsOrProjectiles: 1, explosionRadius: 3.5),
        .portersX2RayGun: .init(id: .portersX2RayGun, displayName: "Porter's X2 Ray Gun",
            baseDamage: 150, headshotMultiplier: 1, roundsPerMinute: 180, magazineSize: 40,
            reserveAmmo: 200, reloadDuration: 3.2, recoil: SIMD2(0.7, 0.4),
            fireMode: .semiAutomatic, damageType: .energy, wallBuyPrice: nil,
            isPackAPunched: true, pelletsOrProjectiles: 1, explosionRadius: 5.0),
        .thunderGun: .init(id: .thunderGun, displayName: "Thundergun", baseDamage: 200,
            headshotMultiplier: 1, roundsPerMinute: 60, magazineSize: 2, reserveAmmo: 12,
            reloadDuration: 2.8, recoil: SIMD2(1.5, 0.95), fireMode: .semiAutomatic,
            damageType: .shockwave, wallBuyPrice: nil, isPackAPunched: false,
            pelletsOrProjectiles: 1, explosionRadius: 9.0),
        .zeusCannon: .init(id: .zeusCannon, displayName: "Zeus Cannon", baseDamage: 300,
            headshotMultiplier: 1, roundsPerMinute: 60, magazineSize: 4, reserveAmmo: 24,
            reloadDuration: 3.0, recoil: SIMD2(1.7, 1.0), fireMode: .semiAutomatic,
            damageType: .shockwave, wallBuyPrice: nil, isPackAPunched: true,
            pelletsOrProjectiles: 1, explosionRadius: 13.0)
    ]

    public static func definition(for id: WeaponID) -> WeaponDefinition? { all[id] }

    public static func packedVariant(for id: WeaponID) -> WeaponID {
        switch id {
        case .m1911, .mustangAndSally: return .mustangAndSally
        case .mp40, .afterburner: return .afterburner
        case .commando, .predator: return .predator
        case .rayGun, .portersX2RayGun: return .portersX2RayGun
        case .thunderGun, .zeusCannon: return .zeusCannon
        }
    }

    public static func baseVariant(for id: WeaponID) -> WeaponID {
        switch id {
        case .mustangAndSally: return .m1911
        case .afterburner: return .mp40
        case .predator: return .commando
        case .portersX2RayGun: return .rayGun
        case .zeusCannon: return .thunderGun
        default: return id
        }
    }

    public static var wallBuyWeapons: [WeaponDefinition] {
        all.values.filter { $0.wallBuyPrice != nil }.sorted { $0.displayName < $1.displayName }
    }
}
