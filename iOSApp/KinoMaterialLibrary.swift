import UIKit
import SceneKit

/// Loads project-authored PBR textures from the bundled KinoTextures folder.
/// Procedural materials remain as a fallback if a PNG is missing.
enum KinoMaterialLibrary {
    private enum Surface {
        case plaster, stone, velvet, wood, metal
    }

    private static func texture(_ file: String) -> UIImage? {
        let folder = Bundle.main.url(forResource: "KinoTextures", withExtension: nil)
        let url = folder?.appendingPathComponent(file)
        guard let url else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    private static func surface(for name: String) -> Surface {
        if name.contains("seat") || name.contains("curtain") || name.contains("carpet") || name.contains("stagewing") {
            return .velvet
        }
        if name.contains("crate") || name.contains("stage") || name.contains("wood") {
            return .wood
        }
        if name.contains("lamp") || name.contains("rail") || name.contains("baluster") || name.contains("metal") {
            return .metal
        }
        if name.contains("wall") || name.contains("facade") || name.contains("pilaster") || name.contains("arch") || name.contains("column") {
            return .plaster
        }
        return .stone
    }

    static func apply(to scene: SCNScene) {
        func applyRecursively(_ node: SCNNode) {
            if let geometry = node.geometry {
                let name = (node.name ?? "").lowercased()
                let surface = surface(for: name)
                let baseColor: UIImage?
                let normal: UIImage?
                let roughnessMap: UIImage?
                let ao: UIImage?
                let roughness: CGFloat

                switch surface {
                case .plaster:
                    baseColor = texture("Kino_Plaster_BaseColor.png")
                    normal = texture("Kino_Plaster_Normal.png")
                    roughnessMap = texture("Kino_Plaster_Roughness.png")
                    ao = texture("Kino_Plaster_AO.png")
                    roughness = 0.92
                case .stone:
                    baseColor = texture("Kino_Stone_BaseColor.png")
                    normal = nil
                    roughnessMap = nil
                    ao = nil
                    roughness = 0.88
                case .velvet:
                    baseColor = texture("Kino_Velvet_BaseColor.png")
                    normal = nil
                    roughnessMap = nil
                    ao = nil
                    roughness = 0.94
                case .wood:
                    baseColor = nil
                    normal = nil
                    roughnessMap = nil
                    ao = nil
                    roughness = 0.80
                case .metal:
                    baseColor = texture("Kino_RustedMetal_BaseColor.png")
                    normal = nil
                    roughnessMap = nil
                    ao = nil
                    roughness = 0.58
                }

                let isEmissiveFixture = name.contains("lamp") || name.contains("sconce") ||
                    name.contains("chandelier") || name.contains("footlight") || name.contains("stud")
                if !isEmissiveFixture {
                    for material in geometry.materials {
                        if let baseColor {
                            material.diffuse.contents = baseColor
                            material.diffuse.wrapS = .repeat
                            material.diffuse.wrapT = .repeat
                            material.diffuse.contentsTransform = SCNMatrix4MakeScale(2, 2, 1)
                        }
                        if let normal { material.normal.contents = normal }
                        if let roughnessMap { material.roughness.contents = roughnessMap }
                        if let ao { material.ambientOcclusion.contents = ao }
                        if surface == .metal {
                            material.metalness.contents = 0.28
                        } else {
                            material.metalness.contents = 0.04
                        }
                        if roughnessMap == nil { material.roughness.contents = roughness }
                        material.lightingModel = .physicallyBased
                    }
                }
            }
            for child in node.childNodes { applyRecursively(child) }
        }
        applyRecursively(scene.rootNode)
    }
}
