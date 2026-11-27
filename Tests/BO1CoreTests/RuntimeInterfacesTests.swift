import XCTest
@testable import BO1Core

final class RuntimeInterfacesTests: XCTestCase {
    func testInputStateDefaultsToNeutral() {
        XCTAssertEqual(EngineInputState(), EngineInputState(
            movement: .zero,
            lookDelta: .zero,
            primaryActionPressed: false
        ))
    }

    func testResourceKeyTrimsWhitespaceAndRejectsEmptyValues() {
        XCTAssertEqual(ResourceKey("  test.room  ")?.value, "test.room")
        XCTAssertNil(ResourceKey("   "))
    }

    func testResourceKeyRejectsOverlongValues() {
        XCTAssertNil(ResourceKey(String(repeating: "x", count: 129)))
    }
}
