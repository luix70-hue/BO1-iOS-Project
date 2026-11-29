import SceneKit
import UIKit

/// Reusable original 3D perk-machine prefabs for maps that feature these perks.
/// These are game-ready procedural props; they do not contain extracted BO1 textures.
enum ExclusivePerkMachineAssets {
    enum Perk: String, CaseIterable {
        case staminUp
        case phdFlopper
        case deadshotDaiquiri
        case muleKick

        var title: String {
            switch self {
            case .staminUp: return "STAMIN-UP"
            case .phdFlopper: return "PhD FLOPPER"
            case .deadshotDaiquiri: return "DEADSHOT DAIQUIRI"
            case .muleKick: return "MULE KICK"
            }
        }

        var symbol: String {
            switch self {
            case .staminUp: return "figure.run"
            case .phdFlopper: return "atom"
            case .deadshotDaiquiri: return "scope"
            case .muleKick: return "shoe"
            }
        }

        var enamel: UIColor {
            switch self {
            case .staminUp: return UIColor(red: 0.78, green: 0.39, blue: 0.08, alpha: 1)
            case .phdFlopper: return UIColor(red: 0.16, green: 0.22, blue: 0.52, alpha: 1)
            case .deadshotDaiquiri: return UIColor(red: 0.105, green: 0.105, blue: 0.10, alpha: 1)
            case .muleKick: return UIColor(red: 0.12, green: 0.34, blue: 0.18, alpha: 1)
            }
        }

        var badge: UIColor {
            switch self {
            case .staminUp: return UIColor(red: 0.95, green: 0.57, blue: 0.12, alpha: 1)
            case .phdFlopper: return UIColor(red: 0.22, green: 0.38, blue: 0.82, alpha: 1)
            case .deadshotDaiquiri: return UIColor(red: 0.34, green: 0.33, blue: 0.30, alpha: 1)
            case .muleKick: return UIColor(red: 0.72, green: 0.15, blue: 0.12, alpha: 1)
            }
        }
    }

    /// Creates one complete, low-poly SceneKit cabinet ready to add to a map root.
    static func make(_ perk: Perk) -> SCNNode {
        let root = SCNNode()
        root.name = "exclusivePerkMachine_\(perk.rawValue)"

        let width: CGFloat = perk == .staminUp ? 1.55 : 1.62
        let height: CGFloat = perk == .muleKick ? 2.75 : 2.90
        let depth: CGFloat = 1.12
        let front = -depth / 2
        let darkSteel = UIColor(red: 0.075, green: 0.071, blue: 0.065, alpha: 1)
        let wornMetal = UIColor(red: 0.40, green: 0.34, blue: 0.25, alpha: 1)
        let ivory = UIColor(red: 0.78, green: 0.72, blue: 0.59, alpha: 1)

        func panel(_ name: String, x: CGFloat, y: CGFloat, z: CGFloat,
                   w: CGFloat, h: CGFloat, d: CGFloat, color: UIColor, bevel: CGFloat = 0.025) {
            let geometry = SCNBox(width: w, height: h, length: d, chamferRadius: bevel)
            geometry.firstMaterial = material(color, roughness: 0.78, metalness: 0.22)
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = SCNVector3(x, y, z)
            root.addChildNode(node)
        }

        // Heavy cabinet, raised trim and painted enamel front.
        panel("cabinet", x: 0, y: height/2, z: 0, w: width, h: height, d: depth, color: darkSteel, bevel: 0.07)
        panel("enamelFront", x: 0, y: height*0.51, z: front-0.025,
              w: width*0.94, h: height*0.82, d: 0.055, color: perk.enamel, bevel: 0.045)
        panel("topCap", x: 0, y: height*0.94, z: 0, w: width*1.02, h: 0.15, d: depth*1.04, color: wornMetal)
        panel("baseTrim", x: 0, y: 0.13, z: 0, w: width*1.02, h: 0.25, d: depth*1.04, color: darkSteel)

        // Distinctive Mule Kick tricolour side/front striping.
        if perk == .muleKick {
            panel("muleKickRedStripe", x: -width*0.29, y: height*0.48, z: front-0.065,
                  w: width*0.13, h: height*0.70, d: 0.025,
                  color: UIColor(red: 0.65, green: 0.12, blue: 0.10, alpha: 1))
            panel("muleKickIvoryStripe", x: width*0.29, y: height*0.48, z: front-0.065,
                  w: width*0.13, h: height*0.70, d: 0.025, color: ivory)
        }

        // Enamel nameplate and raised lettering.
        panel("nameplateFrame", x: 0, y: height*0.79, z: front-0.055,
              w: width*0.88, h: 0.47, d: 0.08, color: wornMetal)
        panel("nameplate", x: 0, y: height*0.79, z: front-0.105,
              w: width*0.82, h: 0.39, d: 0.025,
              color: perk == .deadshotDaiquiri ? darkSteel : ivory)
        let lettering = SCNText(string: perk.title, extrusionDepth: 0.006)
        lettering.font = UIFont(name: "Georgia-Bold", size: 0.19)
        lettering.flatness = 0.15
        lettering.firstMaterial = material(perk == .deadshotDaiquiri ? ivory : darkSteel, roughness: 0.9, metalness: 0)
        let titleNode = SCNNode(geometry: lettering)
        titleNode.name = "machineTitle"
        let bounds = lettering.boundingBox
        let titleWidth = max(0.01, bounds.max.x - bounds.min.x)
        let titleScale = Float(min(CGFloat(1.0), (width * 0.76) / CGFloat(titleWidth)))
        titleNode.scale = SCNVector3(titleScale, titleScale, titleScale)
        titleNode.position = SCNVector3(Float(-(CGFloat(titleWidth) * CGFloat(titleScale)) / 2.0), Float(height * 0.755), Float(front - 0.13))
        titleNode.eulerAngles.y = Float.pi
        root.addChildNode(titleNode)

        // Round backlit perk emblem.
        let badge = SCNCylinder(radius: 0.34, height: 0.12)
        badge.radialSegmentCount = 32
        badge.firstMaterial = material(wornMetal, roughness: 0.42, metalness: 0.62)
        let badgeNode = SCNNode(geometry: badge)
        badgeNode.name = "perkBadgeHousing"
        badgeNode.position = SCNVector3(0, Float(height+0.28), Float(front))
        badgeNode.eulerAngles.x = Float.pi/2
        root.addChildNode(badgeNode)

        let badgeFace = SCNCylinder(radius: 0.285, height: 0.035)
        badgeFace.radialSegmentCount = 32
        badgeFace.firstMaterial = material(perk.badge, roughness: 0.38, metalness: 0.15, emission: perk.badge)
        let faceNode = SCNNode(geometry: badgeFace)
        faceNode.name = "perkBadgeFace"
        faceNode.position = SCNVector3(0, Float(height+0.28), Float(front-0.075))
        faceNode.eulerAngles.x = Float.pi/2
        root.addChildNode(faceNode)

        if let image = UIImage(systemName: perk.symbol)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
            let icon = SCNNode(geometry: SCNPlane(width: 0.43, height: 0.43))
            icon.name = "perkSymbol"
            icon.geometry?.firstMaterial?.diffuse.contents = image
            icon.geometry?.firstMaterial?.isDoubleSided = true
            icon.position = SCNVector3(0, Float(height+0.28), Float(front-0.105))
            icon.eulerAngles.y = Float.pi
            root.addChildNode(icon)
        }

