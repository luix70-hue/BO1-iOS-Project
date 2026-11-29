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
                        Text("ENTORNO 3D · ZONAS CONECTADAS")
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
        scene.fogEndDistance = 68
        let root = scene.rootNode

        // Moon gets its own lunar research-facility layout instead of the shared box-room grid.
        if mapID == "moon" {
            addMoonWorld(root)
            applyMoonMaterials(root)
            MapAtmosphereEffects.addMoonAtmosphere(to: root)
        } else {
            // Other maps retain their existing connected prototype layout.
            addConnectedWorld(root, theme: theme)

            // Map-specific silhouettes, kept deliberately inexpensive.
            switch mapID {
            case "ascension":
                addCylinder(root, "rocketBase", SCNVector3(0, 2.8, -12), 2.2, 5.6, theme.accent)
                addCone(root, "rocketTip", SCNVector3(0, 6.1, -12), 2.2, 3.0, theme.wall)
                for x: Float in [-8, 8] { addBox(root, "launchTower_\\(x)", SCNVector3(x, 3, -12), SCNVector3(1.4, 6, 1.4), theme.wall) }
            case "five":
                addBox(root, "pentagonCore", SCNVector3(0, 2, -13), SCNVector3(12, 4, 3), theme.accent)
                for x: Float in [-7, 7] { addCylinder(root, "column_\\(x)", SCNVector3(x, 2.5, -7), 0.8, 5, theme.wall) }
            case "call-of-the-dead":
                addBox(root, "shipHull", SCNVector3(0, 1.5, -12), SCNVector3(15, 3, 5), theme.wall)
                for x: Float in [-5, 0, 5] { addCylinder(root, "mast_\\(x)", SCNVector3(x, 5, -12), 0.22, 7, theme.accent) }
            case "shangri-la":
                addBox(root, "temple", SCNVector3(0, 2, -13), SCNVector3(10, 4, 5), theme.accent)
                for x: Float in [-6, 6] { addBox(root, "templePillar_\\(x)", SCNVector3(x, 2, -8), SCNVector3(1.1, 4, 1.1), theme.wall) }
            case "shi-no-numa":
                for i in 0..<7 {
                    let x = Float((i * 7) % 15 - 7)
                    let z = Float((i * 11) % 23 - 10)
                    addCylinder(root, "swampTree_\\(i)", SCNVector3(x, 3, z), 0.35, 6, theme.wall)
                    addSphere(root, "canopy_\\(i)", SCNVector3(x, 6.2, z), 1.8, theme.accent)
                }
            case "verruckt":
                for x: Float in [-11, -5, 5, 11] {
                    addBox(root, "asylumWing_\\(x)", SCNVector3(x, 2.5, -10), SCNVector3(3, 5, 10), theme.wall)
                }
            case "der-riese":
                addBox(root, "factoryBlock", SCNVector3(0, 3, -14), SCNVector3(13, 6, 5), theme.wall)
                for x: Float in [-5, 0, 5] { addCylinder(root, "smokestack_\\(x)", SCNVector3(x, 7, -14), 0.8, 5, theme.accent) }
            case "nacht-der-untoten":
                addBox(root, "bunker", SCNVector3(0, 2, -14), SCNVector3(12, 4, 4), theme.wall)
                addBox(root, "bunkerDoor", SCNVector3(0, 1.4, -11.8), SCNVector3(3, 2.8, 0.25), theme.accent)
            default:
                addBox(root, "centralRuins", SCNVector3(0, 2, -13), SCNVector3(11, 4, 4), theme.accent)
            }

            // Shared architectural finish for non-Moon prototype maps.
            addWorldDetail(root, theme: theme)
        }

        // Map-specific BO1 perk-machine props (visual only; gameplay purchases are separate).
        MapPerkMachineInstaller.install(mapID: mapID, in: root)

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
        ambientLight.intensity = 420
        ambientLight.color = UIColor(white: 0.72, alpha: 1)
        ambient.light = ambientLight
        root.addChildNode(ambient)

        let key = SCNNode()
        let light = SCNLight()
        light.type = .directional
        light.intensity = 850
        light.castsShadow = true
        light.shadowRadius = 2.5
        light.shadowSampleCount = 16
        light.shadowMapSize = CGSize(width: 2048, height: 2048)
        light.color = UIColor(white: 1, alpha: 1)
        key.light = light
        key.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 4, 0)
        root.addChildNode(key)

        let camera = SCNCamera()
        camera.fieldOfView = 68
        camera.wantsHDR = true
        camera.bloomIntensity = 0.20
        camera.bloomThreshold = 1.18
        camera.vignettingIntensity = 0.22
        camera.vignettingPower = 1.15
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

    /// Original Moon-inspired lunar exterior and modular Area 51 research base.
    /// All geometry is generated locally; no extracted game map data is included.
    private static func addMoonWorld(_ root: SCNNode) {
        let regolith = UIColor(red: 0.30, green: 0.31, blue: 0.34, alpha: 1)
        let concrete = UIColor(red: 0.25, green: 0.28, blue: 0.31, alpha: 1)
        let darkMetal = UIColor(red: 0.075, green: 0.09, blue: 0.12, alpha: 1)
        let hazard = UIColor(red: 0.78, green: 0.55, blue: 0.12, alpha: 1)
        let steel = UIColor(red: 0.42, green: 0.47, blue: 0.52, alpha: 1)

        // Open lunar ground with a readable route toward the research complex.
        addBox(root, "moonRegolithFloor", SCNVector3(0, -0.42, -8),
               SCNVector3(76, 0.7, 78), regolith)
        for i in 0..<18 {
            let x = Float((i * 17) % 61 - 30)
            let z = Float((i * 23) % 67 - 40)
            let rock = SCNNode(geometry: SCNSphere(radius: CGFloat(0.35 + Double(i % 4) * 0.16)))
            rock.name = "moonLunarRock_\\(i)"
            rock.scale = SCNVector3(1.4, 0.55, 1.0)
            rock.position = SCNVector3(x, -0.02, z)
            rock.geometry?.firstMaterial = material(UIColor(red: 0.23, green: 0.25, blue: 0.29, alpha: 1))
            root.addChildNode(rock)
        }
        for i in 0..<5 {
            let crater = SCNNode(geometry: SCNTorus(ringRadius: CGFloat(1.5 + Double(i % 2) * 0.7), pipeRadius: 0.12))
            crater.name = "moonCraterRim_\\(i)"
            crater.position = SCNVector3(Float(i * 11 - 22), -0.02, Float((i % 3) * 13 - 28))
            crater.eulerAngles.x = .pi / 2
            crater.geometry?.firstMaterial = material(UIColor(white: 0.19, alpha: 1))
            root.addChildNode(crater)
        }

        // Main pressure habitat: layered modules, reinforced ribs and an airlock.
        addBox(root, "moonHabitatConcreteBase", SCNVector3(0, 0.2, -12),
               SCNVector3(27, 0.9, 17), concrete)
        addBox(root, "moonHabitatCorrugatedWall", SCNVector3(0, 3.0, -19.8),
               SCNVector3(27, 5.6, 0.7), steel)
        addBox(root, "moonHabitatSideWallLeft", SCNVector3(-13.2, 3.0, -12),
               SCNVector3(0.7, 5.6, 16), concrete)
        addBox(root, "moonHabitatSideWallRight", SCNVector3(13.2, 3.0, -12),
               SCNVector3(0.7, 5.6, 16), concrete)
        addBox(root, "moonHabitatRoof", SCNVector3(0, 5.9, -12),
               SCNVector3(27, 0.65, 16), darkMetal)

        // Segmented overhead beams and industrial service panels.
        for i in 0..<8 {
            let x = Float(i - 4) * 3.2
            addBox(root, "moonCorrugatedRib_\\(i)", SCNVector3(x, 3.0, -19.35),
                   SCNVector3(0.22, 5.4, 0.38), darkMetal)
            addBox(root, "moonHazardPanel_\\(i)", SCNVector3(x, 0.72, -3.85),
                   SCNVector3(1.1, 0.12, 0.22), hazard)
        }
        addBox(root, "moonArmoredAirlockDoor", SCNVector3(0, 2.25, -19.28),
               SCNVector3(4.4, 4.5, 0.24), steel)
        addBox(root, "moonAirlockFrame", SCNVector3(0, 4.62, -19.05),
               SCNVector3(5.2, 0.22, 0.55), hazard)

        // Observation windows and side laboratories.
        for side: Float in [-1, 1] {
            addBox(root, "moonObservationWindow_\\(side)", SCNVector3(side * 8.4, 3.3, -19.34),
                   SCNVector3(4.2, 1.65, 0.12), darkMetal)
            addBox(root, "moonWindowGlassFrame_\\(side)", SCNVector3(side * 8.4, 3.3, -19.18),
                   SCNVector3(4.45, 1.9, 0.16), steel)
            addBox(root, "moonLabWing_\\(side)", SCNVector3(side * 18.0, 1.9, -11),
                   SCNVector3(9.0, 3.8, 11.0), concrete)
            addBox(root, "moonLabRoof_\\(side)", SCNVector3(side * 18.0, 3.95, -11),
                   SCNVector3(9.4, 0.35, 11.4), darkMetal)
        }

        // Cylindrical transfer tunnel leading from the airlock to the outer pad.
        let tunnel = SCNNode(geometry: SCNCylinder(radius: 2.15, height: 14))
        tunnel.name = "moonTransferTunnelPipe"
        tunnel.position = SCNVector3(0, 2.5, -27.0)
        tunnel.eulerAngles.x = .pi / 2
        tunnel.geometry?.firstMaterial = material(steel)
        root.addChildNode(tunnel)
        for i in 0..<5 {
            let ring = SCNNode(geometry: SCNTorus(ringRadius: 2.12, pipeRadius: 0.12))
            ring.name = "moonTunnelReinforcement_\\(i)"
            ring.position = SCNVector3(0, 2.5, -21.5 - Float(i) * 2.6)
            ring.geometry?.firstMaterial = material(hazard)
            root.addChildNode(ring)
        }

        // Service pipes, vents, crates and warning beacons create scale cues.
        for side: Float in [-1, 1] {
            let pipe = SCNNode(geometry: SCNCylinder(radius: 0.16, height: 19))
            pipe.name = "moonIndustrialPipe_\\(side)"
            pipe.position = SCNVector3(side * 11.6, 5.1, -10.5)
            pipe.eulerAngles.z = .pi / 2
            pipe.geometry?.firstMaterial = material(steel)
            root.addChildNode(pipe)
            addBox(root, "moonMilitaryCrate_\\(side)", SCNVector3(side * 7.0, 0.9, -5),
                   SCNVector3(2.2, 1.8, 2.0), concrete)
            let beacon = SCNNode(geometry: SCNSphere(radius: 0.20))
            beacon.name = "moonWarningBeacon_\\(side)"
            beacon.position = SCNVector3(side * 12.2, 5.0, -4)
            beacon.geometry?.firstMaterial = material(UIColor(red: 1, green: 0.55, blue: 0.12, alpha: 1), emissive: true)
            root.addChildNode(beacon)
        }

        // Distant communications dish and perimeter fencing.
        let mast = SCNNode(geometry: SCNCylinder(radius: 0.18, height: 8))
        mast.name = "moonCommsMast"
        mast.position = SCNVector3(-24, 4, -28)
        mast.geometry?.firstMaterial = material(steel)
        root.addChildNode(mast)
        let dish = SCNNode(geometry: SCNSphere(radius: 2.2))
        dish.name = "moonCommsDish"
        dish.scale = SCNVector3(1.0, 0.22, 1.0)
        dish.position = SCNVector3(-24, 7.5, -28)
        dish.geometry?.firstMaterial = material(steel)
        root.addChildNode(dish)
        addBox(root, "moonPerimeterFenceRail", SCNVector3(0, 1.5, -39),
               SCNVector3(58, 0.18, 0.18), steel)

        // Lunar night lighting: cool fill and restrained amber practicals.
        let blueFill = SCNNode()
        let blue = SCNLight()
        blue.type = .ambient
        blue.color = UIColor(red: 0.40, green: 0.50, blue: 0.72, alpha: 1)
        blue.intensity = 180
        blueFill.light = blue
        root.addChildNode(blueFill)
        for x: Float in [-10, 0, 10] {
            let lampNode = SCNNode()
            let lamp = SCNLight()
            lamp.type = .omni
            lamp.color = UIColor(red: 0.95, green: 0.62, blue: 0.30, alpha: 1)
            lamp.intensity = 190
            lamp.attenuationEndDistance = 12
            lampNode.light = lamp
            lampNode.position = SCNVector3(x, 4.8, -5.5)
            root.addChildNode(lampNode)
        }

        // Walkable boundaries for the prototype's movement system.
        addBox(root, "outerBoundaryNorth", SCNVector3(0, 3.5, -48),
               SCNVector3(72, 7, 0.7), darkMetal)
        addBox(root, "outerBoundarySouth", SCNVector3(0, 3.5, 31),
               SCNVector3(72, 7, 0.7), darkMetal)
        addBox(root, "outerBoundaryWest", SCNVector3(-36, 3.5, -8),
               SCNVector3(0.7, 7, 79), darkMetal)
        addBox(root, "outerBoundaryEast", SCNVector3(36, 3.5, -8),
               SCNVector3(0.7, 7, 79), darkMetal)
    }

    private static func applyMoonMaterials(_ root: SCNNode) {
        root.enumerateChildNodes { node, _ in
            guard let geometry = node.geometry else { return }
            let name = (node.name ?? "").lowercased()
            let key: String
            if name.contains("regolith") || name.contains("lunarrock") || name.contains("crater") {
                key = "regolith"
            } else if name.contains("airlock") || name.contains("door") {
                key = "blast"
            } else if name.contains("pipe") || name.contains("tunnel") {
                key = "pipe"
            } else if name.contains("hazard") || name.contains("beacon") || name.contains("reinforcement") {
                key = "hazard"
            } else if name.contains("crate") {
                key = "crate"
            } else if name.contains("window") || name.contains("dish") || name.contains("mast") {
                key = "steel"
            } else if name.contains("corrugated") || name.contains("roof") || name.contains("rib") {
                key = "corrugated"
            } else if name.contains("lab") || name.contains("habitat") || name.contains("wall") || name.contains("boundary") {
                key = "concrete"
            } else if name.contains("floor") || name.contains("base") {
                key = "diamond"
            } else {
                return
            }
            _ = MoonTextureLibrary.apply(to: geometry, named: key, repeatCount: key == "regolith" ? 5 : 2)
        }
    }

    private static func addConnectedWorld(_ root: SCNNode, theme: Theme) {
        let centersX: [Float] = [-22, 0, 22]
        let centersZ: [Float] = [-30, -8, 14]
        let half: Float = 9
        let wallY: Float = 4
        let wallHeight: Float = 8
        let thickness: Float = 0.7
        let openingHalf: Float = 2.35

        for row in 0..<3 {
            for column in 0..<3 {
                let x = centersX[column]
                let z = centersZ[row]
                addBox(root, "zoneFloor_\(row)_\(column)",
                       SCNVector3(x, -0.3, z), SCNVector3(18, 0.6, 18), theme.floor)

                // North/south walls; inner edges have wide door openings.
                let hasNorth = row > 0
                let hasSouth = row < 2
                for (side, open) in [(-1.0 as Float, hasNorth), (1.0 as Float, hasSouth)] {
                    let wallZ = z + side * (half + thickness / 2)
                    if open {
                        let segment = (18 - 2 * openingHalf) / 2
                        addBox(root, "roomWall_\(row)_\(column)_z_\(side)_a",
                               SCNVector3(x - (openingHalf + segment / 2), wallY, wallZ),
                               SCNVector3(segment, wallHeight, thickness), theme.wall)
                        addBox(root, "roomWall_\(row)_\(column)_z_\(side)_b",
                               SCNVector3(x + (openingHalf + segment / 2), wallY, wallZ),
                               SCNVector3(segment, wallHeight, thickness), theme.wall)
                        addDoorFrame(root, center: SCNVector3(x, 0, wallZ), horizontal: true, theme: theme)
                    } else {
                        addBox(root, "roomWall_\(row)_\(column)_z_\(side)",
                               SCNVector3(x, wallY, wallZ), SCNVector3(18, wallHeight, thickness), theme.wall)
                    }
                }

                // West/east walls; openings connect the neighboring rooms.
                let hasWest = column > 0
                let hasEast = column < 2
                for (side, open) in [(-1.0 as Float, hasWest), (1.0 as Float, hasEast)] {
                    let wallX = x + side * (half + thickness / 2)
                    if open {
                        let segment = (18 - 2 * openingHalf) / 2
                        addBox(root, "roomWall_\(row)_\(column)_x_\(side)_a",
                               SCNVector3(wallX, wallY, z - (openingHalf + segment / 2)),
                               SCNVector3(thickness, wallHeight, segment), theme.wall)
                        addBox(root, "roomWall_\(row)_\(column)_x_\(side)_b",
                               SCNVector3(wallX, wallY, z + (openingHalf + segment / 2)),
                               SCNVector3(thickness, wallHeight, segment), theme.wall)
                        addDoorFrame(root, center: SCNVector3(wallX, 0, z), horizontal: false, theme: theme)
                    } else {
                        addBox(root, "roomWall_\(row)_\(column)_x_\(side)",
                               SCNVector3(wallX, wallY, z), SCNVector3(thickness, wallHeight, 18), theme.wall)
                    }
                }

                // Cornice and structural ribs make each chamber read as a space.
                addBox(root, "zoneCornice_\(row)_\(column)",
                       SCNVector3(x, 7.75, z - half + 0.3), SCNVector3(17.5, 0.25, 0.35), theme.accent)
                for cornerX: Float in [-1, 1] {
                    for cornerZ: Float in [-1, 1] {
                        addBox(root, "zonePillar_\(row)_\(column)_\(cornerX)_\(cornerZ)",
                               SCNVector3(x + cornerX * 8.25, 3.8, z + cornerZ * 8.25),
                               SCNVector3(0.7, 7.6, 0.7), theme.accent)
                    }
                }
            }
        }

        // Broad walkable connectors between all adjacent chambers.
        for z in centersZ {
            for x: Float in [-11] {
                addBox(root, "eastWestConnector_\(z)", SCNVector3(x, -0.29, z),
                       SCNVector3(4.8, 0.58, 4.7), theme.floor)
            }
            for x: Float in [11] {
                addBox(root, "eastWestConnector2_\(z)", SCNVector3(x, -0.29, z),
                       SCNVector3(4.8, 0.58, 4.7), theme.floor)
            }
        }
        for x in centersX {
            addBox(root, "northSouthConnector_\(x)_a", SCNVector3(x, -0.29, -19),
                   SCNVector3(4.7, 0.58, 4.8), theme.floor)
            addBox(root, "northSouthConnector_\(x)_b", SCNVector3(x, -0.29, 3),
                   SCNVector3(4.7, 0.58, 4.8), theme.floor)
        }

        // A sealed outer shell keeps the level readable and prevents walking off.
        addBox(root, "outerBoundaryNorth", SCNVector3(0, 4, -40),
               SCNVector3(66, 8, 0.8), theme.wall)
        addBox(root, "outerBoundarySouth", SCNVector3(0, 4, 24),
               SCNVector3(66, 8, 0.8), theme.wall)
        addBox(root, "outerBoundaryWest", SCNVector3(-33, 4, -8),
               SCNVector3(0.8, 8, 64), theme.wall)
        addBox(root, "outerBoundaryEast", SCNVector3(33, 4, -8),
               SCNVector3(0.8, 8, 64), theme.wall)
    }

    private static func addDoorFrame(_ root: SCNNode, center: SCNVector3,
                                     horizontal: Bool, theme: Theme) {
        let postSize = horizontal ? SCNVector3(0.32, 4.6, 0.42) : SCNVector3(0.42, 4.6, 0.32)
        for side: Float in [-1, 1] {
            let offset = horizontal ? SCNVector3(side * 2.45, 2.3, 0) : SCNVector3(0, 2.3, side * 2.45)
            addBox(root, "doorJamb_\(center.x)_\(center.z)_\(side)", SCNVector3(center.x + offset.x, center.y + offset.y, center.z + offset.z), postSize, theme.accent)
        }
        let lintelSize = horizontal ? SCNVector3(5.2, 0.35, 0.55) : SCNVector3(0.55, 0.35, 5.2)
        addBox(root, "doorLintel_\(center.x)_\(center.z)", SCNVector3(center.x, center.y + 4.65, center.z), lintelSize, theme.accent)
    }

    private static func addWorldDetail(_ root: SCNNode, theme: Theme) {
        let dark = UIColor(white: 0.055, alpha: 1)
        let metal = UIColor(red: 0.58, green: 0.43, blue: 0.25, alpha: 1)
        for row in 0..<3 {
            for column in 0..<3 {
                let x = Float(column - 1) * 22
                let z = Float(row) * 22 - 30
                // Floor panel seams and low cover props, distributed per room.
                for index in -2...2 {
                    addBox(root, "floorSeamX_\(row)_\(column)_\(index)",
                           SCNVector3(x + Float(index) * 3.0, 0.012, z),
                           SCNVector3(0.045, 0.025, 17), dark)
                }
                for side: Float in [-1, 1] {
                    addBox(root, "wallTrim_\(row)_\(column)_\(side)",
                           SCNVector3(x + side * 8.45, 6.9, z),
                           SCNVector3(0.12, 0.18, 16.5), metal)
                }
                addBox(root, "roomCrate_\(row)_\(column)",
                       SCNVector3(x + (column.isMultiple(of: 2) ? -5 : 5), 0.8, z + 4),
                       SCNVector3(2.4, 1.6, 2.0), theme.wall)
                let fixture = SCNNode(geometry: SCNBox(width: 2.2, height: 0.12, length: 0.45, chamferRadius: 0.06))
                fixture.name = "roomFixture_\(row)_\(column)"
                fixture.position = SCNVector3(x, 7.35, z)
                fixture.geometry?.firstMaterial = material(theme.accent, emissive: true)
                root.addChildNode(fixture)
            }
        }
        for node in root.childNodes where node.geometry != nil {
            for surface in node.geometry?.materials ?? [] {
                surface.lightingModel = .physicallyBased
                surface.roughness.contents = 0.58
                surface.metalness.contents = 0.16
            }
        }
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
