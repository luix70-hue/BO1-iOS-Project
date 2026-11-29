import Foundation

/// Read-only structural inspector for glTF Binary (GLB) 2.0 containers.
/// It validates container boundaries and JSON references; it does not render meshes.
enum GLBContainerInspector {
    struct Report {
        let fileSize: UInt64
        let nodeCount: Int
        let meshCount: Int
        let primitiveCount: Int
        let accessorCount: Int
        let bufferViewCount: Int
        let materialCount: Int
        let imageCount: Int
        let textureCount: Int
        let hasBinaryChunk: Bool

        var summary: String {
            "GLB 2.0 válido · \(nodeCount) nodos · \(meshCount) mallas / \(primitiveCount) primitivas · \(materialCount) materiales · \(textureCount) texturas"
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
        case invalidReferences(String)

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
            case .invalidReferences(let detail): return "Referencias GLB inválidas: \(detail)"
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
        var binaryChunkLength: UInt64?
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
                guard jsonData == nil else { throw InspectionError.malformedChunk }
                try handle.seek(toOffset: payloadOffset)
                jsonData = try readExactly(Int(chunkLength), from: handle)
            } else if chunkType == binaryChunkType {
                guard binaryChunkLength == nil else { throw InspectionError.malformedChunk }
                binaryChunkLength = chunkLength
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

        let nodes = document["nodes"] as? [[String: Any]] ?? []
        let meshes = document["meshes"] as? [[String: Any]] ?? []
        let accessors = document["accessors"] as? [[String: Any]] ?? []
        let bufferViews = document["bufferViews"] as? [[String: Any]] ?? []
        let buffers = document["buffers"] as? [[String: Any]] ?? []
        let materials = document["materials"] as? [[String: Any]] ?? []
        let images = document["images"] as? [[String: Any]] ?? []
        let textures = document["textures"] as? [[String: Any]] ?? []

        try validateReferences(
            nodes: nodes,
            meshes: meshes,
            accessors: accessors,
            bufferViews: bufferViews,
            buffers: buffers,
            materialCount: materials.count,
            binaryChunkLength: binaryChunkLength
        )

        let primitiveCount = meshes.reduce(0) { total, mesh in
            total + ((mesh["primitives"] as? [Any])?.count ?? 0)
        }

        return Report(
            fileSize: actualSize,
            nodeCount: nodes.count,
            meshCount: meshes.count,
            primitiveCount: primitiveCount,
            accessorCount: accessors.count,
            bufferViewCount: bufferViews.count,
            materialCount: materials.count,
            imageCount: images.count,
            textureCount: textures.count,
            hasBinaryChunk: binaryChunkLength != nil
        )
    }

    private static func validateReferences(
        nodes: [[String: Any]],
        meshes: [[String: Any]],
        accessors: [[String: Any]],
        bufferViews: [[String: Any]],
        buffers: [[String: Any]],
        materialCount: Int,
        binaryChunkLength: UInt64?
    ) throws {
        for (index, node) in nodes.enumerated() {
            if let mesh = node["mesh"], !isValidIndex(mesh, count: meshes.count) {
                throw InspectionError.invalidReferences("nodo \(index) apunta a una malla inexistente")
            }
        }

        for (index, accessor) in accessors.enumerated() {
            if let view = accessor["bufferView"], !isValidIndex(view, count: bufferViews.count) {
                throw InspectionError.invalidReferences("accessor \(index) apunta a un bufferView inexistente")
            }
        }

        for (index, view) in bufferViews.enumerated() {
            guard isValidIndex(view["buffer"], count: buffers.count) else {
                throw InspectionError.invalidReferences("bufferView \(index) apunta a un buffer inexistente")
            }

            let bufferIndex = (view["buffer"] as? NSNumber)?.intValue ?? -1
            if bufferIndex == 0, buffers.first?["uri"] == nil, let binaryChunkLength {
                let byteOffset = (view["byteOffset"] as? NSNumber)?.uint64Value ?? 0
                let byteLength = (view["byteLength"] as? NSNumber)?.uint64Value ?? 0
                guard byteOffset <= binaryChunkLength,
                      byteLength <= binaryChunkLength - byteOffset else {
                    throw InspectionError.invalidReferences("bufferView \(index) excede el bloque BIN")
                }
            }
        }

        for (meshIndex, mesh) in meshes.enumerated() {
            let primitives = mesh["primitives"] as? [[String: Any]] ?? []
            guard !primitives.isEmpty else {
                throw InspectionError.invalidReferences("malla \(meshIndex) no contiene primitivas")
            }

            for (primitiveIndex, primitive) in primitives.enumerated() {
                let attributes = primitive["attributes"] as? [String: Any] ?? [:]
                guard let position = attributes["POSITION"],
                      isValidIndex(position, count: accessors.count) else {
                    throw InspectionError.invalidReferences("primitiva \(meshIndex):\(primitiveIndex) no tiene POSITION válido")
                }

                for accessor in attributes.values {
                    guard isValidIndex(accessor, count: accessors.count) else {
                        throw InspectionError.invalidReferences("atributo de malla apunta a un accessor inexistente")
                    }
                }

                if let indices = primitive["indices"], !isValidIndex(indices, count: accessors.count) {
                    throw InspectionError.invalidReferences("índices de primitiva apuntan a un accessor inexistente")
                }
                if let material = primitive["material"], !isValidIndex(material, count: materialCount) {
                    throw InspectionError.invalidReferences("primitiva apunta a un material inexistente")
                }
            }
        }
    }

    private static func isValidIndex(_ value: Any, count: Int) -> Bool {
        guard let number = value as? NSNumber else { return false }
        let index = number.intValue
        return index >= 0 && index < count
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
