import Foundation
import SceneKit

struct KinoExternalAssetLoadResult {
    let modelsLoaded: Int
    let texturesFound: Int
    let texturesApplied: Int
    let texturesSkipped: Int
    let modelsSkipped: Int
}

/// Imports user-provided interchange models into the existing Kino prototype scene.
/// Proprietary Call of Duty .ff/.ipak packages remain metadata-only.
enum KinoExternalAssetLoader {
    private static let supportedModels: Set<String> = ["obj", "dae", "usdz"]
    private static let supportedTextures: Set<String> = ["png", "jpg", "jpeg", "tif", "tiff"]
    private static let maximumModelCount = 24
    private static let maximumModelBytes: Int64 = 128 * 1024 * 1024
    private static let maximumTextureCount = 128
    private static let maximumTextureBytes: Int64 = 32 * 1024 * 1024

    static func load(from root: URL, into scene: SCNScene) throws -> KinoExternalAssetLoadResult {
        let mapsURL = root.appendingPathComponent("maps", isDirectory: true)
        let texturesURL = root.appendingPathComponent("textures", isDirectory: true)

        let modelFiles = try filesRecursively(in: mapsURL)
            .filter { supportedModels.contains($0.pathExtension.lowercased()) }
            .sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        // Remove assets from a previous appearance so reopening Kino does not duplicate them.
        for child in scene.rootNode.childNodes where child.name?.hasPrefix("externalAsset_") == true {
            child.removeFromParentNode()
        }

        let discoveredTextures = (try? filesRecursively(in: texturesURL).filter {
            supportedTextures.contains($0.pathExtension.lowercased())
        }) ?? []
        let eligibleTextures = discoveredTextures.filter { file in
            let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? nil
            return Int64(size ?? 0) <= maximumTextureBytes
        }
        let textureFiles = Array(eligibleTextures.sorted {
            $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }.prefix(maximumTextureCount))
        let textureIndex = makeTextureIndex(textureFiles)

        var loadedCount = 0
        var skippedCount = 0
        var appliedTextureCount = 0

        for file in modelFiles.prefix(maximumModelCount) {
            do {
                let values = try file.resourceValues(forKeys: [.fileSizeKey])
                guard Int64(values.fileSize ?? 0) <= maximumModelBytes else {
                    skippedCount += 1
                    continue
                }

                let imported = try SCNScene(url: file, options: [
                    .checkConsistency: true,
                    .flattenScene: false
                ])
                let container = SCNNode()
                container.name = "externalAsset_\(file.deletingPathExtension().lastPathComponent)"
                for child in imported.rootNode.childNodes {
                    container.addChildNode(child.clone())
                }
                guard !container.childNodes.isEmpty else {
                    skippedCount += 1
                    continue
                }

                appliedTextureCount += applyMatchingTextures(in: container, index: textureIndex)
                scene.rootNode.addChildNode(container)
                loadedCount += 1
            } catch {
                // A malformed or unsupported model must not prevent other assets loading.
                skippedCount += 1
            }
        }

        skippedCount += max(0, modelFiles.count - maximumModelCount)
        return KinoExternalAssetLoadResult(
            modelsLoaded: loadedCount,
            texturesFound: textureFiles.count,
            texturesApplied: appliedTextureCount,
            texturesSkipped: max(0, discoveredTextures.count - textureFiles.count),
            modelsSkipped: skippedCount
        )
    }

    /// Matches external images to material names, e.g. "brick_albedo.png" to "brick".
    /// Model-embedded or model-relative materials are left intact when no match exists.
    private static func makeTextureIndex(_ files: [URL]) -> [String: URL] {
        var index: [String: URL] = [:]
        for file in files {
            let stem = file.deletingPathExtension().lastPathComponent.lowercased()
            index[stem] = file
            for suffix in ["_albedo", "_diffuse", "_color", "_basecolor", "_base_color"] {
                if stem.hasSuffix(suffix) {
                    let base = String(stem.dropLast(suffix.count))
                    if !base.isEmpty { index[base] = file }
                }
            }
        }
        return index
    }

    private static func applyMatchingTextures(in root: SCNNode, index: [String: URL]) -> Int {
        guard !index.isEmpty else { return 0 }
        var applied = 0
        root.enumerateChildNodes { node, _ in
            guard let materials = node.geometry?.materials else { return }
            for material in materials {
                guard let name = material.name?.lowercased(), !name.isEmpty else { continue }
                let key = name
                    .replacingOccurrences(of: " ", with: "_")
                    .replacingOccurrences(of: "-", with: "_")
                guard let textureURL = index[key] else { continue }
                material.diffuse.contents = textureURL
                applied += 1
            }
        }
        return applied
    }

    private static func filesRecursively(in directory: URL) throws -> [URL] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else { return [] }
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }

        var result: [URL] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isDirectoryKey])
            if values?.isDirectory == true { continue }
            if values?.isRegularFile == true { result.append(url) }
        }
        return result
    }
}
