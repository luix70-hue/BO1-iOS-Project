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

    private struct PlacementManifest: Decodable {
        struct Entry: Decodable {
            let model: String
            let position: [Float]?
            let rotation: [Float]?
            let scale: Float?
        }
        let placements: [Entry]
    }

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
            let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            return Int64(size) <= maximumTextureBytes
        }
        let textureFiles = Array(eligibleTextures.sorted {
            $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }.prefix(maximumTextureCount))
        let textureIndex = makeTextureIndex(textureFiles)
        let placements = loadPlacements(from: root.appendingPathComponent("placements.json"))

        var loadedCount = 0
        var skippedCount = 0
        var appliedTextureCount = 0

        for (modelIndex, file) in modelFiles.prefix(maximumModelCount).enumerated() {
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
                applyPlacement(to: container, model: file.lastPathComponent,
                               index: modelIndex, manifest: placements)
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

    private static func loadPlacements(from url: URL) -> [String: PlacementManifest.Entry] {
        guard let data = try? Data(contentsOf: url),
              let manifest = try? JSONDecoder().decode(PlacementManifest.self, from: data) else { return [:] }
        return Dictionary(manifest.placements.map { ($0.model.lowercased(), $0) },
                          uniquingKeysWith: { first, _ in first })
    }

    /// Applies optional user-authored transforms; otherwise models are arranged in a grid.
    private static func applyPlacement(to node: SCNNode, model: String, index: Int,
                                       manifest: [String: PlacementManifest.Entry]) {
        if let entry = manifest[model.lowercased()] {
            if let p = entry.position, p.count == 3 {
                node.position = SCNVector3(min(10, max(-10, p[0])), min(8, max(0, p[1])), min(14, max(-14, p[2])))
            }
            if let r = entry.rotation, r.count == 3 { node.eulerAngles = SCNVector3(r[0], r[1], r[2]) }
            if let s = entry.scale, s.isFinite {
                let safe = min(10, max(0.01, s))
                node.scale = SCNVector3(safe, safe, safe)
            }
            return
        }
        let column = index % 3
        let row = index / 3
        node.position = SCNVector3(Float(column - 1) * 3.0, 0, Float(row) * -3.0 - 1.5)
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
