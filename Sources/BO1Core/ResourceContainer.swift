import Foundation

/// Parser for the project's own small resource-container format.
/// This is deliberately NOT an Xbox 360 ISO, XEX, or Black Ops file parser.
public enum ResourceContainerError: Error, Equatable {
    case invalidMagic
    case unsupportedVersion
    case tooManyEntries
    case invalidKey
    case duplicateKey
    case resourceTooLarge
    case truncatedData
}

public enum ResourceContainer {
    public static let magic = Data([0x4E, 0x54, 0x52, 0x53]) // NTRS
    public static let currentVersion: UInt16 = 1

    /// Layout (little-endian): magic[4], version[u16], entryCount[u16],
    /// then repeated: keyLength[u16], payloadLength[u32], key[UTF-8], payload[bytes].
    public static func decode(
        _ data: Data,
        maximumEntries: Int = 256,
        maximumResourceSize: Int = 16 * 1024 * 1024
    ) throws -> [ResourceKey: Data] {
        var cursor = 0
        guard try readBytes(data, cursor: &cursor, count: 4) == magic else {
            throw ResourceContainerError.invalidMagic
        }

        let version = try readUInt16(data, cursor: &cursor)
        guard version == currentVersion else {
            throw ResourceContainerError.unsupportedVersion
        }

        let count = Int(try readUInt16(data, cursor: &cursor))
        guard count <= maximumEntries else {
            throw ResourceContainerError.tooManyEntries
        }

        var resources: [ResourceKey: Data] = [:]
        resources.reserveCapacity(count)

        for _ in 0..<count {
            let keyLength = Int(try readUInt16(data, cursor: &cursor))
            let payloadLengthValue = try readUInt32(data, cursor: &cursor)
            guard let payloadLength = Int(exactly: payloadLengthValue),
                  payloadLength <= maximumResourceSize else {
                throw ResourceContainerError.resourceTooLarge
            }
            guard keyLength > 0 else {
                throw ResourceContainerError.invalidKey
            }

            let keyBytes = try readBytes(data, cursor: &cursor, count: keyLength)
            guard let keyText = String(data: keyBytes, encoding: .utf8),
                  let key = ResourceKey(keyText) else {
                throw ResourceContainerError.invalidKey
            }
            guard resources[key] == nil else {
                throw ResourceContainerError.duplicateKey
            }

            let payload = try readBytes(data, cursor: &cursor, count: payloadLength)
            resources[key] = payload
        }

        guard cursor == data.count else {
            throw ResourceContainerError.truncatedData
        }
        return resources
    }

    private static func readUInt16(_ data: Data, cursor: inout Int) throws -> UInt16 {
        let bytes = try readBytes(data, cursor: &cursor, count: 2)
        return UInt16(bytes[bytes.startIndex]) | (UInt16(bytes[bytes.startIndex + 1]) << 8)
    }

    private static func readUInt32(_ data: Data, cursor: inout Int) throws -> UInt32 {
        let bytes = try readBytes(data, cursor: &cursor, count: 4)
        return UInt32(bytes[bytes.startIndex])
            | (UInt32(bytes[bytes.startIndex + 1]) << 8)
            | (UInt32(bytes[bytes.startIndex + 2]) << 16)
            | (UInt32(bytes[bytes.startIndex + 3]) << 24)
    }

    private static func readBytes(_ data: Data, cursor: inout Int, count: Int) throws -> Data {
        guard count >= 0, cursor <= data.count, count <= data.count - cursor else {
            throw ResourceContainerError.truncatedData
        }
        let start = cursor
        cursor += count
        return data.subdata(in: start..<cursor)
    }
}