        // Bottle window, two illuminated bottles, coin slot and lower grille.
        panel("bottleWindowFrame", x: 0, y: height*0.43, z: front-0.055,
              w: 0.72, h: 0.82, d: 0.08, color: wornMetal)
        panel("bottleWindowGlass", x: 0, y: height*0.43, z: front-0.105,
              w: 0.61, h: 0.71, d: 0.025,
              color: UIColor(red: 0.025, green: 0.035, blue: 0.035, alpha: 1))
        for side: CGFloat in [-1, 1] {
            let bottle = SCNCylinder(radius: 0.095, height: 0.43)
            bottle.radialSegmentCount = 18
            bottle.firstMaterial = material(perk.badge, roughness: 0.22, metalness: 0.05, emission: perk.badge.withAlphaComponent(0.10))
            let bottleNode = SCNNode(geometry: bottle)
            bottleNode.name = "perkBottle"
            bottleNode.position = SCNVector3(Float(side * 0.17), Float(height * 0.43), Float(front - 0.15))
            root.addChildNode(bottleNode)
        }
        panel("coinPlate", x: width*0.31, y: height*0.44, z: front-0.055,
              w: 0.27, h: 0.66, d: 0.07, color: wornMetal)
        panel("coinSlot", x: width*0.31, y: height*0.51, z: front-0.105,
              w: 0.15, h: 0.035, d: 0.02, color: darkSteel, bevel: 0.005)
        panel("lowerVentBacking", x: -width*0.24, y: height*0.15, z: front-0.055,
              w: 0.48, h: 0.30, d: 0.07, color: darkSteel)
        for line in 0..<5 {
            panel("ventSlat_\(line)", x: -width*0.24, y: height*0.15-0.09+CGFloat(line)*0.045,
                  z: front-0.105, w: 0.40, h: 0.018, d: 0.02, color: wornMetal, bevel: 0.004)
        }
        return root
    }

    /// Adds the selected prefabs to a map scene at explicit world-space positions.
    static func install(_ perks: [Perk], in root: SCNNode, positions: [Perk: SCNVector3]) {
        for perk in perks {
            guard let position = positions[perk] else { continue }
            let machine = make(perk)
            machine.position = position
            root.addChildNode(machine)
        }
    }

    private static func material(_ color: UIColor, roughness: CGFloat,
                                 metalness: CGFloat, emission: UIColor = .black) -> SCNMaterial {
        let value = SCNMaterial()
        value.diffuse.contents = color
        value.emission.contents = emission
        value.lightingModel = .physicallyBased
        value.roughness.contents = roughness
        value.metalness.contents = metalness
        return value
    }
}
