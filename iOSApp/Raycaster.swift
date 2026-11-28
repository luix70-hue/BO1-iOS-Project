import Foundation
import simd

public struct Ray3D: Sendable {
    public let origin: SIMD3<Float>
    public let direction: SIMD3<Float>

    public init(origin: SIMD3<Float>, direction: SIMD3<Float>) {
        self.origin = origin
        self.direction = simd_normalize(direction)
    }
}

public struct AxisAlignedBox: Sendable {
    public let minimum: SIMD3<Float>
    public let maximum: SIMD3<Float>

    public init(minimum: SIMD3<Float>, maximum: SIMD3<Float>) {
        self.minimum = simd_min(minimum, maximum)
        self.maximum = simd_max(minimum, maximum)
    }
}

public struct SphereHitbox: Sendable {
    public let center: SIMD3<Float>
    public let radius: Float

    public init(center: SIMD3<Float>, radius: Float) {
        self.center = center
        self.radius = max(0.001, radius)
    }
}

public struct ZombieRaycastTarget: Sendable {
    public let id: UUID
    public let head: SphereHitbox
    public let body: AxisAlignedBox
    public let isActive: Bool

    public init(id: UUID, head: SphereHitbox, body: AxisAlignedBox, isActive: Bool = true) {
        self.id = id
        self.head = head
        self.body = body
        self.isActive = isActive
    }
}

public struct RaycastWall: Sendable {
    public let id: UUID
    public let bounds: AxisAlignedBox
    public init(id: UUID = UUID(), bounds: AxisAlignedBox) {
        self.id = id
        self.bounds = bounds
    }
}

public enum RaycastHitKind: Sendable { case head, body, wall }

public struct RaycastHit: Sendable {
    public let kind: RaycastHitKind
    public let point: SIMD3<Float>
    public let normal: SIMD3<Float>
    public let distance: Float
    public let zombieID: UUID?
}

public protocol ZombieDamageReceiving: AnyObject {
    func receiveWeaponDamage(_ amount: Float, hitRegion: RaycastHitKind,
                             at point: SIMD3<Float>, direction: SIMD3<Float>)
}

public enum Raycaster {
    public static func cast(cameraPos: SIMD3<Float>, cameraForward: SIMD3<Float>,
                            zombies: [ZombieRaycastTarget], walls: [RaycastWall],
                            maximumDistance: Float = 120) -> RaycastHit? {
        guard simd_length_squared(cameraForward) > 0.0001 else { return nil }
        let ray = Ray3D(origin: cameraPos, direction: cameraForward)
        var nearest: RaycastHit?

        func consider(_ hit: RaycastHit?) {
            guard let hit, hit.distance >= 0, hit.distance <= maximumDistance else { return }
            if nearest == nil || hit.distance < nearest!.distance { nearest = hit }
        }

        for zombie in zombies where zombie.isActive {
            if let result = intersect(ray: ray, sphere: zombie.head) {
                consider(RaycastHit(kind: .head, point: result.point, normal: result.normal,
                                    distance: result.distance, zombieID: zombie.id))
            }
            if let result = intersect(ray: ray, box: zombie.body) {
                consider(RaycastHit(kind: .body, point: result.point, normal: result.normal,
                                    distance: result.distance, zombieID: zombie.id))
            }
        }

        for wall in walls {
            if let result = intersect(ray: ray, box: wall.bounds) {
                consider(RaycastHit(kind: .wall, point: result.point, normal: result.normal,
                                    distance: result.distance, zombieID: nil))
            }
        }
        return nearest
    }

    public static func apply(_ hit: RaycastHit, baseDamage: Float, headshotMultiplier: Float,
                             direction: SIMD3<Float>, receiver: ZombieDamageReceiving) {
        guard hit.kind != .wall else { return }
        let damage = hit.kind == .head ? baseDamage * headshotMultiplier : baseDamage
        receiver.receiveWeaponDamage(damage, hitRegion: hit.kind, at: hit.point,
                                     direction: simd_normalize(direction))
    }

