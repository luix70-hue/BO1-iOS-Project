import Foundation
import Metal
import MetalKit
import ModelIO

/// Loads bundled original OBJ/glTF meshes and PBR image maps for the Metal renderer.
/// GameAssets must be included in the app bundle as a folder resource in project.yml.
final class AssetAutoLoader {
    struct LoadedModel {
        let meshes: [MTKMesh]
        let sourceMeshes: [MDLMesh]
    }

    struct PBRTextureSet {
        let baseColor: MTLTexture?
        let normal: MTLTexture?
        let roughness: MTLTexture?
        let metallic: MTLTexture?
        let ambientOcclusion: MTLTexture?
        let displacement: MTLTexture?
    }

    enum LoaderError: Error {
        case missingResource(String)
        case noMetalDevice
    }

    private let device: MTLDevice
    private let textureLoader: MTKTextureLoader
    private let bundle: Bundle

    init(device: MTLDevice? = MTLCreateSystemDefaultDevice(), bundle: Bundle = .main) throws {
        guard let device else { throw LoaderError.noMetalDevice }
        self.device = device
        self.textureLoader = MTKTextureLoader(device: device)
        self.bundle = bundle
    }

    /// Recursively imports every OBJ, glTF and GLB under GameAssets/Models.
    func loadAllModels() throws -> [String: LoadedModel] {
        guard let root = bundle.resourceURL?.appendingPathComponent("GameAssets/Models", isDirectory: true),
              FileManager.default.fileExists(atPath: root.path) else {
            throw LoaderError.missingResource("GameAssets/Models")
        }
        let urls = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey],
                                                  options: [.skipsHiddenFiles])?
            .allObjects.compactMap { $0 as? URL } ?? []
        let allocator = MTKMeshBufferAllocator(device: device)
        var result: [String: LoadedModel] = [:]

        for url in urls where ["obj", "gltf", "glb"].contains(url.pathExtension.lowercased()) {
            let asset = MDLAsset(url: url, vertexDescriptor: nil, bufferAllocator: allocator)
            let converted = try MTKMesh.newMeshes(asset: asset, device: device)
            guard !converted.0.isEmpty else { continue }
            result[url.deletingPathExtension().lastPathComponent] =
                LoadedModel(meshes: converted.metalKitMeshes, sourceMeshes: converted.modelIOMeshes)
        }
        return result
    }

    /// Loads one image map using a path relative to the app bundle.
    func loadTexture(relativePath: String, srgb: Bool = true) throws -> MTLTexture {
        guard let url = bundle.resourceURL?.appendingPathComponent(relativePath),
              FileManager.default.fileExists(atPath: url.path) else {
            throw LoaderError.missingResource(relativePath)
        }
        return try textureLoader.newTexture(URL: url, options: [
            .textureUsage: NSNumber(value: MTLTextureUsage.shaderRead.rawValue),
            .SRGB: NSNumber(value: srgb),
            .origin: MTKTextureLoader.Origin.bottomLeft
        ])
    }

    /// Finds common Poly Haven map suffixes inside one texture-asset folder.
    func loadPBRTextureSet(in relativeFolder: String) throws -> PBRTextureSet {
        guard let folder = bundle.resourceURL?.appendingPathComponent(relativeFolder, isDirectory: true),
              FileManager.default.fileExists(atPath: folder.path) else {
            throw LoaderError.missingResource(relativeFolder)
        }
        let urls = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        func find(_ hints: [String], srgb: Bool = false) -> MTLTexture? {
            guard let url = urls.first(where: { candidate in
                let name = candidate.deletingPathExtension().lastPathComponent.lowercased()
                return ["png", "jpg", "jpeg", "tif", "tiff"].contains(candidate.pathExtension.lowercased())
                    && hints.contains(where: { name.contains($0) })
            }) else { return nil }
            return try? textureLoader.newTexture(URL: url, options: [
                .textureUsage: NSNumber(value: MTLTextureUsage.shaderRead.rawValue),
                .SRGB: NSNumber(value: srgb),
                .origin: MTKTextureLoader.Origin.bottomLeft
            ])
        }
        return PBRTextureSet(
            baseColor: find(["diff", "basecolor", "albedo", "color"], srgb: true),
            normal: find(["nor", "normal"]),
            roughness: find(["rough"]),
            metallic: find(["metal"]),
            ambientOcclusion: find(["ao", "occlusion"]),
            displacement: find(["disp", "height"])
        )
    }

    /// Loads an HDRI file if the selected asset includes a Metal-supported HDR image.
    func loadEnvironmentHDR(relativePath: String) throws -> MTLTexture {
        try loadTexture(relativePath: relativePath, srgb: false)
    }
}
