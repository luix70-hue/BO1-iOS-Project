import SceneKit
import UIKit

/// Expands the Kino theater prototype into a connected, multi-room level layout.
/// This is original procedural geometry, not an extraction of the copyrighted BO1 map.
enum KinoDerTotenExpansion {
    private struct Room {
        let name: String
        let center: SCNVector3
        let width: Float
        let depth: Float
        let doors: Set<String>
        let wallColor: UIColor
    }

    static func add(to root: SCNNode) {
        let plaster = UIColor(red: 0.22, green: 0.16, blue: 0.13, alpha: 1)
        let trim = UIColor(red: 0.48, green: 0.31, blue: 0.17, alpha: 1)
        let floor = UIColor(red: 0.16, green: 0.13, blue: 0.11, alpha: 1)

        // Main route from the rear of the theater into the lobby.
        box(root, "kinoConnectorFloor", SCNVector3(0, -0.22, 23),
            SCNVector3(6.5, 0.35, 16), floor)
        box(root, "kinoConnectorLeft", SCNVector3(-3.35, 3.8, 23),
            SCNVector3(0.35, 7.6, 16), plaster)
        box(root, "kinoConnectorRight", SCNVector3(3.35, 3.8, 23),
            SCNVector3(0.35, 7.6, 16), plaster)
        box(root, "kinoConnectorCeiling", SCNVector3(0, 7.7, 23),
            SCNVector3(6.7, 0.35, 16), UIColor(white: 0.07, alpha: 1))

        let rooms = [
            Room(name: "VESTÍBULO", center: SCNVector3(0, 0, 39),
                 width: 22, depth: 18, doors: ["south", "west", "east", "north"], wallColor: plaster),
            Room(name: "SALA DE PROYECCIÓN", center: SCNVector3(-28, 0, 39),
                 width: 22, depth: 18, doors: ["east", "north"], wallColor: plaster),
            Room(name: "CALLEJÓN", center: SCNVector3(28, 0, 39),
                 width: 22, depth: 18, doors: ["west", "north"], wallColor: plaster),
            Room(name: "BALCÓN SUPERIOR", center: SCNVector3(0, 0, 68),
                 width: 22, depth: 18, doors: ["south", "west", "east"], wallColor: plaster),
            Room(name: "CUARTO LATERAL OESTE", center: SCNVector3(-28, 0, 10),
                 width: 22, depth: 18, doors: ["south", "east"], wallColor: plaster),
            Room(name: "CUARTO LATERAL ESTE", center: SCNVector3(28, 0, 10),
                 width: 22, depth: 18, doors: ["south", "west"], wallColor: plaster)
        ]

        for room in rooms {
            addRoom(root, room, floor: floor, trim: trim)
        }

        // Walkable connectors between adjacent rooms.
        corridor(root, name: "westLobbyLink", from: SCNVector3(-11, 0, 39),
                 to: SCNVector3(-17, 0, 39), width: 5.0, floor: floor, wall: plaster)
        corridor(root, name: "eastLobbyLink", from: SCNVector3(11, 0, 39),
                 to: SCNVector3(17, 0, 39), width: 5.0, floor: floor, wall: plaster)
        corridor(root, name: "northLobbyLink", from: SCNVector3(0, 0, 48),
                 to: SCNVector3(0, 0, 59), width: 5.0, floor: floor, wall: plaster)
        corridor(root, name: "westUpperLink", from: SCNVector3(-11, 0, 68),
                 to: SCNVector3(-17, 0, 68), width: 5.0, floor: floor, wall: plaster)
        corridor(root, name: "eastUpperLink", from: SCNVector3(11, 0, 68),
                 to: SCNVector3(17, 0, 68), width: 5.0, floor: floor, wall: plaster)
        corridor(root, name: "westLowerLink", from: SCNVector3(-28, 0, 19),
                 to: SCNVector3(-28, 0, 30), width: 5.0, floor: floor, wall: plaster)
        corridor(root, name: "eastLowerLink", from: SCNVector3(28, 0, 19),
                 to: SCNVector3(28, 0, 30), width: 5.0, floor: floor, wall: plaster)

        // Landmark props help the new areas read as distinct spaces.
        addLobbyDesk(root, at: SCNVector3(0, 0, 40), wood: trim)
        addProjectorEquipment(root, at: SCNVector3(-31, 0, 42), metal: trim)
        addAlleyProps(root, at: SCNVector3(28, 0, 39), wood: trim)
        addUpperBalconyDetails(root, at: SCNVector3(0, 0, 68), trim: trim)
        addSurvivalLandmarks(root)
    }

