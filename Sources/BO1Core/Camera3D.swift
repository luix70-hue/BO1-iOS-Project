import Foundation

/// Generic first-person camera state for the native rendering prototype.
public struct Camera3D: Equatable, Sendable {
    public var position: Vector3
    public var yawRadians: Float
    public var pitchRadians: Float
    public var verticalFieldOfView: Float
    public var nearPlane: Float
    public var farPlane: Float

    public init(
        position: Vector3 = .zero,
        yawRadians: Float = 0,
        pitchRadians: Float = 0,
        verticalFieldOfView: Float = .pi / 3,
        nearPlane: Float = 0.1,
        farPlane: Float = 500
    ) {
        self.position = position
        self.yawRadians = yawRadians
        self.pitchRadians = min(max(pitchRadians, -1.55), 1.55)
        self.verticalFieldOfView = min(max(verticalFieldOfView, 0.1), 2.8)
        self.nearPlane = max(nearPlane, 0.001)
        self.farPlane = max(farPlane, self.nearPlane + 0.01)
    }

    public var forward: Vector3 {
        Vector3(
            x: sin(yawRadians) * cos(pitchRadians),
            y: sin(pitchRadians),
            z: -cos(yawRadians) * cos(pitchRadians)
        ).normalized()
    }

    public var viewMatrix: Matrix4x4 {
        Matrix4x4.lookAt(
            eye: position,
            target: position + forward,
            up: Vector3(x: 0, y: 1, z: 0)
        )
    }

    public func projectionMatrix(aspectRatio: Float) -> Matrix4x4 {
        Matrix4x4.perspective(
            verticalFieldOfView: verticalFieldOfView,
            aspectRatio: aspectRatio,
            near: nearPlane,
            far: farPlane
        )
    }

    public func viewProjectionMatrix(aspectRatio: Float) -> Matrix4x4 {
        projectionMatrix(aspectRatio: aspectRatio) * viewMatrix
    }
}
