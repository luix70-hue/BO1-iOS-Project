import Foundation

/// Axis-aligned obstacle bounds used by the prototype's simple player collision.
public struct CollisionBox: Equatable, Sendable {
    public let minimum: Vector3
    public let maximum: Vector3

    public init(minimum: Vector3, maximum: Vector3) {
        self.minimum = Vector3(
            x: min(minimum.x, maximum.x),
            y: min(minimum.y, maximum.y),
            z: min(minimum.z, maximum.z)
        )
        self.maximum = Vector3(
            x: max(minimum.x, maximum.x),
            y: max(minimum.y, maximum.y),
            z: max(minimum.z, maximum.z)
        )
    }

    public func contains(horizontal position: Vector3, radius: Float) -> Bool {
        let r = max(radius, 0)
        return position.x + r > minimum.x &&
            position.x - r < maximum.x &&
            position.z + r > minimum.z &&
            position.z - r < maximum.z
    }
}

/// Static collision geometry. Movement is resolved on X then Z to allow wall sliding.
public struct CollisionWorld: Equatable, Sendable {
    public var obstacles: [CollisionBox]

    public init(obstacles: [CollisionBox] = []) {
        self.obstacles = obstacles
    }

    public func resolve(
        from start: Vector3,
        proposed: Vector3,
        radius: Float
    ) -> Vector3 {
        let xCandidate = Vector3(x: proposed.x, y: start.y, z: start.z)
        let resolvedX = obstacles.contains { $0.contains(horizontal: xCandidate, radius: radius) }
            ? start.x : proposed.x

        let zCandidate = Vector3(x: resolvedX, y: start.y, z: proposed.z)
        let resolvedZ = obstacles.contains { $0.contains(horizontal: zCandidate, radius: radius) }
            ? start.z : proposed.z

        return Vector3(x: resolvedX, y: start.y, z: resolvedZ)
    }

    public static let empty = CollisionWorld()
}