    private static func addRoom(_ root: SCNNode, _ room: Room, floor: UIColor, trim: UIColor) {
        let x = room.center.x
        let z = room.center.z
        let y: Float = 3.9
        let h: Float = 7.8
        let t: Float = 0.45
        box(root, "kino_\(room.name)_floor", SCNVector3(x, -0.22, z),
            SCNVector3(room.width, 0.4, room.depth), floor)
        wall(root, name: "kino_\(room.name)_north", center: SCNVector3(x, y, z - room.depth/2),
             length: room.width, height: h, thickness: t, opening: room.doors.contains("north"), horizontal: true, color: room.wallColor)
        wall(root, name: "kino_\(room.name)_south", center: SCNVector3(x, y, z + room.depth/2),
             length: room.width, height: h, thickness: t, opening: room.doors.contains("south"), horizontal: true, color: room.wallColor)
        wall(root, name: "kino_\(room.name)_west", center: SCNVector3(x - room.width/2, y, z),
             length: room.depth, height: h, thickness: t, opening: room.doors.contains("west"), horizontal: false, color: room.wallColor)
        wall(root, name: "kino_\(room.name)_east", center: SCNVector3(x + room.width/2, y, z),
             length: room.depth, height: h, thickness: t, opening: room.doors.contains("east"), horizontal: false, color: room.wallColor)

        for side: Float in [-1, 1] {
            box(root, "kino_\(room.name)_trim_\(side)",
                SCNVector3(x + side * (room.width/2 - 0.5), 6.95, z),
                SCNVector3(0.18, 0.22, room.depth - 1), trim)
        }
        label(root, room.name, at: SCNVector3(x, 5.5, z - room.depth/2 + 0.65), color: trim)
    }

    private static func wall(_ root: SCNNode, name: String, center: SCNVector3,
                             length: Float, height: Float, thickness: Float,
                             opening: Bool, horizontal: Bool, color: UIColor) {
        let full = length
        let door: Float = 4.8
        let segment = (full - door) / 2
        if opening {
            for side: Float in [-1, 1] {
                let offset = side * (door/2 + segment/2)
                let pos = horizontal
                    ? SCNVector3(center.x + offset, center.y, center.z)
                    : SCNVector3(center.x, center.y, center.z + offset)
                let size = horizontal
                    ? SCNVector3(segment, height, thickness)
                    : SCNVector3(thickness, height, segment)
                box(root, name + "_part_\(side)", pos, size, color)
            }
            let lintelSize = horizontal ? SCNVector3(door, 0.55, thickness) : SCNVector3(thickness, 0.55, door)
            box(root, name + "_lintel", SCNVector3(center.x, center.y + height/2 - 0.28, center.z), lintelSize, color)
            for side: Float in [-1, 1] {
                let jambSize = horizontal ? SCNVector3(0.28, 4.8, thickness + 0.08) : SCNVector3(thickness + 0.08, 4.8, 0.28)
                let jambPos = horizontal
                    ? SCNVector3(center.x + side * door/2, 2.4, center.z)
                    : SCNVector3(center.x, 2.4, center.z + side * door/2)
                box(root, name + "_jamb_\(side)", jambPos, jambSize, UIColor(red: 0.52, green: 0.34, blue: 0.18, alpha: 1))
            }
        } else {
            let size = horizontal ? SCNVector3(full, height, thickness) : SCNVector3(thickness, height, full)
            box(root, name, center, size, color)
        }
    }

    private static func corridor(_ root: SCNNode, name: String, from: SCNVector3, to: SCNVector3,
                                 width: Float, floor: UIColor, wall: UIColor) {
        let dx = abs(to.x - from.x)
        let dz = abs(to.z - from.z)
        let length = max(dx, dz)
        let mid = SCNVector3((from.x + to.x)/2, 0, (from.z + to.z)/2)
        box(root, name + "_floor", SCNVector3(mid.x, -0.22, mid.z),
            SCNVector3(dx > dz ? length : width, 0.4, dz > dx ? length : width), floor)
        if dx > dz {
            for side: Float in [-1, 1] {
                box(root, name + "_wall_\(side)", SCNVector3(mid.x, 3.8, mid.z + side * width/2),
                    SCNVector3(length, 7.6, 0.35), wall)
            }
        } else {
            for side: Float in [-1, 1] {
                box(root, name + "_wall_\(side)", SCNVector3(mid.x + side * width/2, 3.8, mid.z),
                    SCNVector3(0.35, 7.6, length), wall)
            }
        }
    }

