import SwiftUI
import SceneKit
import UIKit
import BO1Core

/// Lightweight, original low-poly 3D environments for the non-Kino map selection.
/// These are themed prototype spaces, not extracted or exact BO1 map recreations.
struct LowPolyMap3DView: View {
    let map: ZombiesMapDefinition
    @Environment(\.dismiss) private var dismiss
    private var scene: SCNScene { LowPolyMapScene.make(mapID: map.id) }

    var body: some View {
        let world = scene
        ZStack(alignment: .top) {
            SceneView(scene: world,
                      pointOfView: world.rootNode.childNode(withName: "mapCamera", recursively: true),
                      options: [.allowsCameraControl, .autoenablesDefaultLighting])
                .ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { dismiss() } label: {
                        Label("MAPAS", systemImage: "chevron.left")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(map.displayName.uppercased())
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .lineLimit(1)
                        Text("ESCENARIO 3D · LOW POLY")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(.orange)
                    }
                    .foregroundStyle(.white)
                }
                .padding(.horizontal, 18).padding(.vertical, 14)
                .background(.black.opacity(0.72))
                Spacer()
                HStack {
                    Label("3D OPTIMIZADO", systemImage: "cube")
                    Spacer()
                    Text("ARRASTRA PARA EXPLORAR")
                }
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.85))
                .padding(12).background(.black.opacity(0.65))
            }
        }
        .preferredColorScheme(.dark)
    }
}

enum LowPolyMapScene {
    private struct Theme {
        let floor: UIColor
        let wall: UIColor
        let accent: UIColor
        let sky: UIColor
    }

