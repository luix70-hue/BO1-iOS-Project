import XCTest
@testable import BO1Core

final class Camera3DTests: XCTestCase {
    func testDefaultCameraLooksAlongNegativeZ() {
        let camera = Camera3D()
        XCTAssertEqual(camera.forward.x, 0, accuracy: 0.0001)
        XCTAssertEqual(camera.forward.y, 0, accuracy: 0.0001)
        XCTAssertEqual(camera.forward.z, -1, accuracy: 0.0001)
    }

    func testYawRotatesCameraDirection() {
        let camera = Camera3D(yawRadians: .pi / 2)
        XCTAssertEqual(camera.forward.x, 1, accuracy: 0.0001)
        XCTAssertEqual(camera.forward.z, 0, accuracy: 0.0001)
    }

    func testProjectionMatrixHasExpectedPerspectiveTerms() {
        let camera = Camera3D()
        let projection = camera.projectionMatrix(aspectRatio: 2)
        XCTAssertGreaterThan(projection[0, 0], 0)
        XCTAssertGreaterThan(projection[1, 1], 0)
        XCTAssertEqual(projection[3, 2], -1, accuracy: 0.0001)
    }

    func testViewProjectionMatrixIsProduced() {
        let camera = Camera3D(position: Vector3(x: 1, y: 2, z: 3))
        let combined = camera.viewProjectionMatrix(aspectRatio: 16.0 / 9.0)
        XCTAssertEqual(combined[3, 3], 0, accuracy: 0.0001)
    }
}
