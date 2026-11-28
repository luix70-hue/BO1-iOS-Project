import Foundation

/// Metadata-only inventory for user-provided map packages.
/// It deliberately does not decompress, parse, or extract proprietary .ff/.ipak payloads.
public struct FFAssetRecord: Identifiable, Sendable {
    public let id: String
    public let fileName: String
    public let relativePath: String
    public let fileExtension: String
    public let byteCount: Int64
    public let mapHint: String?
    public let kind: Kind

    public enum Kind: String, Sendable {
        case fastFile, imagePackage, archive, soundBank, manifest, other
    }
}

public struct FFMapInventory: Sendable {
    public let rootName: String
    public let records: [FFAssetRecord]
    public let detectedMaps: [String]
    public let totalBytes: Int64

    public var kinoRecords: [FFAssetRecord] {
        records.filter { $0.mapHint == "theater" || $0.mapHint == "kino" }
    }
}

/// Scans names, extensions and sizes only. No archive bytes are interpreted.
public final class FFEntityBinder {
    private let fileManager: FileManager
    private let mapTokens = [
        "theater", "kino", "pentagon", "moon", "cosmodrome",
        "coast", "temple", "nacht", "verruckt", "swamp", "factory"
    ]

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func scan(folderURL: URL) throws -> FFMapInventory {
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        guard let enumerator = fileManager.enumerator(
            at: folderURL,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            throw NSError(domain: "FFEntityBinder", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "No se pudo recorrer la carpeta vinculada."])
        }

        var records: [FFAssetRecord] = []
        var detected = Set<String>()
        var total: Int64 = 0

        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isRegularFile == true else { continue }
            let name = url.lastPathComponent.lowercased()
            let ext = url.pathExtension.lowercased()
            let hint = mapTokens.first(where: { name.contains($0) })
            if let hint { detected.insert(hint) }

            let kind: FFAssetRecord.Kind
            switch ext {
            case "ff": kind = .fastFile
            case "ipak": kind = .imagePackage
            case "zip", "7z": kind = .archive
            case "sabs", "sab": kind = .soundBank
            case "json", "csv", "txt", "manifest": kind = .manifest
            default: kind = .other
            }

            let size = Int64(values?.fileSize ?? 0)
            total += size
            let relative = String(url.path.dropFirst(folderURL.path.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            records.append(FFAssetRecord(
                id: relative, fileName: url.lastPathComponent,
                relativePath: relative, fileExtension: ext,
                byteCount: size, mapHint: hint, kind: kind
            ))
        }

        records.sort { $0.relativePath.localizedCaseInsensitiveCompare($1.relativePath) == .orderedAscending }
        return FFMapInventory(rootName: folderURL.lastPathComponent, records: records,
                              detectedMaps: detected.sorted(), totalBytes: total)
    }
}