    static func make(mapID: String) -> SCNScene {
        let theme = palette(mapID)
        let scene = SCNScene()
        scene.background.contents = theme.sky
        scene.fogColor = theme.sky
        scene.fogStartDistance = 22
        scene.fogEndDistance = 55
        let root = scene.rootNode

        addBox(root, "ground", SCNVector3(0, -0.3, 0), SCNVector3(34, 0.6, 38), theme.floor)
        addBox(root, "rearBoundary", SCNVector3(0, 3.5, -18), SCNVector3(34, 7, 0.7), theme.wall)
        addBox(root, "leftBoundary", SCNVector3(-17, 3.5, 0), SCNVector3(0.7, 7, 38), theme.wall)
        addBox(root, "rightBoundary", SCNVector3(17, 3.5, 0), SCNVector3(0.7, 7, 38), theme.wall)

        // Modular low-poly structures and walkable-looking lanes.
        for i in 0..<6 {
            let x = Float(i % 3 - 1) * 9
            let z = Float(i / 3) * -8 - 1
            addBox(root, "cover_\(i)", SCNVector3(x, 1.15, z),
                   SCNVector3(4.2, 2.3, 3.2), i.isMultiple(of: 2) ? theme.wall : theme.accent)
            addBox(root, "trim_\(i)", SCNVector3(x, 2.35, z),
                   SCNVector3(4.35, 0.18, 3.35), theme.accent)
        }

        // Map-specific silhouettes, kept deliberately inexpensive.
        switch mapID {
        case "moon":
            for i in 0..<4 {
                let x = Float(i - 2) * 5
                addCylinder(root, "lunarDome_\(i)", SCNVector3(x, 1.7, -9), 2.0, 3.4, theme.accent)
            }
            addBox(root, "airlock", SCNVector3(0, 2.0, -15), SCNVector3(8, 4, 2), theme.wall)
        case "ascension":
            addCylinder(root, "rocketBase", SCNVector3(0, 2.8, -12), 2.2, 5.6, theme.accent)
            addCone(root, "rocketTip", SCNVector3(0, 6.1, -12), 2.2, 3.0, theme.wall)
            for x: Float in [-8, 8] { addBox(root, "launchTower_\(x)", SCNVector3(x, 3, -12), SCNVector3(1.4, 6, 1.4), theme.wall) }
        case "five":
            addBox(root, "pentagonCore", SCNVector3(0, 2, -13), SCNVector3(12, 4, 3), theme.accent)
            for x: Float in [-7, 7] { addCylinder(root, "column_\(x)", SCNVector3(x, 2.5, -7), 0.8, 5, theme.wall) }
        case "call-of-the-dead":
            addBox(root, "shipHull", SCNVector3(0, 1.5, -12), SCNVector3(15, 3, 5), theme.wall)
            for x: Float in [-5, 0, 5] { addCylinder(root, "mast_\(x)", SCNVector3(x, 5, -12), 0.22, 7, theme.accent) }
        case "shangri-la":
            addBox(root, "temple", SCNVector3(0, 2, -13), SCNVector3(10, 4, 5), theme.accent)
            for x: Float in [-6, 6] { addBox(root, "templePillar_\(x)", SCNVector3(x, 2, -8), SCNVector3(1.1, 4, 1.1), theme.wall) }
        case "shi-no-numa":
            for i in 0..<7 {
                let x = Float((i * 7) % 15 - 7)
                let z = Float((i * 11) % 23 - 10)
                addCylinder(root, "swampTree_\(i)", SCNVector3(x, 3, z), 0.35, 6, theme.wall)
                addSphere(root, "canopy_\(i)", SCNVector3(x, 6.2, z), 1.8, theme.accent)
            }
        case "verruckt":
            for x: Float in [-11, -5, 5, 11] {
                addBox(root, "asylumWing_\(x)", SCNVector3(x, 2.5, -10), SCNVector3(3, 5, 10), theme.wall)
            }
        case "der-riese":
            addBox(root, "factoryBlock", SCNVector3(0, 3, -14), SCNVector3(13, 6, 5), theme.wall)
            for x: Float in [-5, 0, 5] { addCylinder(root, "smokestack_\(x)", SCNVector3(x, 7, -14), 0.8, 5, theme.accent) }
        case "nacht-der-untoten":
            addBox(root, "bunker", SCNVector3(0, 2, -14), SCNVector3(12, 4, 4), theme.wall)
            addBox(root, "bunkerDoor", SCNVector3(0, 1.4, -11.8), SCNVector3(3, 2.8, 0.25), theme.accent)
        default:
            addBox(root, "centralRuins", SCNVector3(0, 2, -13), SCNVector3(11, 4, 4), theme.accent)
        }

        // ULTRA detail pass shared by every map: tiled floors, layered trim,
        // architectural ribs, framed openings, props and map-specific dressing.
        addUltraDetail(root, mapID: mapID, theme: theme)

        // Simple perimeter lights; no expensive dynamic shadows on this tier.
        for x: Float in [-13, -7, 7, 13] {
            let lamp = SCNNode(geometry: SCNSphere(radius: 0.25))
            lamp.position = SCNVector3(x, 5.2, -2)
            lamp.geometry?.firstMaterial = material(UIColor(red: 1, green: 0.62, blue: 0.25, alpha: 1), emissive: true)
            root.addChildNode(lamp)
        }

        let ambient = SCNNode()
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.intensity = 650
        ambientLight.color = UIColor(white: 0.72, alpha: 1)
        ambient.light = ambientLight
        root.addChildNode(ambient)

        let key = SCNNode()
        let light = SCNLight()
        light.type = .directional
        light.intensity = 950
        light.castsShadow = true
        light.shadowRadius = 4
        light.shadowSampleCount = 4
        light.shadowMapSize = CGSize(width: 1024, height: 1024)
        light.color = UIColor(white: 1, alpha: 1)
        key.light = light
        key.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 4, 0)
        root.addChildNode(key)

