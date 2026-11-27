import Foundation

/// Row-major 4x4 matrix used by the platform-independent engine core.
public struct Matrix4x4: Equatable, Sendable {
    private var elements: [Float]

    public init(_ elements: [Float]) {
        precondition(elements.count == 16, "A 4x4 matrix needs 16 values")
        self.elements = elements
    }

    public subscript(row: Int, column: Int) -> Float {
        get { elements[row * 4 + column] }
        set { elements[row * 4 + column] = newValue }
    }

    public static let identity = Matrix4x4([
        1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1
    ])

    public static func * (lhs: Matrix4x4, rhs: Matrix4x4) -> Matrix4x4 {
        var result = Matrix4x4(Array(repeating: 0, count: 16))
        for row in 0..<4 {
            for column in 0..<4 {
                var value: Float = 0
                for index in 0..<4 {
                    value += lhs[row, index] * rhs[index, column]
                }
                result[row, column] = value
            }
        }
        return result
    }

    /// Right-handed perspective projection with Metal's 0...1 depth range.
    public static func perspective(
        verticalFieldOfView: Float,
        aspectRatio: Float,
        near: Float,
        far: Float
    ) -> Matrix4x4 {
        let safeFOV = min(max(verticalFieldOfView, 0.05), .pi - 0.05)
        let safeAspect = max(aspectRatio, 0.0001)
        let safeNear = max(near, 0.001)
        let safeFar = max(far, safeNear + 0.001)
        let yScale = 1 / tan(safeFOV * 0.5)
        let xScale = yScale / safeAspect

        return Matrix4x4([
            xScale, 0, 0, 0,
            0, yScale, 0, 0,
            0, 0, safeFar / (safeNear - safeFar),
            (safeFar * safeNear) / (safeNear - safeFar),
            0, 0, -1, 0
        ])
    }

    public static func lookAt(eye: Vector3, target: Vector3, up: Vector3) -> Matrix4x4 {
        let forward = (target - eye).normalized()
        let right = forward.cross(up).normalized()
        let correctedUp = right.cross(forward).normalized()

        return Matrix4x4([
            right.x, right.y, right.z, -right.dot(eye),
            correctedUp.x, correctedUp.y, correctedUp.z, -correctedUp.dot(eye),
            -forward.x, -forward.y, -forward.z, forward.dot(eye),
            0, 0, 0, 1
        ])
    }
}
