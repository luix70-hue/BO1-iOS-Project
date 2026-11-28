import SwiftUI
import SceneKit

/// Original 3D theater environment for the Kino-inspired remaster prototype.
/// Uses procedural geometry; it does not contain extracted BO1 map assets.
struct KinoRemastered3DView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var assetLoadStatus = "ASSETS EXTERNOS: BUSCANDO"
    @State private var audioStatus = "AUDIO: BUSCANDO"
    @State private var audioFiles: [URL] = []
    @State private var audioRuntime = KinoAudioRuntime()
    private let scene: SCNScene = {
        let scene = KinoRemasteredScene.make()
        InteractiveWorldController.installVisuals(in: scene)
        return scene
    }()

    var body: some View {
        ZStack(alignment: .top) {
            SceneView(
                scene: scene,
                pointOfView: scene.rootNode.childNode(withName: "playerCamera", recursively: true),
                options: [.allowsCameraControl, .autoenablesDefaultLighting]
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Label("MAPAS", systemImage: "chevron.left")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("KINO DER TOTEN")
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .tracking(1.2)
                        Text("REMASTERED · PROTOTIPO 3D")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(.orange)
                    }
                    .foregroundStyle(.white)
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 12)
                .background(.black.opacity(0.72))

                Spacer()

                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Label("ESCENARIO 3D", systemImage: "cube.transparent")
                        Spacer()
                        Text(assetLoadStatus).lineLimit(1)
                    }
                    HStack(spacing: 12) {
                        Text(audioStatus).lineLimit(1)
                        Spacer()
                        Button("PROBAR AUDIO") {
                            guard let first = audioFiles.first else { return }
                            do {
                                try audioRuntime.play(first)
                                audioStatus = "REPRODUCIENDO: \(first.lastPathComponent)"
                            } catch {
                                audioStatus = "ERROR AUDIO: \(error.localizedDescription)"
                            }
                        }
                        .disabled(audioFiles.isEmpty)
                        Button("DETENER") {
                            audioRuntime.stop()
                            audioStatus = "AUDIO DETENIDO"
                        }
                    }
                }
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.8))
                .padding(12)
                .background(.black.opacity(0.72))
            }
        }
        .task {
            guard let folder = ExternalGameFolderManager.shared.folderURL else {
                assetLoadStatus = "VINCULA TU CARPETA DE ASSETS"
                audioStatus = "AUDIO: SIN CARPETA"
                return
            }

            do {
                let result = try KinoExternalAssetLoader.load(from: folder, into: scene)
                assetLoadStatus = "MOD: \(result.modelsLoaded) · TEX: \(result.texturesApplied)/\(result.texturesFound)"
            } catch {
                assetLoadStatus = "MODELOS/TEXTURAS: \(error.localizedDescription)"
            }

            do {
                let inventory = try audioRuntime.inventory(folder: folder)
                audioFiles = inventory.playableFiles
                audioStatus = "AUDIO COMPATIBLE: \(inventory.playableFiles.count) · SABS: \(inventory.opaqueSABSFiles.count) · SABL: \(inventory.opaqueSABLFiles.count)"
            } catch {
                audioStatus = "AUDIO: \(error.localizedDescription)"
            }
        }
        .preferredColorScheme(.dark)
    }
}

enum KinoRemasteredScene {
    static func make() -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor(red: 0.018, green: 0.024, blue: 0.035, alpha: 1)
        scene.fogColor = UIColor(red: 0.07, green: 0.055, blue: 0.05, alpha: 1)
        scene.fogStartDistance = 16
        scene.fogEndDistance = 38
        scene.fogDensityExponent = 1.4

