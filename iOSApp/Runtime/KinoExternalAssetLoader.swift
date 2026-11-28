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
    // Conservative source-file budgets for older devices such as iPhone 12 mini.
    // These input limits do not guarantee peak decoded-memory usage.
    private static let maximumModelCount = 12
    private static let maximumModelBytes: Int64 = 64 * 1024 * 1024
    private static let maximumTotalModelBytes: Int64 = 192 * 1024 * 1024
    private static let maximumModelNodes = 20_000
    private static let maximumTextureCount = 48
    private static let maximumTextureBytes: Int64 = 12 * 1024 * 1024
    private static let maximumTotalTextureBytes: Int64 = 48 * 1024 * 1024

    private struct TextureSet {
        var diffuse: URL?
        var normal: URL?
        var roughness: URL?
        var metalness: URL?
    }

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
        let sortedTextures = discoveredTextures.sorted {
            $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }
        var textureFiles: [URL] = []
        var selectedTextureBytes: Int64 = 0
        for file in sortedTextures {
            let size = fileSize(of: file)
            guard size > 0, size <= maximumTextureBytes,
                  textureFiles.count < maximumTextureCount,
                  selectedTextureBytes + size <= maximumTotalTextureBytes else { continue }
            textureFiles.append(file)
            selectedTextureBytes += size
        }

        var selectedModels: [URL] = []
        var selectedModelBytes: Int64 = 0
        for file in modelFiles {
            let size = fileSize(of: file)
            guard size > 0, size <= maximumModelBytes,
                  selectedModels.count < maximumModelCount,
                  selectedModelBytes + size <= maximumTotalModelBytes else { continue }
            selectedModels.append(file)
            selectedModelBytes += size
        }

        let textureIndex = makeTextureIndex(textureFiles)
        let placements = loadPlacements(from: root.appendingPathComponent("placements.json"))

        var loadedCount = 0
        var skippedCount = 0
        var appliedTextureCount = 0

        for (modelIndex, file) in selectedModels.enumerated() {
            do {
                let imported = try SCNScene(url: file, options: [
                    .checkConsistency: true,
                    .flattenScene: false
                ])
                let container = SCNNode()
                container.name = "externalAsset_\(file.deletingPathExtension().lastPathComponent)"
                for child in imported.rootNode.childNodes {
                    container.addChildNode(child.clone())
                }
                guard !container.childNodes.isEmpty,
                      countNodes(in: container) <= maximumModelNodes else {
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

        skippedCount += max(0, modelFiles.count - selectedModels.count)
        return KinoExternalAssetLoadResult(
            modelsLoaded: loadedCount,
            texturesFound: textureFiles.count,
            texturesApplied: appliedTextureCount,
            texturesSkipped: max(0, discoveredTextures.count - textureFiles.count),
            modelsSkipped: skippedCount
        )
    }

    private static func fileSize(of url: URL) -> Int64 {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        return Int64(size)
    }

    private static func countNodes(in root: SCNNode) -> Int {
        var count = 0
        root.enumerateChildNodes { _, stop in
            count += 1
            if count > maximumModelNodes { stop.pointee = true }
        }
        return count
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

    /// Matches PBR image suffixes to a material name, e.g. brick_normal.png to "brick".
    /// Images without a recognized suffix are treated as diffuse/albedo maps.
    private static func makeTextureIndex(_ files: [URL]) -> [String: TextureSet] {
        var index: [String: TextureSet] = [:]
        let suffixes: [(String, String)] = [
            ("_base_color", "diffuse"), ("_basecolor", "diffuse"),
            ("_albedo", "diffuse"), ("_diffuse", "diffuse"), ("_color", "diffuse"),
            ("_normalmap", "normal"), ("_normal", "normal"),
            ("_roughness", "roughness"), ("_rough", "roughness"),
            ("_metalness", "metalness"), ("_metallic", "metalness"), ("_metal", "metalness")
        ]

        for file in files {
            let stem = file.deletingPathExtension().lastPathComponent.lowercased()
                .replacingOccurrences(of: " ", with: "_")
                .replacingOccurrences(of: "-", with: "_")
            var base = stem
            var channel = "diffuse"
            if let match = suffixes.first(where: { stem.hasSuffix($0.0) }) {
                base = String(stem.dropLast(match.0.count))
                channel = match.1
            }
            guard !base.isEmpty else { continue }
            var set = index[base] ?? TextureSet()
            switch channel {
            case "normal": set.normal = file
            case "roughness": set.roughness = file
            case "metalness": set.metalness = file
            default: set.diffuse = file
            }
            index[base] = set
        }
        return index
    }

    private static func applyMatchingTextures(in root: SCNNode, index: [String: TextureSet]) -> Int {
        guard !index.isEmpty else { return 0 }
        var applied = 0
        root.enumerateChildNodes { node, _ in
            guard let materials = node.geometry?.materials else { return }
            for material in materials {
                guard let name = material.name?.lowercased(), !name.isEmpty else { continue }
                let key = name.replacingOccurrences(of: " ", with: "_")
                    .replacingOccurrences(of: "-", with: "_")
                guard let textures = index[key] else { continue }
                if let url = textures.diffuse { material.diffuse.contents = url; applied += 1 }
                if let url = textures.normal { material.normal.contents = url; applied += 1 }
                if let url = textures.roughness { material.roughness.contents = url; applied += 1 }
                if let url = textures.metalness { material.metalness.contents = url; applied += 1 }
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
