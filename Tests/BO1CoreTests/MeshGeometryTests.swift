import XCTest
@testable import BO1Core

final class MeshGeometryTests: XCTestCase {
    func testUnitCubeHasEightVerticesAndTwelveTriangles() {
        let cube = PrimitiveMeshes.unitCube
        XCTAssertEqual(cube.vertices.count, 8)
        XCTAssertEqual(cube.indices.count, 36)
        XCTAssertEqual(cube.triangleCount, 12)
    }

    func testUnitCubeVerticesStayWithinHalfUnitBounds() {
        for vertex in PrimitiveMeshes.unitCube.vertices {
            XCTAssertLessThanOrEqual(abs(vertex.position.x), 0.5)
            XCTAssertLessThanOrEqual(abs(vertex.position.y), 0.5)
            XCTAssertLessThanOrEqual(abs(vertex.position.z), 0.5)
        }
    }

    func testEveryCubeIndexReferencesAnExistingVertex() {
        let cube = PrimitiveMeshes.unitCube
        XCTAssertTrue(cube.indices.allSatisfy { Int($0) < cube.vertices.count })
    }
}
