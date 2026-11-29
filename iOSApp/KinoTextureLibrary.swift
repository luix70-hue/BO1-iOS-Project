import SceneKit
import UIKit

/// Loads project-provided Kino surface images from the app bundle.
enum KinoTextureLibrary {
    private static let files: [(contains: String, file: String)] = [
        ("centerCarpet", "05_tapiz_damasco_rojo"),
        ("velvetSeat", "04_cortina_terciopelo_roja_rasgada"),
        ("marbleFloorTile", "01_tapiz_teatro_desgastado"),
        ("ceilingRib", "06_muro_concreto_descascarado"),
        ("baluster", "07_tablones_madera_vieja"),
        ("backWall", "02_pared_yeso_ladrillo_oxidado"),
        ("leftWall", "06_muro_concreto_descascarado"),
        ("rightWall", "06_muro_concreto_descascarado"),
        ("wallPanel", "05_tapiz_damasco_rojo"),
        ("curtain", "04_cortina_terciopelo_roja_rasgada"),
        ("stageWing", "04_cortina_terciopelo_roja_rasgada"),
        ("stage", "07_tablones_madera_vieja"),
        ("floor", "01_tapiz_teatro_desgastado"),
        ("counter", "07_tablones_madera_vieja"),
        ("crate", "03_madera_barricadas_oscura"),
        ("barricade", "03_madera_barricadas_oscura"),
        ("balcony", "01_tapiz_teatro_desgastado"),
        ("connector", "06_muro_concreto_descascarado"),
        ("corridor", "02_pared_yeso_ladrillo_oxidado"),
        ("north", "02_pared_yeso_ladrillo_oxidado"),
        ("south", "02_pared_yeso_ladrillo_oxidado"),
        ("east", "02_pared_yeso_ladrillo_oxidado"),
        ("west", "02_pared_yeso_ladrillo_oxidado"),
        ("wall", "02_pared_yeso_ladrillo_oxidado")
    ]

    static func apply(to geometry: SCNGeometry, named nodeName: String) {
        let lowercased = nodeName.lowercased()
        guard let entry = files.first(where: {
            lowercased.contains($0.contains.lowercased())
        }),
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

        // Tile the surface artwork across large theater pieces instead of
        // stretching one image over an entire wall or floor section.
        let repeatX: Float
        let repeatY: Float
        if lowercased.contains("floor") || lowercased.contains("carpet") {
            repeatX = 3.0
            repeatY = 5.0
        } else if lowercased.contains("curtain") || lowercased.contains("stagewing") {
            repeatX = 2.0
            repeatY = 2.0
        } else {
            repeatX = 3.0
            repeatY = 2.0
        }
        material.diffuse.contentsTransform = SCNMatrix4MakeScale(repeatX, repeatY, 1)
        material.lightingModel = .physicallyBased
        material.roughness.contents = 0.9
        material.metalness.contents = 0.03
        material.specular.contents = UIColor(white: 0.12, alpha: 1)
    }
}