    public static func targetsWithinRadius(center: SIMD3<Float>, radius: Float,
                                             zombies: [ZombieRaycastTarget]) -> [UUID] {
        let limit = max(0, radius)
        return zombies.filter { target in
            guard target.isActive else { return false }
            let bodyCenter = (target.body.minimum + target.body.maximum) * 0.5
            let nearestDistance = simd_distance(center, bodyCenter)
            return nearestDistance <= limit + simd_distance(target.body.maximum, target.body.minimum) * 0.5
                || simd_distance(center, target.head.center) <= limit + target.head.radius
        }.sorted {
            simd_distance(center, ($0.body.minimum + $0.body.maximum) * 0.5)
                < simd_distance(center, ($1.body.minimum + $1.body.maximum) * 0.5)
        }.map(\.id)
    }

    public static func targetsInShockwave(origin: SIMD3<Float>, direction: SIMD3<Float>,
                                          range: Float, halfAngleDegrees: Float,
                                          zombies: [ZombieRaycastTarget],
                                          walls: [RaycastWall] = []) -> [UUID] {
        guard simd_length_squared(direction) > 0.0001 else { return [] }
        let forward = simd_normalize(direction)
        let maxRange = max(0, range)
        let cosineLimit = cos(min(89, max(0, halfAngleDegrees)) * Float.pi / 180)
        return zombies.compactMap { target -> (UUID, Float)? in
            guard target.isActive else { return nil }
            let center = (target.body.minimum + target.body.maximum) * 0.5
            let offset = center - origin
            let distance = simd_length(offset)
            guard distance > 0.001, distance <= maxRange else { return nil }
            let directionToTarget = offset / distance
            guard simd_dot(forward, directionToTarget) >= cosineLimit else { return nil }
            if !walls.isEmpty {
                guard let obstructionTest = cast(cameraPos: origin, cameraForward: directionToTarget,
                                                 zombies: [target], walls: walls,
                                                 maximumDistance: distance + 0.5),
                      obstructionTest.zombieID == target.id else { return nil }
            }
            return (target.id, distance)
        }.sorted { $0.1 < $1.1 }.map(\.0)
    }

    private static func intersect(ray: Ray3D, sphere: SphereHitbox)
        -> (distance: Float, point: SIMD3<Float>, normal: SIMD3<Float>)? {
        let offset = ray.origin - sphere.center
        let b = simd_dot(offset, ray.direction)
        let c = simd_dot(offset, offset) - sphere.radius * sphere.radius
        let discriminant = b * b - c
        guard discriminant >= 0 else { return nil }
        let root = sqrt(discriminant)
        let near = -b - root
        let far = -b + root
        let distance = near >= 0 ? near : far
        guard distance >= 0 else { return nil }
        let point = ray.origin + ray.direction * distance
        let normal = simd_normalize(point - sphere.center)
        return (distance, point, normal)
    }

    private static func intersect(ray: Ray3D, box: AxisAlignedBox)
        -> (distance: Float, point: SIMD3<Float>, normal: SIMD3<Float>)? {
        var near: Float = 0
        var far = Float.greatestFiniteMagnitude
        var nearNormal = SIMD3<Float>(repeating: 0)

        for axis in 0..<3 {
            let origin = ray.origin[axis]
            let direction = ray.direction[axis]
            let minimum = box.minimum[axis]
            let maximum = box.maximum[axis]

            if abs(direction) < 0.000001 {
                if origin < minimum || origin > maximum { return nil }
                continue
            }

            var t1 = (minimum - origin) / direction
            var t2 = (maximum - origin) / direction
            var normal = SIMD3<Float>(repeating: 0)
            normal[axis] = direction > 0 ? -1 : 1
            if t1 > t2 { swap(&t1, &t2) }
            if t1 > near {
                near = t1
                nearNormal = normal
            }
            far = min(far, t2)
            if near > far { return nil }
        }

        let distance = near >= 0 ? near : far
        guard distance >= 0, distance.isFinite else { return nil }
        let point = ray.origin + ray.direction * distance
        return (distance, point, nearNormal)
    }
}
