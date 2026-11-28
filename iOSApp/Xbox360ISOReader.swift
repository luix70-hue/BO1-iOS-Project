import Foundation

struct Xbox360ISOInspection {
    let fileName: String
    let byteCount: Int64
    let sectorSize: Int
    let isSectorAligned: Bool
}

/// Bounded, metadata-only inspection of a user-selected ISO. This deliberately
/// exposes no API for extracting game archives or decoding proprietary assets.
struct Xbox360ISOReader {
    enum InspectionError: Error {
        case notAnISO
        case cannotReadFileSize
        case emptyImage
        case cannotOpenImage
    }

    private let url: URL
    private let sectorSize = 2_048

    init(url: URL) {
        self.url = url
    }

    func inspect() throws -> Xbox360ISOInspection {
        guard url.pathExtension.lowercased() == "iso" else {
            throw InspectionError.notAnISO
        }
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber else {
            throw InspectionError.cannotReadFileSize
        }
        let byteCount = size.int64Value
        guard byteCount > 0 else { throw InspectionError.emptyImage }

        // Open and read only a tiny header window. The complete image is never
        // mapped into memory or copied into the app's sandbox.
        let handle: FileHandle
        do {
            handle = try FileHandle(forReadingFrom: url)
        } catch {
            throw InspectionError.cannotOpenImage
        }
        defer { try? handle.close() }
        _ = try handle.read(upToCount: 32)

        return Xbox360ISOInspection(
            fileName: url.lastPathComponent,
            byteCount: byteCount,
            sectorSize: sectorSize,
            isSectorAligned: byteCount % Int64(sectorSize) == 0
        )
    }
}
