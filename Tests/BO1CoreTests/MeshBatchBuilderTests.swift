import XCTest
@testable import BO1Core

final class MeshBatchBuilderTests: XCTestCase {
    func testCombinesInstancesIntoOneBatchAndAppliesTransforms() {
        let cube = PrimitiveMeshes.unitCube
        let batches = MeshBatchBuilder.build(instances: [
            MeshInstance(geometry: cube),
            MeshInstance(
                geometry: cube,
                position: Vector3(x: 3, y: 0, z: 0),
                scale: Vector3(x: 2, y: 1, z: 1)
            )
        ])

        XCTAssertEqual(batches.count, 1)
        XCTAssertEqual(batches[0].triangleCount, cube.triangleCount * 2)
        XCTAssertTrue(batches[0].vertices.contains {
            abs($0.position.x - 4) < 0.0001
        })
    }

    func testSplitsBatchesAtConfiguredVertexLimit() {
        let cube = PrimitiveMeshes.unitCube
        let batches = MeshBatchBuilder.build(
            instances: [
                MeshInstance(geometry: cube),
                MeshInstance(geometry: cube),
                MeshInstance(geometry: cube)
            ],
            maximumVerticesPerBatch: 10
        )

        XCTAssertEqual(batches.count, 3)
        XCTAssertTrue(batches.allSatisfy { $0.vertices.count <= 10 })
        XCTAssertEqual(batches.reduce(0) { $0 + $1.triangleCount }, cube.triangleCount * 3)
    }

    func testEmptyInputProducesNoBatches() {
        XCTAssertTrue(MeshBatchBuilder.build(instances: []).isEmpty)
    }
}
