import Foundation

/// Normalized input values from touch controls or a controller.
public struct PlayerInput: Equatable, Sendable {
    public var moveForward: Float
    public var moveRight: Float
    public var lookDeltaX: Float
    public var lookDeltaY: Float

    public init(
        moveForward: Float = 0,
        moveRight: Float = 0,
        lookDeltaX: Float = 0,
        lookDeltaY: Float = 0
    ) {
        self.moveForward = min(max(moveForward, -1), 1)
        self.moveRight = min(max(moveRight, -1), 1)
        self.lookDeltaX = lookDeltaX.isFinite ? lookDeltaX : 0
        self.lookDeltaY = lookDeltaY.isFinite ? lookDeltaY : 0
    }

    public static let idle = PlayerInput()
}

/// First-person movement state. This is a generic prototype, not game-specific code.
public struct PlayerMotion: Equatable, Sendable {
    public private(set) var position: Vector3
    public private(set) var yawRadians: Float
    public private(set) var pitchRadians: Float

    public var movementSpeed: Float
    public var lookSensitivity: Float
    public var maximumPitchRadians: Float
    public var collisionRadius: Float
    public var collisionWorld: CollisionWorld

    public init(
        position: Vector3 = .zero,
        movementSpeed: Float = 3.0,
        lookSensitivity: Float = 0.0025,
        maximumPitchRadians: Float = 1.45,
        collisionRadius: Float = 0.25,
        collisionWorld: CollisionWorld = .empty
    ) {
        self.position = position
        self.yawRadians = 0
        self.pitchRadians = 0
        self.movementSpeed = max(movementSpeed, 0)
        self.lookSensitivity = max(lookSensitivity, 0)
        self.maximumPitchRadians = min(max(maximumPitchRadians, 0.1), 1.55)
        self.collisionRadius = max(collisionRadius, 0)
        self.collisionWorld = collisionWorld
    }

    public mutating func update(input: PlayerInput, deltaTime: TimeInterval) {
        guard deltaTime.isFinite, deltaTime > 0 else { return }
        let delta = Float(min(deltaTime, 0.25))

        yawRadians += input.lookDeltaX * lookSensitivity
        pitchRadians = min(
            max(pitchRadians - input.lookDeltaY * lookSensitivity, -maximumPitchRadians),
            maximumPitchRadians
        )

        let localMovement = Vector3(
            x: input.moveRight,
            y: 0,
            z: -input.moveForward
        ).normalized()

        let cosine = cos(yawRadians)
        let sine = sin(yawRadians)
        let worldMovement = Vector3(
            x: localMovement.x * cosine - localMovement.z * sine,
            y: 0,
            z: localMovement.x * sine + localMovement.z * cosine
        )

        let proposedPosition = position + worldMovement * (movementSpeed * delta)
        position = collisionWorld.resolve(
            from: position,
            proposed: proposedPosition,
            radius: collisionRadius
        )
    }
}
