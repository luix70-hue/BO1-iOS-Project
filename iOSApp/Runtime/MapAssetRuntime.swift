import Foundation
import Metal
import MetalKit
import ModelIO

/// Runtime bridge for assets in documented or otherwise authorized formats.
/// Proprietary .ff/.ipak files are inventoried, but are not decoded or executed here.
struct PackageFileRecord: Identifiable {
    let id: String
    let url: URL
    let byteCount: Int64
    let fileExtension: String
    let status: Status

    enum Status {
        case supportedModel
        case supportedTexture
        case opaquePackage
        case unsupported
    }
}

struct RuntimeMapAssets {
    let meshes: [MTKMesh]
    let textures: [MTLTexture]
    let sourceFiles: [URL]
}

/// Optional adapter point for a decoder whose format and asset rights are documented.
/// No decoder for Black Ops proprietary FastFiles/IPAKs is included.
protocol AuthorizedPackageDecoder {
    var supportedExtensions: Set<String> { get }
    func decode(url: URL, device: MTLDevice) throws -> RuntimeMapAssets
}

enum MapAssetRuntimeError: LocalizedError {
    case folderUnavailable
    case noSupportedAssets

    var errorDescription: String? {
        switch self {
        case .folderUnavailable: return "No se pudo acceder a la carpeta de assets."
        case .noSupportedAssets: return "No hay modelos o texturas compatibles para cargar."
        }
    }
}

final class MapAssetRuntime {
    private let modelExtensions: Set<String> = ["obj", "dae", "usdz"]
    private let textureExtensions: Set<String> = ["png", "jpg", "jpeg", "tif", "tiff"]
    private let opaqueExtensions: Set<String> = ["ff", "ipak"]
    private var decoders: [String: AuthorizedPackageDecoder] = [:]

    func register(decoder: AuthorizedPackageDecoder) {
        for ext in decoder.supportedExtensions.map({ $0.lowercased() }) {
            decoders[ext] = decoder
        }
    }

    func inventory(folder: URL) throws -> [PackageFileRecord] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw MapAssetRuntimeError.folderUnavailable
        }

        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            throw MapAssetRuntimeError.folderUnavailable
        }

        var records: [PackageFileRecord] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isRegularFile == true else { continue }

            let ext = url.pathExtension.lowercased()
            let status: PackageFileRecord.Status
            if modelExtensions.contains(ext) {
                status = .supportedModel
            } else if textureExtensions.contains(ext) {
                status = .supportedTexture
            } else if opaqueExtensions.contains(ext) {
                status = .opaquePackage
            } else {
                status = .unsupported
            }

            records.append(PackageFileRecord(
                id: url.path,
                url: url,
                byteCount: Int64(values?.fileSize ?? 0),
                fileExtension: ext,
                status: status
            ))
        }
        return records.sorted { $0.url.path.localizedStandardCompare($1.url.path) == .orderedAscending }
    }

    /// Loads open interchange models and ordinary image textures through Apple frameworks.
    /// .ff/.ipak remain opaque unless a separately supplied authorized decoder is registered.
    func loadAssets(folder: URL, device: MTLDevice) throws -> RuntimeMapAssets {
        let files = try inventory(folder: folder)
        var meshes: [MTKMesh] = []
        var textures: [MTLTexture] = []
        var sources: [URL] = []
        let allocator = MTKMeshBufferAllocator(device: device)
        let textureLoader = MTKTextureLoader(device: device)

        for file in files {
            if let decoder = decoders[file.fileExtension] {
                let decoded = try decoder.decode(url: file.url, device: device)
                meshes.append(contentsOf: decoded.meshes)
                textures.append(contentsOf: decoded.textures)
                sources.append(contentsOf: decoded.sourceFiles)
                continue
            }

            switch file.status {
            case .supportedModel:
                let asset = MDLAsset(url: file.url, vertexDescriptor: nil, bufferAllocator: allocator)
                let modelObjects = asset.childObjects(of: MDLMesh.self)
                var convertedMeshes: [MTKMesh] = []
                for object in modelObjects {
                    guard let modelMesh = object as? MDLMesh else { continue }
                    convertedMeshes.append(try MTKMesh(mesh: modelMesh, device: device))
                }
                meshes.append(contentsOf: convertedMeshes)
                if !convertedMeshes.isEmpty {
                    sources.append(file.url)
                }

            case .supportedTexture:
                let texture = try textureLoader.newTexture(URL: file.url, options: [
                    MTKTextureLoader.Option.SRGB: false,
                    MTKTextureLoader.Option.textureUsage: NSNumber(value: MTLTextureUsage.shaderRead.rawValue)
                ])
                textures.append(texture)
                sources.append(file.url)

            case .opaquePackage, .unsupported:
                // Metadata-only by design; never interpret proprietary bytes as executable code.
                continue
            }
        }

        guard !meshes.isEmpty || !textures.isEmpty else {
            throw MapAssetRuntimeError.noSupportedAssets
        }
        return RuntimeMapAssets(meshes: meshes, textures: textures, sourceFiles: sources)
    }
}
