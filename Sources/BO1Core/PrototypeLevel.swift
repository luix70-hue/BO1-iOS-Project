import Foundation

/// Original test room assembled from reusable primitives and the shared mesh batcher.
public struct PrototypeLevel: Sendable {
    public let geometry: MeshGeometry
    public let geometries: [MeshGeometry]
    public let collisionWorld: CollisionWorld

    public init() {
        let roomWidth: Float = 10
        let roomDepth: Float = 12
        let wallHeight: Float = 3
        let wallThickness: Float = 0.35

        let parts: [(center: Vector3, size: Vector3, color: Vector3)] = [
            (Vector3(x: 0, y: -0.15, z: 0), Vector3(x: roomWidth, y: 0.3, z: roomDepth), Vector3(x: 0.22, y: 0.24, z: 0.27)),
            (Vector3(x: 0, y: wallHeight / 2, z: -roomDepth / 2), Vector3(x: roomWidth, y: wallHeight, z: wallThickness), Vector3(x: 0.42, y: 0.45, z: 0.48)),
            (Vector3(x: 0, y: wallHeight / 2, z: roomDepth / 2), Vector3(x: roomWidth, y: wallHeight, z: wallThickness), Vector3(x: 0.42, y: 0.45, z: 0.48)),
            (Vector3(x: -roomWidth / 2, y: wallHeight / 2, z: 0), Vector3(x: wallThickness, y: wallHeight, z: roomDepth), Vector3(x: 0.36, y: 0.39, z: 0.43)),
            (Vector3(x: roomWidth / 2, y: wallHeight / 2, z: 0), Vector3(x: wallThickness, y: wallHeight, z: roomDepth), Vector3(x: 0.36, y: 0.39, z: 0.43)),
            (Vector3(x: -2.2, y: 0.55, z: -1.2), Vector3(x: 1.2, y: 1.1, z: 1.0), Vector3(x: 0.72, y: 0.36, z: 0.18)),
            (Vector3(x: 2.0, y: 0.7, z: -3.0), Vector3(x: 1.0, y: 1.4, z: 1.0), Vector3(x: 0.18, y: 0.48, z: 0.62))
        ]

        let cube = PrimitiveMeshes.unitCube
        let instances = parts.map { part -> MeshInstance in
            let coloredGeometry = MeshGeometry(
                vertices: cube.vertices.map {
                    MeshVertex(position: $0.position, color: part.color)
                },
                indices: cube.indices
            )
            return MeshInstance(
                geometry: coloredGeometry,
                position: part.center,
                scale: part.size
            )
        }
        let batches = MeshBatchBuilder.build(instances: instances)
        geometries = batches.isEmpty ? [PrimitiveMeshes.unitCube] : batches
        geometry = geometries[0]

        collisionWorld = CollisionWorld(obstacles: [
            CollisionBox(minimum: Vector3(x: -5, y: 0, z: -6), maximum: Vector3(x: 5, y: 3, z: -5.82)),
            CollisionBox(minimum: Vector3(x: -5, y: 0, z: 5.82), maximum: Vector3(x: 5, y: 3, z: 6)),
            CollisionBox(minimum: Vector3(x: -5, y: 0, z: -6), maximum: Vector3(x: -4.82, y: 3, z: 6)),
            CollisionBox(minimum: Vector3(x: 4.82, y: 0, z: -6), maximum: Vector3(x: 5, y: 3, z: 6)),
            CollisionBox(minimum: Vector3(x: -2.8, y: 0, z: -1.7), maximum: Vector3(x: -1.6, y: 1.1, z: -0.7)),
            CollisionBox(minimum: Vector3(x: 1.5, y: 0, z: -3.5), maximum: Vector3(x: 2.5, y: 1.4, z: -2.5))
        ])
    }
}