    /// Visual placeholders for the four perks and two classic interactable stations.
    /// Purchase, randomization and upgrade gameplay are not implemented yet.
    private static func addSurvivalLandmarks(_ root: SCNNode) {
        addPerkMachine(root, name: "Juggernog", at: SCNVector3(-8.2, 0, 40), accent: UIColor(red: 0.72, green: 0.12, blue: 0.10, alpha: 1))
        addPerkMachine(root, name: "SpeedCola", at: SCNVector3(8.2, 0, 40), accent: UIColor(red: 0.16, green: 0.55, blue: 0.24, alpha: 1))
        addPerkMachine(root, name: "QuickRevive", at: SCNVector3(-22, 0, 39), accent: UIColor(red: 0.12, green: 0.32, blue: 0.82, alpha: 1))
        addPerkMachine(root, name: "DoubleTap", at: SCNVector3(22, 0, 39), accent: UIColor(red: 0.72, green: 0.62, blue: 0.12, alpha: 1))
        addMysteryBox(root, at: SCNVector3(-28, 0, 67))
        addPackAPunch(root, at: SCNVector3(0, 0, 68))
        MapPerkMachineInstaller.install(mapID: "kino-der-toten", in: root)
    }

    private static func addPerkMachine(_ root: SCNNode, name: String, at p: SCNVector3, accent: UIColor) {
        // Distinct cabinet proportions based on the approved reference.
        let width: CGFloat
        let height: CGFloat
        let depth: CGFloat
        let symbol: String
        let title: String
        switch name {
        case "Juggernog":
            (width, height, depth, symbol, title) = (1.48, 3.15, 1.18, "cross.case.fill", "JUGGERNOG")
        case "SpeedCola":
            (width, height, depth, symbol, title) = (2.35, 2.72, 1.22, "figure.run", "SPEED COLA")
        case "QuickRevive":
            (width, height, depth, symbol, title) = (2.18, 2.12, 1.12, "cross.fill", "QUICK REVIVE")
        default:
            (width, height, depth, symbol, title) = (2.25, 3.08, 1.24, "burst.fill", "DOUBLE TAP")
        }

        let front = p.z - Float(depth / 2)
        let steel = UIColor(red: 0.075, green: 0.071, blue: 0.064, alpha: 1)
        let agedMetal = UIColor(red: 0.43, green: 0.34, blue: 0.23, alpha: 1)
        let enamel = UIColor(red: 0.76, green: 0.70, blue: 0.57, alpha: 1)

        func panel(_ suffix: String, x: CGFloat, y: CGFloat, z: CGFloat,
                   w: CGFloat, h: CGFloat, d: CGFloat, color: UIColor, bevel: CGFloat = 0.025) {
            let geometry = SCNBox(width: w, height: h, length: d, chamferRadius: bevel)
            geometry.firstMaterial = machineMaterial(color, roughness: 0.78, metallic: 0.24)
            let node = SCNNode(geometry: geometry)
            node.name = "kinoMachine\\(name)_\\(suffix)"
            node.position = SCNVector3(p.x + Float(x), Float(y), p.z + Float(z))
            root.addChildNode(node)
        }

        // Cabinet shell, enamel front, raised top and recessed base.
        panel("shell", x: 0, y: height * 0.5, z: 0, w: width, h: height, d: depth, color: steel, bevel: 0.07)
        panel("paintedFace", x: 0, y: height * 0.53, z: -depth * 0.505,
              w: width * 0.94, h: height * 0.84, d: 0.055, color: accent, bevel: 0.045)
        panel("topTrim", x: 0, y: height * 0.94, z: 0, w: width * 1.02, h: 0.15, d: depth * 1.03, color: agedMetal)
        panel("toeKick", x: 0, y: 0.14, z: 0, w: width * 1.02, h: 0.28, d: depth * 1.04, color: steel)

        // Cream nameplate and raised lettering.
        panel("signFrame", x: 0, y: height * 0.77, z: -depth * 0.55,
              w: width * 0.88, h: height * 0.19, d: 0.075, color: steel, bevel: 0.035)
        panel("sign", x: 0, y: height * 0.77, z: -depth * 0.60,
              w: width * 0.82, h: height * 0.145, d: 0.025, color: enamel, bevel: 0.018)
        addMachineText(root, name: "kinoMachine\\(name)_title", text: title,
                       at: SCNVector3(p.x, Float(height * 0.745), front - 0.105),
                       maxWidth: Float(width * 0.74),
                       color: UIColor(red: 0.20, green: 0.13, blue: 0.09, alpha: 1))

        // Round, backlit emblem with the matching perk symbol.
        let badgeRadius = min(width * 0.205, 0.36)
        let badge = SCNCylinder(radius: badgeRadius, height: 0.12)
        badge.radialSegmentCount = 32
        badge.firstMaterial = machineMaterial(agedMetal, roughness: 0.48, metallic: 0.62)
        let badgeNode = SCNNode(geometry: badge)
        badgeNode.name = "kinoMachine\\(name)_iconHousing"
        badgeNode.position = SCNVector3(p.x, Float(height + 0.28), front - 0.015)
        badgeNode.eulerAngles.x = Float.pi / 2
        root.addChildNode(badgeNode)

        let iconDisc = SCNCylinder(radius: badgeRadius * 0.82, height: 0.035)
        iconDisc.radialSegmentCount = 32
        iconDisc.firstMaterial = machineMaterial(accent, roughness: 0.4, metallic: 0.12, emission: accent)
        let discNode = SCNNode(geometry: iconDisc)
        discNode.name = "kinoMachine\\(name)_iconDisc"
        discNode.position = SCNVector3(p.x, Float(height + 0.28), front - 0.09)
        discNode.eulerAngles.x = Float.pi / 2
        root.addChildNode(discNode)

        if let image = UIImage(systemName: symbol)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
            let icon = SCNNode(geometry: SCNPlane(width: badgeRadius * 1.05, height: badgeRadius * 1.05))
            icon.name = "kinoMachine\\(name)_icon"
            icon.geometry?.firstMaterial?.diffuse.contents = image
            icon.geometry?.firstMaterial?.isDoubleSided = true
            icon.position = SCNVector3(p.x, Float(height + 0.28), front - 0.12)
            icon.eulerAngles.y = Float.pi
            root.addChildNode(icon)
        }

