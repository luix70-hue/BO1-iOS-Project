import Foundation

/// Read-only structural inspector for glTF Binary (GLB) 2.0 containers.
/// It validates the container and reads the JSON chunk only; it does not decode meshes or textures.
enum GLBContainerInspector {
    struct Report {
        let fileSize: UInt64
        let nodeCount: Int
        let meshCount: Int
        let materialCount: Int
        let imageCount: Int
        let hasBinaryChunk: Bool

        var summary: String {
            "GLB 2.0 válido · \(nodeCount) nodos · \(meshCount) mallas · \(materialCount) materiales · \(imageCount) imágenes"
        }
    }

    enum InspectionError: LocalizedError {
        case fileTooSmall
        case invalidMagic
        case unsupportedVersion(UInt32)
        case invalidDeclaredLength
        case malformedChunk
        case missingJSON
        case jsonTooLarge
        case invalidJSON
        case unsupportedAssetVersion

        var errorDescription: String? {
            switch self {
            case .fileTooSmall: return "El archivo es demasiado pequeño para ser un GLB."
            case .invalidMagic: return "La firma del archivo no es glTF."
            case .unsupportedVersion(let version): return "Versión GLB no compatible: \(version)."
            case .invalidDeclaredLength: return "La longitud declarada del GLB no coincide con el archivo."
            case .malformedChunk: return "El archivo contiene un bloque fuera de sus límites."
            case .missingJSON: return "No se encontró el bloque JSON obligatorio."
            case .jsonTooLarge: return "El bloque JSON supera el límite de inspección."
            case .invalidJSON: return "El bloque JSON no se pudo interpretar."
            case .unsupportedAssetVersion: return "El documento no declara glTF 2.0."
            }
        }
    }

    private static let jsonChunkType: UInt32 = 0x4E4F534A
    private static let binaryChunkType: UInt32 = 0x004E4942
    private static let maximumJSONSize: UInt32 = 16 * 1024 * 1024

    static func inspect(url: URL) throws -> Report {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let actualSize = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
        guard actualSize >= 20 else { throw InspectionError.fileTooSmall }

        try handle.seek(toOffset: 0)
        let header = try readExactly(12, from: handle)
        guard header.littleEndianUInt32(at: 0) == 0x46546C67 else {
            throw InspectionError.invalidMagic
        }

        let version = header.littleEndianUInt32(at: 4)
        guard version == 2 else { throw InspectionError.unsupportedVersion(version) }

        let declaredLength = UInt64(header.littleEndianUInt32(at: 8))
        guard declaredLength == actualSize else {
            throw InspectionError.invalidDeclaredLength
        }

        var offset: UInt64 = 12
        var jsonData: Data?
        var hasBinaryChunk = false
        var chunkCount = 0

        while offset < declaredLength {
            chunkCount += 1
            guard chunkCount <= 256, declaredLength - offset >= 8 else {
                throw InspectionError.malformedChunk
            }

            try handle.seek(toOffset: offset)
            let chunkHeader = try readExactly(8, from: handle)
            let chunkLength = UInt64(chunkHeader.littleEndianUInt32(at: 0))
            let chunkType = chunkHeader.littleEndianUInt32(at: 4)
            let payloadOffset = offset + 8

            guard chunkLength <= declaredLength - payloadOffset else {
                throw InspectionError.malformedChunk
            }

            if chunkType == jsonChunkType {
                guard chunkLength <= UInt64(maximumJSONSize) else {
                    throw InspectionError.jsonTooLarge
                }
                try handle.seek(toOffset: payloadOffset)
                jsonData = try readExactly(Int(chunkLength), from: handle)
            } else if chunkType == binaryChunkType {
                hasBinaryChunk = true
            }

            offset = payloadOffset + chunkLength
        }

        guard offset == declaredLength else { throw InspectionError.malformedChunk }
        guard let jsonData else { throw InspectionError.missingJSON }
        guard let document = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw InspectionError.invalidJSON
        }

        let asset = document["asset"] as? [String: Any]
        guard (asset?["version"] as? String) == "2.0" else {
            throw InspectionError.unsupportedAssetVersion
        }

        return Report(
            fileSize: actualSize,
            nodeCount: (document["nodes"] as? [Any])?.count ?? 0,
            meshCount: (document["meshes"] as? [Any])?.count ?? 0,
            materialCount: (document["materials"] as? [Any])?.count ?? 0,
            imageCount: (document["images"] as? [Any])?.count ?? 0,
            hasBinaryChunk: hasBinaryChunk
        )
    }

    private static func readExactly(_ count: Int, from handle: FileHandle) throws -> Data {
        guard count >= 0 else { throw InspectionError.malformedChunk }
        let data = try handle.read(upToCount: count) ?? Data()
        guard data.count == count else { throw InspectionError.malformedChunk }
        return data
    }
}

private extension Data {
    func littleEndianUInt32(at offset: Int) -> UInt32 {
        UInt32(self[offset])
            | (UInt32(self[offset + 1]) << 8)
            | (UInt32(self[offset + 2]) << 16)
            | (UInt32(self[offset + 3]) << 24)
    }
}