        let root = scene.rootNode
        addBox(root, name: "floor", position: SCNVector3(0, -0.18, 0),
               size: SCNVector3(22, 0.35, 30),
               color: UIColor(red: 0.20, green: 0.16, blue: 0.13, alpha: 1))
        addBox(root, name: "backWall", position: SCNVector3(0, 5, -14.8),
               size: SCNVector3(22, 10, 0.5), color: UIColor(red: 0.18, green: 0.12, blue: 0.11, alpha: 1))
        // Side walls are split around two open passages so the wings connect to the auditorium.
        for side: Float in [-1, 1] {
            for (index, z) in [-11.5, 11.5].enumerated() {
                addBox(root, name: "auditoriumSideWall_\(side)_\(index)",
                       position: SCNVector3(side * Float(10.8), Float(5), Float(z)),
                       size: SCNVector3(0.5, 10, 7), color: UIColor(red: 0.20, green: 0.14, blue: 0.12, alpha: 1))
            }
            addBox(root, name: "sidePassageHeader_\(side)",
                   position: SCNVector3(side * 10.8, 8.5, 0),
                   size: SCNVector3(0.5, 3, 7), color: UIColor(red: 0.20, green: 0.14, blue: 0.12, alpha: 1))
            addBox(root, name: "sideWingFloor_\(side)",
                   position: SCNVector3(side * 14.4, -0.18, 0),
                   size: SCNVector3(7.0, 0.35, 30), color: UIColor(red: 0.16, green: 0.13, blue: 0.115, alpha: 1))
            addBox(root, name: "sideWingOuterWall_\(side)",
                   position: SCNVector3(side * 18.0, 3.5, 0),
                   size: SCNVector3(0.45, 7, 30), color: UIColor(red: 0.17, green: 0.12, blue: 0.105, alpha: 1))
            for room in 0..<3 {
                let z = Float(room - 1) * 9
                addBox(root, name: "sideWingPillar_\(side)_\(room)",
                       position: SCNVector3(side * 11.4, 2.0, z),
                       size: SCNVector3(0.55, 4.0, 0.65), color: UIColor(red: 0.42, green: 0.28, blue: 0.18, alpha: 1))
                let lamp = SCNNode(geometry: SCNSphere(radius: 0.16))
                lamp.position = SCNVector3(side * 16.9, 3.4, z)
                lamp.geometry?.firstMaterial = material(UIColor(red: 1, green: 0.48, blue: 0.16, alpha: 1),
                                                          emission: UIColor(red: 0.8, green: 0.2, blue: 0.04, alpha: 1))
                root.addChildNode(lamp)
            }
        }
        addBox(root, name: "ceiling", position: SCNVector3(0, 10, 0),
               size: SCNVector3(22, 0.4, 30), color: UIColor(red: 0.09, green: 0.075, blue: 0.07, alpha: 1))

        // Stage, proscenium and original red curtain.
        addBox(root, name: "stage", position: SCNVector3(0, 0.45, -10.5),
               size: SCNVector3(13, 0.9, 5), color: UIColor(red: 0.27, green: 0.18, blue: 0.13, alpha: 1))
        addBox(root, name: "curtain", position: SCNVector3(0, 4.1, -12.7),
               size: SCNVector3(12.5, 6.8, 0.35), color: UIColor(red: 0.34, green: 0.025, blue: 0.035, alpha: 1))
        addBox(root, name: "archTop", position: SCNVector3(0, 8.1, -11.9),
               size: SCNVector3(15, 0.55, 1), color: UIColor(red: 0.58, green: 0.36, blue: 0.16, alpha: 1))
        addBox(root, name: "archLeft", position: SCNVector3(-7.25, 4.1, -11.9),
               size: SCNVector3(0.55, 8, 1), color: UIColor(red: 0.58, green: 0.36, blue: 0.16, alpha: 1))
        addBox(root, name: "archRight", position: SCNVector3(7.25, 4.1, -11.9),
               size: SCNVector3(0.55, 8, 1), color: UIColor(red: 0.58, green: 0.36, blue: 0.16, alpha: 1))

