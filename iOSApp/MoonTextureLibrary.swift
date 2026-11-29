import SceneKit
import UIKit

/// Loads the generated Moon / Area 51 PBR textures from the app bundle.
/// Texture files are stored flat in Resources/MoonTextures and named:
/// <Material>_<Albedo|Normal|Roughness>_1K.png
enum MoonTextureLibrary {
    private struct TextureSet {
        let key: String
        let fileStem: String
        let metalness: CGFloat
    }

    private static let sets: [TextureSet] = [
        .init(key: "concrete", fileStem: "Concrete_Cracked", metalness: 0.02),
        .init(key: "bunker", fileStem: "Concrete_Bunker_Marking", metalness: 0.02),
        .init(key: "airforce", fileStem: "Airforce_Concrete_Sign", metalness: 0.02),
        .init(key: "arrow", fileStem: "Painted_Concrete_Arrow", metalness: 0.02),
        .init(key: "corrugated", fileStem: "Corrugated_Hangar_Metal", metalness: 0.68),
        .init(key: "rust", fileStem: "Corrugated_Rusted_Metal", metalness: 0.58),
        .init(key: "steel", fileStem: "Rusty_Steel_Panel", metalness: 0.72),
        .init(key: "door", fileStem: "Armored_Metal_Door", metalness: 0.78),
        .init(key: "blast", fileStem: "Blast_Door", metalness: 0.78),
        .init(key: "chain", fileStem: "Chainlink_Fence", metalness: 0.65),
        .init(key: "fence", fileStem: "Chainlink_Fence", metalness: 0.65),
        .init(key: "crate", fileStem: "Military_Crate", metalness: 0.08),
        .init(key: "wood", fileStem: "Wooden_Supply_Crate", metalness: 0.02),
        .init(key: "olive", fileStem: "Olive_Military_Panel", metalness: 0.32),
        .init(key: "restricted", fileStem: "Area51_Restricted_Sign", metalness: 0.04),
        .init(key: "authorized", fileStem: "Authorized_Area_Sign", metalness: 0.04),
        .init(key: "sign", fileStem: "Area51_Restricted_Sign", metalness: 0.04),
        .init(key: "regolith", fileStem: "Desert_Gravel", metalness: 0.0),
        .init(key: "gravel", fileStem: "Desert_Gravel", metalness: 0.0),
        .init(key: "soil", fileStem: "Desert_Soil", metalness: 0.0),
        .init(key: "sand", fileStem: "Dry_Desert_Sand", metalness: 0.0),
        .init(key: "diamond", fileStem: "Diamond_Plate", metalness: 0.78),
        .init(key: "hazard", fileStem: "Hazard_Stripe_Panel", metalness: 0.24),
        .init(key: "yellow", fileStem: "Yellow_Black_Hazard", metalness: 0.24),
        .init(key: "voltage", fileStem: "High_Voltage_Warning", metalness: 0.08),
        .init(key: "vent", fileStem: "Industrial_Vent", metalness: 0.68),
        .init(key: "pipe", fileStem: "Fuel_Pipe_Panel", metalness: 0.72)
    ]

    /// Applies the closest matching Area 51 material based on a geometry/node name.
    /// Returns false if no matching material or any required texture is missing.
    @discardableResult
    static func apply(to geometry: SCNGeometry, named nodeName: String,
                      repeatCount: Float = 1) -> Bool {
        let normalizedName = nodeName.lowercased()
        guard let set = sets.first(where: { normalizedName.contains($0.key) }),
              let albedo = image(stem: set.fileStem, channel: "Albedo"),
              let normal = image(stem: set.fileStem, channel: "Normal"),
              let roughness = image(stem: set.fileStem, channel: "Roughness") else {
            return false
        }

        let material = geometry.firstMaterial ?? SCNMaterial()
        material.diffuse.contents = albedo
        material.normal.contents = normal
        material.roughness.contents = roughness
        material.metalness.contents = set.metalness
        material.lightingModel = .physicallyBased
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .repeat
        material.normal.wrapS = .repeat
        material.normal.wrapT = .repeat
        material.roughness.wrapS = .repeat
        material.roughness.wrapT = .repeat

        let scale = max(1, CGFloat(repeatCount))
        let transform = SCNMatrix4MakeScale(Float(scale), Float(scale), 1)
        for property in [material.diffuse, material.normal, material.roughness] {
            property.mipFilter = .linear
            property.minificationFilter = .linear
            property.magnificationFilter = .linear
            property.contentsTransform = transform
        }

        if geometry.firstMaterial == nil {
            geometry.firstMaterial = material
        }
        return true
    }

    private static func image(stem: String, channel: String) -> UIImage? {
        let resourceName = "\(stem)_\(channel)_1K"
        guard let url = Bundle.main.url(forResource: resourceName,
                                        withExtension: "png",
                                        subdirectory: "MoonTextures") else {
            return nil
        }
        return UIImage(contentsOfFile: url.path)
    }
}
