import Foundation

/// Follows a caller-supplied waypoint path in the XZ plane.
public struct WaypointNavigator: Equatable, Sendable {
    public private(set) var waypoints: [Vector3]
    public private(set) var currentWaypointIndex = 0
    public let movementSpeed: Float
    public let arrivalRadius: Float

    public init(
        waypoints: [Vector3],
        movementSpeed: Float = 1.5,
        arrivalRadius: Float = 0.15
    ) {
        self.waypoints = waypoints
        self.movementSpeed = movementSpeed.isFinite ? max(0, movementSpeed) : 0
        self.arrivalRadius = arrivalRadius.isFinite ? min(max(arrivalRadius, 0.01), 2) : 0.15
    }

    public var isComplete: Bool {
        currentWaypointIndex >= waypoints.count
    }

    /// Moves toward the current waypoint and returns the updated position.
    public mutating func update(position: Vector3, deltaTime: TimeInterval) -> Vector3 {
        guard !isComplete, deltaTime.isFinite, deltaTime > 0, movementSpeed > 0 else {
            return position
        }

        var result = position
        var remainingDistance = movementSpeed * Float(min(deltaTime, 0.25))

        while !isComplete {
            let waypoint = waypoints[currentWaypointIndex]
            let offset = Vector3(x: waypoint.x - result.x, y: 0, z: waypoint.z - result.z)
            let distance = offset.length

            if distance <= arrivalRadius {
                result.x = waypoint.x
                result.z = waypoint.z
                currentWaypointIndex += 1
                continue
            }

            guard remainingDistance > 0 else { break }
            let travel = min(remainingDistance, distance)
            let direction = offset / distance
            result.x += direction.x * travel
            result.z += direction.z * travel
            remainingDistance -= travel

            if travel < distance { break }
            currentWaypointIndex += 1
        }

        return result
    }
}