        // Framed glass window and two small bottles.
        let windowY = height * 0.44
        panel("windowFrame", x: 0, y: windowY, z: -depth * 0.56,
              w: width * 0.43, h: height * 0.27, d: 0.08, color: agedMetal, bevel: 0.035)
        panel("windowGlass", x: 0, y: windowY, z: -depth * 0.61,
              w: width * 0.36, h: height * 0.22, d: 0.025,
              color: UIColor(red: 0.025, green: 0.035, blue: 0.035, alpha: 1), bevel: 0.015)
        for side: CGFloat in [-1, 1] {
            let bottle = SCNCylinder(radius: 0.105, height: height * 0.16)
            bottle.radialSegmentCount = 18
            bottle.firstMaterial = machineMaterial(accent.withAlphaComponent(0.92), roughness: 0.24, metallic: 0.05,
                                                    emission: accent.withAlphaComponent(0.12))
            let bottleNode = SCNNode(geometry: bottle)
            bottleNode.name = "kinoMachine\\(name)_bottle"
            bottleNode.position = SCNVector3(p.x + Float(side * width * 0.095), Float(windowY), front - 0.16)
            root.addChildNode(bottleNode)
            let cap = SCNCylinder(radius: 0.055, height: 0.07)
            cap.firstMaterial = machineMaterial(enamel, roughness: 0.36, metallic: 0.55)
            let capNode = SCNNode(geometry: cap)
            capNode.position = SCNVector3(bottleNode.position.x, Float(windowY + height * 0.09), front - 0.16)
            root.addChildNode(capNode)
        }

