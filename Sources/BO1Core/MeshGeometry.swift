import Foundation

/// A small, platform-independent mesh format for native renderer experiments.
public struct MeshVertex: Equatable, Sendable {
    public var position: Vector3
    public var color: Vector3

    public init(position: Vector3, color: Vector3) {
        self.position = position
        self.color = color
    }
}

/// Indexed triangle mesh. Indices are UInt16 to keep early GPU buffers compact.
public struct MeshGeometry: Equatable, Sendable {
    public let vertices: [MeshVertex]
    public let indices: [UInt16]

    public init(vertices: [MeshVertex], indices: [UInt16]) {
        precondition(indices.allSatisfy { Int($0) < vertices.count },
                     "Mesh index references a missing vertex")
        self.vertices = vertices
        self.indices = indices
    }

    public var triangleCount: Int { indices.count / 3 }
}

/// Original primitive geometry used to validate the 3D pipeline.
/// This is a generic cube, not game-derived content.
public enum PrimitiveMeshes {
    public static let unitCube: MeshGeometry = {
        let positions: [Vector3] = [
            Vector3(x: -0.5, y: -0.5, z: -0.5),
            Vector3(x:  0.5, y: -0.5, z: -0.5),
            Vector3(x:  0.5, y:  0.5, z: -0.5),
            Vector3(x: -0.5, y:  0.5, z: -0.5),
            Vector3(x: -0.5, y: -0.5, z:  0.5),
            Vector3(x:  0.5, y: -0.5, z:  0.5),
            Vector3(x:  0.5, y:  0.5, z:  0.5),
            Vector3(x: -0.5, y:  0.5, z:  0.5)
        ]

        let indices: [UInt16] = [
            0, 2, 1, 0, 3, 2,
            4, 5, 6, 4, 6, 7,
            0, 1, 5, 0, 5, 4,
            3, 7, 6, 3, 6, 2,
            1, 2, 6, 1, 6, 5,
            0, 4, 7, 0, 7, 3
        ]

        let palette: [Vector3] = [
            Vector3(x: 0.95, y: 0.30, z: 0.20),
            Vector3(x: 0.20, y: 0.75, z: 0.35),
            Vector3(x: 0.20, y: 0.50, z: 0.95),
            Vector3(x: 0.95, y: 0.75, z: 0.20),
            Vector3(x: 0.70, y: 0.30, z: 0.90),
            Vector3(x: 0.20, y: 0.80, z: 0.80),
            Vector3(x: 0.90, y: 0.45, z: 0.65),
            Vector3(x: 0.75, y: 0.75, z: 0.75)
        ]

        let vertices = positions.enumerated().map { index, position in
            MeshVertex(position: position, color: palette[index])
        }
        return MeshGeometry(vertices: vertices, indices: indices)
    }()
}
