import Foundation

/// One original mesh placed in world space before batching.
public struct MeshInstance: Sendable {
    public let geometry: MeshGeometry
    public let position: Vector3
    public let scale: Vector3

    public init(
        geometry: MeshGeometry,
        position: Vector3 = .zero,
        scale: Vector3 = Vector3(x: 1, y: 1, z: 1)
    ) {
        self.geometry = geometry
        self.position = position
        self.scale = scale
    }
}

/// Combines many small meshes into indexed batches to reduce renderer draw calls.
/// Each output stays within UInt16 index capacity for compact mobile GPU buffers.
public enum MeshBatchBuilder {
    public static let maximumUInt16Vertices = Int(UInt16.max) + 1

    public static func build(
        instances: [MeshInstance],
        maximumVerticesPerBatch: Int = maximumUInt16Vertices
    ) -> [MeshGeometry] {
        let limit = min(max(maximumVerticesPerBatch, 3), maximumUInt16Vertices)
        var batches: [MeshGeometry] = []
        var vertices: [MeshVertex] = []
        var indices: [UInt16] = []
        var remap: [ObjectIdentifier: [Int: UInt16]] = [:]

        func finishBatch() {
            guard !indices.isEmpty else { return }
            batches.append(MeshGeometry(vertices: vertices, indices: indices))
            vertices.removeAll(keepingCapacity: true)
            indices.removeAll(keepingCapacity: true)
            remap.removeAll(keepingCapacity: true)
        }

        for instance in instances {
            let mesh = instance.geometry
            guard mesh.indices.count >= 3 else { continue }
            let transformed = mesh.vertices.map { vertex in
                MeshVertex(
                    position: Vector3(
                        x: vertex.position.x * instance.scale.x + instance.position.x,
                        y: vertex.position.y * instance.scale.y + instance.position.y,
                        z: vertex.position.z * instance.scale.z + instance.position.z
                    ),
                    color: vertex.color
                )
            }

            // A per-instance remap avoids duplicating shared triangle vertices.
            let instanceToken = ObjectIdentifier(MeshInstanceBox())
            var localMap: [Int: UInt16] = [:]
            _ = instanceToken

            for triangleStart in stride(from: 0, through: mesh.indices.count - 3, by: 3) {
                let sourceIndices = [
                    Int(mesh.indices[triangleStart]),
                    Int(mesh.indices[triangleStart + 1]),
                    Int(mesh.indices[triangleStart + 2])
                ]
                let missing = sourceIndices.reduce(into: Set<Int>()) { result, index in
                    if localMap[index] == nil { result.insert(index) }
                }

                if vertices.count + missing.count > limit {
                    finishBatch()
                    localMap.removeAll(keepingCapacity: true)
                }

                for sourceIndex in sourceIndices where localMap[sourceIndex] == nil {
                    let next = UInt16(vertices.count)
                    vertices.append(transformed[sourceIndex])
                    localMap[sourceIndex] = next
                }

                for sourceIndex in sourceIndices {
                    if let mapped = localMap[sourceIndex] {
                        indices.append(mapped)
                    }
                }
            }
        }

        finishBatch()
        return batches
    }
}

// Unique identity helper is intentionally private to this batching implementation.
private final class MeshInstanceBox {}