        // Repeating velvet seats, kept low-poly for mobile performance.
        for row in 0..<5 {
            for column in 0..<9 {
                let x = Float(column - 4) * 1.85
                let z = Float(row) * 2.15 + 1.0
                let seat = SCNNode(geometry: SCNBox(width: 1.25, height: 0.65, length: 1.0, chamferRadius: 0.12))
                seat.name = "velvetSeat_\(row)_\(column)"
                seat.position = SCNVector3(x, 0.45, z)
                seat.geometry?.firstMaterial = material(UIColor(red: 0.30, green: 0.025, blue: 0.035, alpha: 1))
                root.addChildNode(seat)
                let back = SCNNode(geometry: SCNBox(width: 1.25, height: 1.25, length: 0.28, chamferRadius: 0.12))
                back.position = SCNVector3(x, 1.15, z + 0.42)
                back.geometry?.firstMaterial = material(UIColor(red: 0.38, green: 0.035, blue: 0.045, alpha: 1))
                root.addChildNode(back)
            }
        }

        // Warm wall sconces and overhead practical lights.
        for side: Float in [-1, 1] {
            for z: Float in [-10, -4, 2, 8] {
                let lamp = SCNNode(geometry: SCNSphere(radius: 0.22))
                lamp.position = SCNVector3(side * 10.35, 5.2, z)
                lamp.geometry?.firstMaterial = material(UIColor(red: 1, green: 0.58, blue: 0.2, alpha: 1),
                                                         emission: UIColor(red: 1, green: 0.28, blue: 0.06, alpha: 1))
                root.addChildNode(lamp)
                let light = SCNNode()
                let source = SCNLight()
                source.type = .omni
                source.color = UIColor(red: 1, green: 0.48, blue: 0.20, alpha: 1)
                source.intensity = 260
                source.attenuationEndDistance = 9
                light.light = source
                light.position = SCNVector3(side * 9.8, 5.1, z)
                root.addChildNode(light)
            }
        }

        // High-detail remaster pass: balcony rails, wall panels, aisle carpet,
        // ceiling ribs, ornate trim and layered theater lighting.
        for side: Float in [-1, 1] {
            addBox(root, name: "balconyBase_\(side)", position: SCNVector3(side * 7.8, 4.0, 1.0),
                   size: SCNVector3(4.8, 0.45, 18), color: UIColor(red: 0.13, green: 0.095, blue: 0.08, alpha: 1))
            addBox(root, name: "balconyFront_\(side)", position: SCNVector3(side * 7.8, 4.8, -7.5),
                   size: SCNVector3(4.8, 1.2, 0.35), color: UIColor(red: 0.48, green: 0.30, blue: 0.15, alpha: 1))
            for panel in 0..<5 {
                let z = Float(panel) * 3.2 - 5.5
                addBox(root, name: "wallPanel_\(side)_\(panel)",
                       position: SCNVector3(side * 10.48, 3.0, z),
                       size: SCNVector3(0.16, 2.4, 2.1),
                       color: UIColor(red: 0.30, green: 0.19, blue: 0.15, alpha: 1))
            }
            for rib in 0..<6 {
                let z = Float(rib) * 4.5 - 11
                addBox(root, name: "ceilingRib_\(side)_\(rib)",
                       position: SCNVector3(side * 6.5, 9.55, z),
                       size: SCNVector3(0.28, 0.35, 3.8),
                       color: UIColor(red: 0.42, green: 0.29, blue: 0.19, alpha: 1))
            }
        }

        // Center aisle and carpet runner with brass edging.
        addBox(root, name: "centerCarpet", position: SCNVector3(0, 0.015, 5.2),
               size: SCNVector3(2.5, 0.035, 13.5),
               color: UIColor(red: 0.30, green: 0.025, blue: 0.035, alpha: 1))
        for side: Float in [-1, 1] {
            addBox(root, name: "carpetTrim_\(side)", position: SCNVector3(side * 1.32, 0.04, 5.2),
                   size: SCNVector3(0.08, 0.05, 13.5),
                   color: UIColor(red: 0.68, green: 0.47, blue: 0.22, alpha: 1))
        }

