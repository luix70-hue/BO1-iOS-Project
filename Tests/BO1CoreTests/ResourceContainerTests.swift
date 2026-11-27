import XCTest
@testable import BO1Core

final class ResourceContainerTests: XCTestCase {
    func testDecodesSingleResource() throws {
        let data = makeContainer(entries: [("room.test", [0x01, 0x02, 0x03])])
        let result = try ResourceContainer.decode(data)
        let key = try XCTUnwrap(ResourceKey("room.test"))
        XCTAssertEqual(result[key], Data([0x01, 0x02, 0x03]))
    }

    func testRejectsInvalidMagic() {
        XCTAssertThrowsError(try ResourceContainer.decode(Data([0, 0, 0, 0, 1, 0, 0, 0]))) { error in
            XCTAssertEqual(error as? ResourceContainerError, .invalidMagic)
        }
    }

    func testRejectsTruncatedPayload() {
        let data = makeContainer(entries: [("room.test", [0x01, 0x02])]).dropLast()
        XCTAssertThrowsError(try ResourceContainer.decode(Data(data)))
    }

    func testRejectsDuplicateKeys() {
        let data = makeContainer(entries: [("same", [0x01]), ("same", [0x02])])
        XCTAssertThrowsError(try ResourceContainer.decode(data)) { error in
            XCTAssertEqual(error as? ResourceContainerError, .duplicateKey)
        }
    }

    func testRejectsExcessiveResourceSize() {
        let data = makeContainer(entries: [("large", [0x01, 0x02, 0x03])])
        XCTAssertThrowsError(try ResourceContainer.decode(data, maximumResourceSize: 2)) { error in
            XCTAssertEqual(error as? ResourceContainerError, .resourceTooLarge)
        }
    }

    private func makeContainer(entries: [(String, [UInt8])]) -> Data {
        var data = ResourceContainer.magic
        append16(ResourceContainer.currentVersion, to: &data)
        append16(UInt16(entries.count), to: &data)
        for (key, payload) in entries {
            let keyData = Data(key.utf8)
            append16(UInt16(keyData.count), to: &data)
            append32(UInt32(payload.count), to: &data)
            data.append(keyData)
            data.append(contentsOf: payload)
        }
        return data
    }

    private func append16(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(value & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
    }

    private func append32(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(value & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
        data.append(UInt8((value >> 16) & 0xFF))
        data.append(UInt8((value >> 24) & 0xFF))
    }
}
