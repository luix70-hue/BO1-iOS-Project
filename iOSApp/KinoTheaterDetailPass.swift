import SceneKit
import UIKit

/// Adds original theater craftsmanship details to the procedural Kino scene.
/// Kept separate from the main scene builder so it can be tuned independently.
enum KinoTheaterDetailPass {
    static func add(to root: SCNNode) {
        addCurtainFolds(to: root)
        addProsceniumColumns(to: root)
        addStageTrim(to: root)
        addWallMedallions(to: root)
    }

    private static func addCurtainFolds(to root: SCNNode) {
        // Rounded folds give the red stage curtain depth instead of a flat slab.
        for index in 0..<19 {
            let x = Float(index - 9) * 0.67
            let fold = SCNNode(geometry: SCNCylinder(radius: 0.105, height: 6.0))
            fold.name = "kinoCurtainFold_\(index)"
            fold.position = SCNVector3(x, 4.05, -12.43)
            fold.geometry?.firstMaterial = makeMaterial(
                index.isMultiple(of: 2)
                    ? UIColor(red: 0.23, green: 0.012, blue: 0.025, alpha: 1)
                    : UIColor(red: 0.42, green: 0.018, blue: 0.035, alpha: 1),
                roughness: 0.96
            )
            root.addChildNode(fold)
        }

        let valance = SCNNode(geometry: SCNCylinder(radius: 0.22, height: 12.8))
        valance.name = "kinoCurtainValance"
        valance.position = SCNVector3(0, 7.35, -12.35)
        valance.eulerAngles.z = .pi / 2
        valance.geometry?.firstMaterial = makeMaterial(
            UIColor(red: 0.30, green: 0.014, blue: 0.03, alpha: 1),
            roughness: 0.95
        )
        root.addChildNode(valance)
    }

    private static func addProsceniumColumns(to root: SCNNode) {
        for side: Float in [-1, 1] {
            let column = SCNNode(geometry: SCNCylinder(radius: 0.22, height: 7.25))
            column.name = "kinoOrnateStageColumn_\(side)"
            column.position = SCNVector3(side * 6.85, 4.0, -11.55)
            column.geometry?.firstMaterial = makeMaterial(
                UIColor(red: 0.42, green: 0.27, blue: 0.15, alpha: 1),
                roughness: 0.72,
                metalness: 0.18
            )
            root.addChildNode(column)

            for ringIndex in 0..<3 {
                let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.24, pipeRadius: 0.055))
                ring.name = "kinoColumnRing_\(side)_\(ringIndex)"
                ring.position = SCNVector3(side * 6.85, 1.0 + Float(ringIndex) * 3.0, -11.55)
                ring.eulerAngles.x = .pi / 2
                ring.geometry?.firstMaterial = makeMaterial(
                    UIColor(red: 0.68, green: 0.48, blue: 0.24, alpha: 1),
                    roughness: 0.48,
                    metalness: 0.42
                )
                root.addChildNode(ring)
            }
        }
    }

    private static func addStageTrim(to root: SCNNode) {
        let lowerTrim = SCNNode(geometry: SCNBox(width: 13.2, height: 0.16, length: 0.18, chamferRadius: 0.045))
        lowerTrim.name = "kinoStageBrassLowerTrim"
        lowerTrim.position = SCNVector3(0, 0.92, -8.0)
        lowerTrim.geometry?.firstMaterial = makeMaterial(
            UIColor(red: 0.62, green: 0.40, blue: 0.18, alpha: 1),
            roughness: 0.55,
            metalness: 0.36
        )
        root.addChildNode(lowerTrim)

        let upperTrim = SCNNode(geometry: SCNBox(width: 13.0, height: 0.10, length: 0.16, chamferRadius: 0.035))
        upperTrim.name = "kinoStageBrassUpperTrim"
        upperTrim.position = SCNVector3(0, 1.02, -12.0)
        upperTrim.geometry?.firstMaterial = makeMaterial(
            UIColor(red: 0.70, green: 0.49, blue: 0.25, alpha: 1),
            roughness: 0.5,
            metalness: 0.4
        )
        root.addChildNode(upperTrim)
    }

    private static func addWallMedallions(to root: SCNNode) {
        for side: Float in [-1, 1] {
            for index in 0..<4 {
                let z = Float(index) * 5.0 - 8.0
                let plate = SCNNode(geometry: SCNCylinder(radius: 0.34, height: 0.10))
                plate.name = "kinoWallMedallion_\(side)_\(index)"
                plate.position = SCNVector3(side * 10.38, 6.1, z)
                plate.eulerAngles.z = .pi / 2
                plate.geometry?.firstMaterial = makeMaterial(
                    UIColor(red: 0.49, green: 0.32, blue: 0.18, alpha: 1),
                    roughness: 0.62,
                    metalness: 0.24
                )
                root.addChildNode(plate)

                let center = SCNNode(geometry: SCNSphere(radius: 0.12))
                center.name = "kinoWallMedallionCenter_\(side)_\(index)"
                center.position = SCNVector3(side * 10.30, 6.1, z)
                center.geometry?.firstMaterial = makeMaterial(
                    UIColor(red: 0.72, green: 0.51, blue: 0.27, alpha: 1),
                    roughness: 0.52,
                    metalness: 0.3
                )
                root.addChildNode(center)
            }
        }
    }

    private static func makeMaterial(
        _ color: UIColor,
        roughness: CGFloat,
        metalness: CGFloat = 0.05
    ) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .physicallyBased
        material.roughness.contents = roughness
        material.metalness.contents = metalness
        material.specular.contents = UIColor(white: 0.16, alpha: 1)
        return material
    }
}