        // Coin mechanism, push button, lower grille and dispensing hatch.
        panel("coinPanel", x: width * 0.31, y: height * 0.43, z: -depth * 0.56,
              w: width * 0.18, h: height * 0.27, d: 0.075, color: agedMetal)
        panel("coinSlot", x: width * 0.31, y: height * 0.50, z: -depth * 0.62,
              w: width * 0.105, h: 0.04, d: 0.025, color: steel, bevel: 0.006)
        let button = SCNCylinder(radius: 0.105, height: 0.055)
        button.firstMaterial = machineMaterial(enamel, roughness: 0.32, metallic: 0.65)
        let buttonNode = SCNNode(geometry: button)
        buttonNode.name = "kinoMachine\\(name)_purchaseButton"
        buttonNode.position = SCNVector3(p.x + Float(width * 0.31), Float(height * 0.34), front - 0.12)
        buttonNode.eulerAngles.x = Float.pi / 2
        root.addChildNode(buttonNode)
        panel("ventBacking", x: -width * 0.22, y: height * 0.16, z: -depth * 0.56,
              w: width * 0.31, h: height * 0.12, d: 0.07, color: steel)
        for line in 0..<5 {
            panel("vent\\(line)", x: -width * 0.22, y: height * 0.16 - 0.075 + CGFloat(line) * 0.035,
                  z: -depth * 0.62, w: width * 0.25, h: 0.012, d: 0.02, color: agedMetal, bevel: 0.003)
        }
        panel("bottleDispenser", x: width * 0.31, y: height * 0.13, z: -depth * 0.56,
              w: width * 0.18, h: height * 0.12, d: 0.07, color: steel)