        let camera = SCNCamera()
        camera.fieldOfView = 68
        camera.wantsHDR = true
        camera.bloomIntensity = 0.14
        camera.bloomThreshold = 1.25
        camera.zNear = 0.1
        camera.zFar = 90
        let cameraNode = SCNNode()
        cameraNode.name = "mapCamera"
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 2.4, 14)
        cameraNode.eulerAngles = SCNVector3(-0.16, 0, 0)
        root.addChildNode(cameraNode)
        return scene
    }

    private static func addUltraDetail(_ root: SCNNode, mapID: String, theme: Theme) {
        let brass = UIColor(red: 0.66, green: 0.47, blue: 0.24, alpha: 1)
        let dark = UIColor(red: 0.055, green: 0.06, blue: 0.065, alpha: 1)
        let glow = UIColor(red: 1.0, green: 0.55, blue: 0.20, alpha: 1)

        // Floor inlays and long seams give the arena scale and readable lanes.
        for i in -4...4 {
            let offset = Float(i) * 3.6
            addBox(root, "floorInlayX_\(i)", SCNVector3(offset, 0.012, 0),
                   SCNVector3(0.055, 0.025, 35), dark)
            addBox(root, "floorInlayZ_\(i)", SCNVector3(0, 0.014, offset),
                   SCNVector3(33, 0.028, 0.055), brass)
        }

        // Wall pilasters, upper cornice and reinforced corner structure.
        for side: Float in [-1, 1] {
            for index in 0..<5 {
                let z = Float(index) * -7.0 - 2.0
                addBox(root, "pilaster_\(side)_\(index)",
                       SCNVector3(side * 16.35, 3.5, z),
                       SCNVector3(0.42, 7.0, 0.72), brass)
                addBox(root, "pilasterCap_\(side)_\(index)",
                       SCNVector3(side * 16.1, 6.95, z),
                       SCNVector3(0.9, 0.22, 1.05), theme.accent)
            }
            addBox(root, "upperWallTrim_\(side)", SCNVector3(side * 16.45, 6.7, 0),
                   SCNVector3(0.22, 0.18, 35), brass)
        }

        // Recessed industrial ceiling ribs and warm practical fixtures.
        for index in 0..<7 {
            let z = Float(index) * -5.2 - 1.0
            addBox(root, "ceilingBeam_\(index)", SCNVector3(0, 6.85, z),
                   SCNVector3(33, 0.28, 0.38), dark)
            let fixture = SCNNode(geometry: SCNBox(width: 2.0, height: 0.12, length: 0.48, chamferRadius: 0.08))
            fixture.name = "ceilingFixture_\(index)"
            fixture.position = SCNVector3(0, 6.62, z)
            fixture.geometry?.firstMaterial = material(glow, emissive: true)
            root.addChildNode(fixture)
        }

        // Detailed cover props: bevel-like caps, metal bands and corner braces.
        for index in 0..<6 {
            let x = Float(index % 3 - 1) * 9
            let z = Float(index / 3) * -8 - 1
            addBox(root, "coverMetalBand_\(index)", SCNVector3(x, 1.45, z + 1.62),
                   SCNVector3(4.0, 0.16, 0.12), brass)
            for side: Float in [-1, 1] {
                addBox(root, "coverBrace_\(index)_\(side)",
                       SCNVector3(x + side * 1.85, 1.25, z - 1.62),
                       SCNVector3(0.16, 1.8, 0.12), dark)
            }
        }

        // Each location gets its own signature dressing and silhouette language.
        switch mapID {
        case "moon":
            for i in 0..<5 {
                let x = Float(i - 2) * 5.5
                addCylinder(root, "moonAirPipe_\(i)", SCNVector3(x, 0.45, -5), 0.16, 10, brass)
                addSphere(root, "moonWarningLight_\(i)", SCNVector3(x, 5.8, -5), 0.22, glow)
            }
            addBox(root, "moonObservationWindow", SCNVector3(0, 3.6, -17.45), SCNVector3(13, 3.1, 0.16), dark)
        case "ascension":
            for i in 0..<8 {
                let x = Float(i - 4) * 2.0
                addCylinder(root, "launchFuelLine_\(i)", SCNVector3(x, 1.5, -8), 0.09, 5.0, brass)
            }
            addBox(root, "launchControlPanel", SCNVector3(-7.8, 2.2, -5), SCNVector3(2.0, 2.8, 0.45), dark)
        case "five":
            for level in 0..<3 {
                let y = Float(level) * 1.25 + 1.0
                addBox(root, "pentagonGlassBand_\(level)", SCNVector3(0, y, -11.35), SCNVector3(10.5, 0.12, 0.12), brass)
            }
            for x: Float in [-5.5, 5.5] {
                addBox(root, "pentagonDoorFrame_\(x)", SCNVector3(x, 2.0, -9), SCNVector3(0.22, 4.0, 2.4), brass)
            }
        case "call-of-the-dead":
            for i in 0..<6 {
                let x = Float(i - 3) * 2.4
                addBox(root, "shipDeckRib_\(i)", SCNVector3(x, 0.2, -9), SCNVector3(0.12, 0.18, 12), brass)
            }
            for x: Float in [-6, 6] {
                addCylinder(root, "shipWinch_\(x)", SCNVector3(x, 1.0, -5), 0.8, 1.4, dark)
            }
        case "shangri-la":
            for side: Float in [-1, 1] {
                for level in 0..<4 {
                    addBox(root, "templeStep_\(side)_\(level)",
                           SCNVector3(side * (5.8 + Float(level) * 0.45), 0.22 + Float(level) * 0.28, -8.2),
                           SCNVector3(1.2, 0.42, 3.4), brass)
                }
            }
            for i in 0..<5 {
                addSphere(root, "templeTorch_\(i)", SCNVector3(Float(i - 2) * 3.2, 3.2, -10), 0.18, glow)
            }
        case "shi-no-numa":
            for i in 0..<9 {
                let x = Float((i * 5) % 17 - 8)
                let z = Float((i * 9) % 25 - 12)
                addBox(root, "swampBoardwalk_\(i)", SCNVector3(x, 0.12, z), SCNVector3(2.8, 0.18, 0.42), brass)
            }
            for i in 0..<5 {
                let x = Float(i - 2) * 5
                addCylinder(root, "swampReed_\(i)", SCNVector3(x, 1.3, -4), 0.055, 2.6, theme.accent)
            }
        case "verruckt":
            for side: Float in [-1, 1] {
                for i in 0..<4 {
                    let z = Float(i) * -4.0 - 3.0
                    addBox(root, "asylumWindowFrame_\(side)_\(i)", SCNVector3(side * 15.8, 3.4, z),
                           SCNVector3(0.24, 2.5, 1.6), brass)
                    addBox(root, "asylumWindowCross_\(side)_\(i)", SCNVector3(side * 15.62, 3.4, z),
                           SCNVector3(0.12, 0.12, 1.5), dark)
                }
            }
        case "der-riese":
            for i in 0..<7 {
                let x = Float(i - 3) * 2.1
                addCylinder(root, "factoryPipe_\(i)", SCNVector3(x, 2.0, -5), 0.14, 4.0, brass)
                addBox(root, "factoryWarningStripe_\(i)", SCNVector3(x, 0.8, -3.2), SCNVector3(0.9, 0.12, 0.12), theme.accent)
            }
        default:
            for i in 0..<5 {
                let x = Float(i - 2) * 3.0
                addBox(root, "bunkerReinforcement_\(i)", SCNVector3(x, 3.8, -15.8),
                       SCNVector3(0.22, 7.0, 0.32), brass)
            }
        }

        // PBR surface response across all maps: metallic trim and softened concrete.
        for node in root.childNodes where node.geometry != nil {
            guard let materials = node.geometry?.materials else { continue }
            for surface in materials {
                surface.lightingModel = .physicallyBased
                surface.roughness.contents = 0.72
                surface.metalness.contents = 0.12
            }
        }
    }

    private static func palette(_ id: String) -> Theme {
        switch id {
        case "moon": return Theme(floor: UIColor(white: 0.22, alpha: 1), wall: UIColor(white: 0.38, alpha: 1), accent: .lightGray, sky: UIColor(red: 0.015, green: 0.02, blue: 0.06, alpha: 1))
        case "ascension": return Theme(floor: UIColor(white: 0.23, alpha: 1), wall: UIColor(red: 0.28, green: 0.30, blue: 0.31, alpha: 1), accent: .orange, sky: UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1))
        case "five": return Theme(floor: UIColor(white: 0.18, alpha: 1), wall: UIColor(red: 0.28, green: 0.29, blue: 0.31, alpha: 1), accent: .systemRed, sky: UIColor(white: 0.025, alpha: 1))
        case "call-of-the-dead": return Theme(floor: UIColor(red: 0.20, green: 0.25, blue: 0.27, alpha: 1), wall: UIColor(white: 0.35, alpha: 1), accent: .systemTeal, sky: UIColor(red: 0.10, green: 0.14, blue: 0.18, alpha: 1))
        case "shangri-la": return Theme(floor: UIColor(red: 0.28, green: 0.22, blue: 0.14, alpha: 1), wall: UIColor(red: 0.40, green: 0.28, blue: 0.16, alpha: 1), accent: .systemGreen, sky: UIColor(red: 0.08, green: 0.12, blue: 0.07, alpha: 1))
        case "shi-no-numa": return Theme(floor: UIColor(red: 0.12, green: 0.17, blue: 0.12, alpha: 1), wall: UIColor(red: 0.22, green: 0.18, blue: 0.13, alpha: 1), accent: .systemGreen, sky: UIColor(red: 0.035, green: 0.07, blue: 0.045, alpha: 1))
        case "verruckt": return Theme(floor: UIColor(red: 0.20, green: 0.19, blue: 0.17, alpha: 1), wall: UIColor(red: 0.31, green: 0.29, blue: 0.25, alpha: 1), accent: .systemOrange, sky: UIColor(white: 0.045, alpha: 1))
        case "der-riese": return Theme(floor: UIColor(red: 0.20, green: 0.16, blue: 0.12, alpha: 1), wall: UIColor(red: 0.30, green: 0.22, blue: 0.15, alpha: 1), accent: .systemOrange, sky: UIColor(white: 0.04, alpha: 1))
        default: return Theme(floor: UIColor(red: 0.20, green: 0.18, blue: 0.16, alpha: 1), wall: UIColor(red: 0.29, green: 0.25, blue: 0.21, alpha: 1), accent: .systemOrange, sky: UIColor(white: 0.035, alpha: 1))
        }
    }

    private static func addBox(_ root: SCNNode, _ name: String, _ position: SCNVector3, _ size: SCNVector3, _ color: UIColor) {
        let geometry = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: 0.03)
        geometry.firstMaterial = material(color)
        let node = SCNNode(geometry: geometry)
        node.name = name
        node.position = position
        root.addChildNode(node)
    }
    private static func addCylinder(_ root: SCNNode, _ name: String, _ position: SCNVector3, _ radius: CGFloat, _ height: CGFloat, _ color: UIColor) {
        let node = SCNNode(geometry: SCNCylinder(radius: radius, height: height))
        node.name = name
        node.position = position
        node.geometry?.firstMaterial = material(color)
        root.addChildNode(node)
    }
    private static func addCone(_ root: SCNNode, _ name: String, _ position: SCNVector3, _ bottom: CGFloat, _ height: CGFloat, _ color: UIColor) {
        let node = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: bottom, height: height))
        node.name = name
        node.position = position
        node.geometry?.firstMaterial = material(color)
        root.addChildNode(node)
    }
    private static func addSphere(_ root: SCNNode, _ name: String, _ position: SCNVector3, _ radius: CGFloat, _ color: UIColor) {
        let node = SCNNode(geometry: SCNSphere(radius: radius))
        node.name = name
        node.position = position
        node.geometry?.firstMaterial = material(color)
        root.addChildNode(node)
    }
    private static func material(_ color: UIColor, emissive: Bool = false) -> SCNMaterial {
        let value = SCNMaterial()
        value.diffuse.contents = color
        value.emission.contents = emissive ? color : UIColor.black
        value.lightingModel = .lambert
        value.isDoubleSided = true
        return value
    }
}
