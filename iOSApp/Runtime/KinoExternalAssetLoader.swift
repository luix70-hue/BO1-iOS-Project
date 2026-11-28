import Foundation
import SceneKit

struct KinoExternalAssetLoadResult {
    let modelsLoaded: Int
    let texturesFound: Int
}

/// Loads user-provided interchange models into the existing Kino prototype scene.
/// This intentionally does not decode proprietary Call of Duty .ff or .ipak packages.
enum KinoExternalAssetLoader {
    static func load(from root: URL, into scene: SCNScene) throws -> KinoExternalAssetLoadResult {
        let mapsURL = root.appendingPathComponent("maps", isDirectory: true)
        let texturesURL = root.appendingPathComponent("textures", isDirectory: true)
        let supportedModels: Set<String> = ["obj", "dae", "usdz"]
        let supportedTextures: Set<String> = ["png", "jpg", "jpeg", "tif", "tiff"]

        let modelFiles = try files(in: mapsURL).filter {
            supportedModels.contains($0.pathExtension.lowercased())
        }
        let textureFiles = (try? files(in: texturesURL))?.filter {
            supportedTextures.contains($0.pathExtension.lowercased()
        } ?? []

        var loadedCount = 0
        for file in modelFiles {
            let imported = try SCNScene(url: file, options: [
                .checkConsistency: true,
                .flattenScene: false
            ])
            let container = SCNNode()
            container.name = "externalAsset_\(file.deletingPathExtension().lastPathComponent)"
            for child in imported.rootNode.childNodes {
                container.addChildNode(child.clone())
            }
            guard !container.childNodes.isEmpty else { continue }
            scene.rootNode.addChildNode(container)
            loadedCount += 1
        }

        // Texture files are counted here; model materials can resolve their own
        // relative texture references. Standalone textures are not force-applied
        // to procedural Kino geometry because no material mapping was supplied.
        return KinoExternalAssetLoadResult(
            modelsLoaded: loadedCount,
            texturesFound: textureFiles.count
        )
    }

    private static func files(in directory: URL) throws -> [URL] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else { return [] }
        return try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ).filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
    }
}