        // Four visible corner fasteners.
        for side: CGFloat in [-1, 1] {
            for level: CGFloat in [0.30, 0.88] {
                let rivet = SCNSphere(radius: 0.032)
                rivet.firstMaterial = machineMaterial(agedMetal, roughness: 0.42, metallic: 0.7)
                let node = SCNNode(geometry: rivet)
                node.name = "kinoMachine\\(name)_rivet"
                node.position = SCNVector3(p.x + Float(side * width * 0.43), Float(height * level), front - 0.08)
                root.addChildNode(node)
            }
        }
    }

    private static func addMachineText(_ root: SCNNode, name: String, text: String,
                                       at position: SCNVector3, maxWidth: Float, color: UIColor) {
        let geometry = SCNText(string: text, extrusionDepth: 0.003)
        geometry.font = UIFont.systemFont(ofSize: 0.20, weight: .black)
        geometry.flatness = 0.12
        geometry.firstMaterial = machineMaterial(color, roughness: 0.9, metallic: 0)
        let node = SCNNode(geometry: geometry)
        node.name = name
        let (minimum, maximum) = geometry.boundingBox
        let naturalWidth = CGFloat(maximum.x - minimum.x)
        let scale = naturalWidth > 0 ? min(1.0, CGFloat(maxWidth) / naturalWidth) : 1.0
        node.scale = SCNVector3(Float(scale), Float(scale), Float(scale))
        node.position = position
        node.eulerAngles.y = Float.pi
        root.addChildNode(node)
    }

    private static func machineMaterial(_ color: UIColor, roughness: CGFloat,
                                        metallic: CGFloat, emission: UIColor = .black) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.emission.contents = emission
        material.lightingModel = .physicallyBased
        material.roughness.contents = roughness
        material.metalness.contents = metallic
        return material
    }

    private static func addMysteryBox(_ root: SCNNode, at p: SCNVector3) {
        box(root, "kinoMysteryBox_base", SCNVector3(p.x, 0.65, p.z),
            SCNVector3(2.4, 1.3, 1.5), UIColor(red: 0.28, green: 0.16, blue: 0.07, alpha: 1))
        box(root, "kinoMysteryBox_lid", SCNVector3(p.x, 1.35, p.z),
            SCNVector3(2.5, 0.22, 1.6), UIColor(red: 0.68, green: 0.48, blue: 0.17, alpha: 1))
        box(root, "kinoMysteryBox_glow", SCNVector3(p.x, 1.0, p.z - 0.78),
            SCNVector3(1.2, 0.12, 0.06), UIColor(red: 0.25, green: 0.55, blue: 0.95, alpha: 1))
    }

    private static func addPackAPunch(_ root: SCNNode, at p: SCNVector3) {
        box(root, "kinoPackAPunch_base", SCNVector3(p.x, 0.65, p.z - 5),
            SCNVector3(3.0, 1.3, 2.2), UIColor(red: 0.12, green: 0.16, blue: 0.22, alpha: 1))
        box(root, "kinoPackAPunch_top", SCNVector3(p.x, 1.45, p.z - 5),
            SCNVector3(2.6, 0.35, 1.9), UIColor(red: 0.20, green: 0.48, blue: 0.78, alpha: 1))
        box(root, "kinoPackAPunch_light", SCNVector3(p.x, 2.0, p.z - 5),
            SCNVector3(1.8, 0.08, 0.08), UIColor(red: 0.28, green: 0.68, blue: 1, alpha: 1))
    }

    private static func addLobbyDesk(_ root: SCNNode, at p: SCNVector3, wood: UIColor) {
        box(root, "kinoLobbyCounter", SCNVector3(p.x, 0.75, p.z - 3),
            SCNVector3(7, 1.5, 1.2), wood)
        box(root, "kinoLobbyCounterTop", SCNVector3(p.x, 1.55, p.z - 3),
            SCNVector3(7.3, 0.16, 1.4), UIColor(red: 0.12, green: 0.08, blue: 0.06, alpha: 1))
        for i in 0..<4 {
            box(root, "kinoLobbyPillar_\(i)", SCNVector3(p.x - 8 + Float(i) * 5.3, 3.5, p.z + 6),
                SCNVector3(0.65, 7, 0.65), wood)
        }
    }

    private static func addProjectorEquipment(_ root: SCNNode, at p: SCNVector3, metal: UIColor) {
        box(root, "kinoProjectorCabinet", SCNVector3(p.x, 1.2, p.z),
            SCNVector3(2.4, 2.4, 2.0), UIColor(white: 0.09, alpha: 1))
        let lens = SCNNode(geometry: SCNCylinder(radius: 0.34, height: 0.55))
        lens.name = "kinoProjectorLens"
        lens.position = SCNVector3(p.x, 1.8, p.z - 1.15)
        lens.eulerAngles.x = Float.pi/2
        lens.geometry?.firstMaterial = material(metal, emissive: true)
        root.addChildNode(lens)
        box(root, "kinoProjectorBeamMarker", SCNVector3(p.x, 3.4, p.z - 5),
            SCNVector3(0.08, 0.08, 9), UIColor(red: 0.8, green: 0.65, blue: 0.35, alpha: 0.25))
    }

    private static func addAlleyProps(_ root: SCNNode, at p: SCNVector3, wood: UIColor) {
        for i in 0..<5 {
            let x = p.x - 8 + Float(i) * 3.8
            box(root, "kinoAlleyCrate_\(i)", SCNVector3(x, 0.75, p.z + 4),
                SCNVector3(2.2, 1.5, 1.8), wood)
        }
        for i in 0..<4 {
            box(root, "kinoAlleyPipe_\(i)", SCNVector3(p.x - 7 + Float(i) * 4.5, 3.2, p.z - 5),
                SCNVector3(0.18, 5.8, 0.18), UIColor(white: 0.12, alpha: 1))
        }
    }

    private static func addUpperBalconyDetails(_ root: SCNNode, at p: SCNVector3, trim: UIColor) {
        for i in 0..<9 {
            let x = p.x - 8 + Float(i) * 2
            box(root, "kinoUpperBaluster_\(i)", SCNVector3(x, 1.4, p.z + 6),
                SCNVector3(0.12, 2.8, 0.12), trim)
        }
        box(root, "kinoUpperRail", SCNVector3(p.x, 2.8, p.z + 6),
            SCNVector3(18, 0.2, 0.25), trim)
    }

    private static func label(_ root: SCNNode, _ text: String, at position: SCNVector3, color: UIColor) {
        let geometry = SCNText(string: text, extrusionDepth: 0.02)
        geometry.font = UIFont.systemFont(ofSize: 0.65, weight: .heavy)
        geometry.flatness = 0.2
        geometry.firstMaterial = material(color, emissive: true)
        let node = SCNNode(geometry: geometry)
        node.name = "kinoAreaLabel_\(text)"
        node.position = position
        node.scale = SCNVector3(0.8, 0.8, 0.8)
        root.addChildNode(node)
    }

    private static func box(_ root: SCNNode, _ name: String, _ position: SCNVector3,
                            _ size: SCNVector3, _ color: UIColor) {
        let geometry = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y),
                              length: CGFloat(size.z), chamferRadius: 0.04)
        geometry.firstMaterial = material(color)
        KinoTextureLibrary.apply(to: geometry, named: name)
        let node = SCNNode(geometry: geometry)
        node.name = name
        node.position = position
        root.addChildNode(node)
    }

    private static func material(_ color: UIColor, emissive: Bool = false) -> SCNMaterial {
        let value = SCNMaterial()
        value.diffuse.contents = color
        value.emission.contents = emissive ? color : UIColor.black
        value.lightingModel = .physicallyBased
        value.roughness.contents = 0.78
        return value
    }
}
