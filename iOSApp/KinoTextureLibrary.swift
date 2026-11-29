import SceneKit
import UIKit

/// Loads the original project-provided Kino surface images from the app bundle.
enum KinoTextureLibrary {
    private static let files: [(contains: String, file: String)] = [
        ("floor", "06_muro_concreto_descascarado"),
        ("backWall", "02_pared_yeso_ladrillo_oxidado"),
        ("leftWall", "06_muro_concreto_descascarado"),
        ("rightWall", "06_muro_concreto_descascarado"),
        ("curtain", "04_cortina_terciopelo_roja_rasgada"),
        ("stage", "07_tablones_madera_vieja"),
        ("stageWing", "04_cortina_terciopelo_roja_rasgada"),
        ("wallPanel", "05_tapiz_damasco_rojo"),
        ("balcony", "01_tapiz_teatro_desgastado"),
        ("centerCarpet", "05_tapiz_damasco_rojo")
    ]

    static func apply(to geometry: SCNGeometry, named nodeName: String) {
        guard let entry = files.first(where: { nodeName.hasPrefix($0.contains) }),
              let url = Bundle.main.url(
                forResource: entry.file,
                withExtension: "png",
                subdirectory: "KinoTextures"
              ),
              let image = UIImage(contentsOfFile: url.path),
              let material = geometry.firstMaterial else {
            return
        }

        material.diffuse.contents = image
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .repeat
        material.diffuse.mipFilter = .linear
        material.diffuse.minificationFilter = .linear
        material.diffuse.magnificationFilter = .linear
        material.roughness.contents = 0.82
    }
}