        // Ornate ceiling medallion and hanging chandelier.
        let medallion = SCNNode(geometry: SCNTorus(ringRadius: 2.0, pipeRadius: 0.12))
        medallion.position = SCNVector3(0, 9.55, 1.5)
        medallion.geometry?.firstMaterial = material(UIColor(red: 0.62, green: 0.43, blue: 0.22, alpha: 1))
        root.addChildNode(medallion)
        let chandelier = SCNNode(geometry: SCNSphere(radius: 0.55))
        chandelier.position = SCNVector3(0, 8.6, 1.5)
        chandelier.geometry?.firstMaterial = material(UIColor(red: 1, green: 0.62, blue: 0.28, alpha: 1),
                                                       emission: UIColor(red: 1, green: 0.34, blue: 0.08, alpha: 1))
        root.addChildNode(chandelier)

        // Additional aisle and balcony fixtures for layered warm lighting.
        for x: Float in [-6, -2, 2, 6] {
            let fixture = SCNNode(geometry: SCNBox(width: 0.7, height: 0.12, length: 1.1, chamferRadius: 0.08))
            fixture.position = SCNVector3(x, 9.45, -3)
            fixture.geometry?.firstMaterial = material(UIColor(red: 1, green: 0.72, blue: 0.42, alpha: 1),
                                                        emission: UIColor(red: 0.8, green: 0.32, blue: 0.08, alpha: 1))
            root.addChildNode(fixture)
        }

        // Cinematic BO2-era presentation pass: layered balcony architecture,
        // ornate rails, aisle markers, stage dressing and richer material response.
        for side: Float in [-1, 1] {
            // Multi-level balcony railings with repeated brass balusters.
            for level in 0..<2 {
                let y = Float(level) * 1.2 + 4.9
                addBox(root, name: "upperBalconyRail_\(side)_\(level)",
                       position: SCNVector3(side * 7.8, y, 0.2),
                       size: SCNVector3(4.7, 0.16, 17.5),
                       color: UIColor(red: 0.55, green: 0.34, blue: 0.16, alpha: 1))
            }
            for baluster in 0..<15 {
                let z = Float(baluster) * 1.15 - 7.8
                let post = SCNNode(geometry: SCNCylinder(radius: 0.055, height: 1.0))
                post.name = "baluster_\(side)_\(baluster)"
                post.position = SCNVector3(side * 7.8, 5.35, z)
                post.geometry?.firstMaterial = material(UIColor(red: 0.66, green: 0.48, blue: 0.25, alpha: 1))
                root.addChildNode(post)
            }

            // Decorative wall pilasters and recessed sconces.
            for index in 0..<6 {
                let z = Float(index) * 4.2 - 10.5
                addBox(root, name: "ornatePilaster_\(side)_\(index)",
                       position: SCNVector3(side * 10.35, 3.0, z),
                       size: SCNVector3(0.22, 5.2, 0.38),
                       color: UIColor(red: 0.48, green: 0.31, blue: 0.19, alpha: 1))
                let sconce = SCNNode(geometry: SCNSphere(radius: 0.16))
                sconce.position = SCNVector3(side * 10.05, 4.7, z)
                sconce.geometry?.firstMaterial = material(UIColor(red: 1, green: 0.68, blue: 0.32, alpha: 1),
                                                          emission: UIColor(red: 1, green: 0.34, blue: 0.08, alpha: 1))
                root.addChildNode(sconce)
            }
        }

