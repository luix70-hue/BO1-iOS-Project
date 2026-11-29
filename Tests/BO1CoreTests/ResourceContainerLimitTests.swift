import XCTest
@testable import BO1Core

final class ResourceContainerLimitTests: XCTestCase {
    func testRejectsEntryCountAboveConfiguredLimit() {
        // One valid-format entry: NTRS magic, version 1, entry count 1,
        // key length 1, payload length 1, key "a", payload 0x2A.
        let data = Data([
            0x4E, 0x54, 0x52, 0x53,
            0x01, 0x00,
            0x01, 0x00,
            0x01, 0x00,
            0x01, 0x00, 0x00, 0x00,
            0x61,
            0x2A
        ])

        XCTAssertThrowsError(
            try ResourceContainer.decode(data, maximumEntries: 0)
        ) { error in
            XCTAssertEqual(error as? ResourceContainerError, .tooManyEntries)
        }
    }
}
