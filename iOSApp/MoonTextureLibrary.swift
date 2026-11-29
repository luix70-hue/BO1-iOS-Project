import SceneKit
import UIKit

/// PBR material loader for the original Moon-inspired 1K texture set.
/// Attach these materials to Moon scene geometry by using descriptive node names.
enum MoonTextureLibrary {
    private struct TextureSet {
        let key: String
        let albedo: String
        let normal: String
        let roughness: String
    }

    private static let sets: [TextureSet] = [
        .init(key: "aluminum", albedo: "moon_brushed_aluminum_albedo", normal: "moon_brushed_aluminum_normal", roughness: "moon_brushed_aluminum_roughness"),
        .init(key: "diamond", albedo: "moon_diamond_plate_albedo", normal: "moon_diamond_plate_normal", roughness: "moon_diamond_plate_roughness"),
        .init(key: "grate", albedo: "moon_metal_grate_albedo", normal: "moon_metal_grate_normal", roughness: "moon_metal_grate_roughness"),
        .init(key: "floor", albedo: "moon_floor_panels_albedo", normal: "moon_floor_panels_normal", roughness: "moon_floor_panels_roughness"),
        .init(key: "regolith", albedo: "moon_lunar_regolith_albedo", normal: "moon_lunar_regolith_normal", roughness: "moon_lunar_regolith_roughness"),
        .init(key: "rock", albedo: "moon_lunar_rock_albedo", normal: "moon_lunar_rock_normal", roughness: "moon_lunar_rock_roughness"),
        .init(key: "pipe", albedo: "moon_industrial_pipes_albedo", normal: "moon_industrial_pipes_normal", roughness: "moon_industrial_pipes_roughness"),
        .init(key: "hazard", albedo: "moon_hazard_stripes_albedo", normal: "moon_hazard_stripes_normal", roughness: "moon_hazard_stripes_roughness")
    ]

    /// Applies a named Moon material to geometry. Returns false if its files are not installed.
    @discardableResult
    static func apply(to geometry: SCNGeometry, named nodeName: String,
                      repeatCount: Float = 1) -> Bool {
        let name = nodeName.lowercased()
        guard let set = sets.first(where: { name.contains($0.key) }),
              let albedo = image(named: set.albedo),
              let normal = image(named: set.normal),
              let roughness = image(named: set.roughness) else {
            return false
        }

        let material = geometry.firstMaterial ?? SCNMaterial()
        material.diffuse.contents = albedo
        material.normal.contents = normal
        material.roughness.contents = roughness
        material.lightingModel = .physicallyBased
        material.metalness.contents = name.contains("aluminum") || name.contains("diamond") || name.contains("grate") || name.contains("pipe") ? 0.72 : 0.05
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .repeat
        material.normal.wrapS = .repeat
        material.normal.wrapT = .repeat
        material.roughness.wrapS = .repeat
        material.roughness.wrapT = .repeat
        for property in [material.diffuse, material.normal, material.roughness] {
            property.mipFilter = .linear
            property.minificationFilter = .linear
            property.magnificationFilter = .linear
            property.contentsTransform = SCNMatrix4MakeScale(repeatCount, repeatCount, 1)
        }
        if geometry.firstMaterial == nil {
            geometry.firstMaterial = material
        }
        return true
    }

    private static func image(named name: String) -> UIImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png",
                                        subdirectory: "MoonTextures") else {
            return nil
        }
        return UIImage(contentsOfFile: url.path)
    }
}