        // Checker-like stone floor panels and brass aisle studs.
        for row in 0..<9 {
            for column in 0..<7 {
                let x = Float(column - 3) * 2.8
                let z = Float(row) * 2.65 - 4.0
                let tile = SCNNode(geometry: SCNBox(width: 2.68, height: 0.035, length: 2.52, chamferRadius: 0.025))
                tile.name = "marbleFloorTile_\(row)_\(column)"
                tile.position = SCNVector3(x, 0.012, z)
                tile.geometry?.firstMaterial = material(
                    (row + column).isMultiple(of: 2)
                    ? UIColor(red: 0.24, green: 0.19, blue: 0.16, alpha: 1)
                    : UIColor(red: 0.16, green: 0.13, blue: 0.12, alpha: 1))
                root.addChildNode(tile)
            }
        }
        for index in 0..<12 {
            let z = Float(index) * 1.05 - 0.3
            let stud = SCNNode(geometry: SCNSphere(radius: 0.055))
            stud.position = SCNVector3(0, 0.075, z)
            stud.geometry?.firstMaterial = material(UIColor(red: 0.86, green: 0.62, blue: 0.28, alpha: 1),
                                                     emission: UIColor(red: 0.16, green: 0.08, blue: 0.02, alpha: 1))
            root.addChildNode(stud)
        }

        // Stage wings, side curtains and proscenium trim add depth to the theater.
        for side: Float in [-1, 1] {
            addBox(root, name: "stageWing_\(side)", position: SCNVector3(side * 6.25, 3.8, -11.6),
                   size: SCNVector3(1.0, 7.2, 0.65),
                   color: UIColor(red: 0.22, green: 0.012, blue: 0.025, alpha: 1))
            addBox(root, name: "prosceniumInnerTrim_\(side)", position: SCNVector3(side * 6.55, 4.1, -11.25),
                   size: SCNVector3(0.16, 7.0, 0.2),
                   color: UIColor(red: 0.78, green: 0.57, blue: 0.29, alpha: 1))
        }
        for index in 0..<5 {
            let x = Float(index - 2) * 2.0
            let footlight = SCNNode(geometry: SCNSphere(radius: 0.12))
            footlight.position = SCNVector3(x, 0.95, -8.0)
            footlight.geometry?.firstMaterial = material(UIColor(red: 1, green: 0.60, blue: 0.27, alpha: 1),
                                                          emission: UIColor(red: 1, green: 0.25, blue: 0.05, alpha: 1))
            root.addChildNode(footlight)
        }

        // Subtle physically-based finish across the theater surfaces.
        for node in root.childNodes where node.geometry != nil {
            for surface in node.geometry?.materials ?? [] {
                surface.lightingModel = .physicallyBased
                surface.roughness.contents = 0.68
                surface.metalness.contents = 0.10
            }
        }

        let camera = SCNCamera()
        camera.fieldOfView = 72
        camera.wantsHDR = true
        camera.bloomIntensity = 0.22
        camera.bloomThreshold = 1.15
        camera.vignettingIntensity = 0.28
        camera.zNear = 0.1
        camera.zFar = 80
        let cameraNode = SCNNode()
        cameraNode.name = "playerCamera"
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 2.2, 12.5)
        cameraNode.eulerAngles = SCNVector3(-0.06, 0, 0)
        root.addChildNode(cameraNode)

        let ambient = SCNNode()
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.color = UIColor(white: 0.42, alpha: 1)
        ambientLight.intensity = 320
        ambient.light = ambientLight
        root.addChildNode(ambient)

        let stageLight = SCNNode()
        let spot = SCNLight()
        spot.type = .spot
        spot.color = UIColor(red: 1, green: 0.58, blue: 0.32, alpha: 1)
        spot.intensity = 1050
        spot.castsShadow = true
        spot.shadowRadius = 2.5
        spot.shadowSampleCount = 16
        spot.shadowMapSize = CGSize(width: 2048, height: 2048)
        spot.spotInnerAngle = 25
        spot.spotOuterAngle = 65
        spot.attenuationEndDistance = 24
        stageLight.light = spot
        stageLight.position = SCNVector3(0, 8.5, -5)
        stageLight.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        root.addChildNode(stageLight)

        // Original, project-authored ruined cinema courtyard beyond the theater entrance.
        addRuinedCourtyard(root)
        KinoMaterialLibrary.apply(to: scene)

        return scene
    }

    private static func addRuinedCourtyard(_ root: SCNNode) {
        let stone = UIColor(red: 0.19, green: 0.17, blue: 0.15, alpha: 1)
        let darkStone = UIColor(red: 0.105, green: 0.10, blue: 0.095, alpha: 1)
        let plaster = UIColor(red: 0.31, green: 0.27, blue: 0.22, alpha: 1)
        let rust = UIColor(red: 0.29, green: 0.105, blue: 0.055, alpha: 1)

        // Broad outdoor patio, cracked-looking paving slabs and perimeter.
        addBox(root, name: "courtyardGround", position: SCNVector3(0, -0.24, 27),
               size: SCNVector3(34, 0.35, 30), color: stone)
        for row in 0..<8 {
            for column in 0..<9 {
                let x = Float(column - 4) * 3.65
                let z = 15.5 + Float(row) * 3.45
                let tile = SCNNode(geometry: SCNBox(width: 3.48, height: 0.07, length: 3.28, chamferRadius: 0.035))
                tile.name = "courtyardPaving_\(row)_\(column)"
                tile.position = SCNVector3(x, -0.015, z)
                tile.geometry?.firstMaterial = material((row + column).isMultiple(of: 3) ? darkStone : stone)
                root.addChildNode(tile)
            }
        }

        // Broken side walls with irregular missing sections and exposed masonry.
        for side: Float in [-1, 1] {
            for section in 0..<5 {
                let z = 17 + Float(section) * 5.5
                let height: CGFloat = section == 2 ? 2.4 : (section == 4 ? 3.2 : 5.0)
                let width: CGFloat = section == 1 ? 3.8 : 5.8
                addBox(root, name: "courtyardRuinWall_\(side)_\(section)",
                       position: SCNVector3(side * 16.4, Float(height) * 0.5, z),
                       size: SCNVector3(Float(width), Float(height), 0.65),
                       color: section.isMultiple(of: 2) ? plaster : darkStone)
                for brick in 0..<3 {
                    let debris = SCNNode(geometry: SCNBox(width: CGFloat(0.9), height: CGFloat(0.32), length: CGFloat(0.72), chamferRadius: CGFloat(0.03)))
                    debris.position = SCNVector3(side * (13.5 + Float(brick) * 0.8), 0.16, z + Float(brick) * 0.75)
                    debris.eulerAngles.y = Float(brick) * 0.23
                    debris.geometry?.firstMaterial = material(rust)
                    root.addChildNode(debris)
                }
            }
        }

        // Collapsed cinema frontage: fractured columns, lintel pieces and dark entrance.
        addBox(root, name: "ruinedCinemaFacadeLeft", position: SCNVector3(-7.5, 4.2, 40.5),
               size: SCNVector3(2.2, 8.4, 1.0), color: plaster)
        addBox(root, name: "ruinedCinemaFacadeRight", position: SCNVector3(8.0, 3.0, 40.5),
               size: SCNVector3(2.0, 6.0, 1.0), color: plaster)
        addBox(root, name: "ruinedCinemaLintel", position: SCNVector3(0, 7.2, 40.5),
               size: SCNVector3(13.5, 1.0, 1.1), color: darkStone)
        addBox(root, name: "cinemaEntranceShadow", position: SCNVector3(0, 3.1, 40.95),
               size: SCNVector3(11.0, 5.8, 0.15), color: UIColor(white: 0.018, alpha: 1))

        // Fallen beams, masonry chunks and bent metal fragments.
        for index in 0..<18 {
            let x = Float.random(in: -13...13)
            let z = Float.random(in: 17...38)
            let chunk = SCNNode(geometry: SCNBox(width: CGFloat(Float.random(in: 0.45...1.8)),
                                                  height: CGFloat(Float.random(in: 0.18...0.75)),
                                                  length: CGFloat(Float.random(in: 0.5...1.6)),
                                                  chamferRadius: 0.025))
            chunk.name = "courtyardRubble_\(index)"
            chunk.position = SCNVector3(x, 0.12, z)
            chunk.eulerAngles.y = Float.random(in: -0.8...0.8)
            chunk.geometry?.firstMaterial = material(index.isMultiple(of: 2) ? rust : darkStone)
            root.addChildNode(chunk)
        }

        // Project-authored backstage service rooms and a connected rear alley.
        addBox(root, name: "backstageFloor", position: SCNVector3(0, -0.20, -22),
               size: SCNVector3(28, 0.35, 16), color: darkStone)
        addBox(root, name: "backstageRearWall", position: SCNVector3(0, 3.2, -30),
               size: SCNVector3(28, 6.4, 0.55), color: plaster)
        for side: Float in [-1, 1] {
            addBox(root, name: "backstageSideWall_\(side)",
                   position: SCNVector3(side * 14, 3.2, -22),
                   size: SCNVector3(0.55, 6.4, 16), color: plaster)
            addBox(root, name: "serviceRoomDivider_\(side)",
                   position: SCNVector3(side * 7.0, 2.0, -23),
                   size: SCNVector3(0.28, 4.0, 5.0), color: darkStone)
        }
        for index in 0..<6 {
            let crate = SCNNode(geometry: SCNBox(width: CGFloat(1.2), height: CGFloat(1.1), length: CGFloat(1.0), chamferRadius: CGFloat(0.04)))
            crate.name = "backstageCrate_\(index)"
            crate.position = SCNVector3(Float(index - 3) * 3.2, 0.55, -25 + Float(index % 2) * 3)
            crate.geometry?.firstMaterial = material(rust)
            root.addChildNode(crate)
        }
        // Rear alley beyond the broken cinema frontage, linked to the courtyard.
        addBox(root, name: "rearAlleyGround", position: SCNVector3(0, -0.22, 51),
               size: SCNVector3(32, 0.35, 22), color: darkStone)
        for side: Float in [-1, 1] {
            addBox(root, name: "rearAlleyWall_\(side)",
                   position: SCNVector3(side * 16, 2.8, 51),
                   size: SCNVector3(0.55, 5.6, 22), color: plaster)
            for index in 0..<4 {
                let debris = SCNNode(geometry: SCNBox(width: CGFloat(1.3), height: CGFloat(0.35), length: CGFloat(0.8), chamferRadius: CGFloat(0.03)))
                debris.position = SCNVector3(side * Float(12 - index), 0.18, 44 + Float(index) * 4)
                debris.geometry?.firstMaterial = material(rust)
                root.addChildNode(debris)
            }
        }
        addBox(root, name: "rearAlleyEndWall", position: SCNVector3(0, 3, 62),
               size: SCNVector3(32, 6, 0.5), color: darkStone)

        // Original industrial lamps and broken overhead cable runs.
        for x: Float in [-12, -4, 4, 12] {
            let post = SCNNode(geometry: SCNCylinder(radius: 0.12, height: 5.2))
            post.position = SCNVector3(x, 2.6, 23)
            post.geometry?.firstMaterial = material(UIColor(white: 0.10, alpha: 1))
            root.addChildNode(post)
            let lamp = SCNNode(geometry: SCNSphere(radius: 0.22))
            lamp.position = SCNVector3(x, 5.25, 23)
            lamp.geometry?.firstMaterial = material(UIColor(red: 1, green: 0.42, blue: 0.12, alpha: 1),
                                                     emission: UIColor(red: 0.8, green: 0.16, blue: 0.025, alpha: 1))
            root.addChildNode(lamp)
        }
    }

    private static func addBox(_ root: SCNNode, name: String, position: SCNVector3,
                               size: SCNVector3, color: UIColor) {
        let geometry = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y),
                              length: CGFloat(size.z), chamferRadius: 0.04)
        geometry.firstMaterial = material(color)
        let node = SCNNode(geometry: geometry)
        node.name = name
        node.position = position
        root.addChildNode(node)
    }

    private static func material(_ color: UIColor, emission: UIColor = .black) -> SCNMaterial {
        let value = SCNMaterial()
        value.diffuse.contents = color
        value.emission.contents = emission
        value.lightingModel = .physicallyBased
        value.roughness.contents = 0.82
        return value
    }
}
