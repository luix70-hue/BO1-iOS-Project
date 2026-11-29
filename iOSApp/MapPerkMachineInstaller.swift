import SceneKit
import UIKit

/// Places the BO1 perk-machine set as lightweight scene props.
/// This is visual placement only; purchases, points and perk effects are separate gameplay work.
enum MapPerkMachineInstaller {
    private struct ClassicPerk {
        let id: String
        let title: String
        let symbol: String
        let color: UIColor
    }

    private static let classics: [ClassicPerk] = [
        ClassicPerk(id: "juggernog", title: "JUGGERNOG", symbol: "cross.case.fill",
                    color: UIColor(red: 0.72, green: 0.12, blue: 0.10, alpha: 1)),
        ClassicPerk(id: "speed-cola", title: "SPEED COLA", symbol: "figure.run",
                    color: UIColor(red: 0.16, green: 0.55, blue: 0.24, alpha: 1)),
        ClassicPerk(id: "quick-revive", title: "QUICK REVIVE", symbol: "cross.fill",
                    color: UIColor(red: 0.12, green: 0.32, blue: 0.82, alpha: 1)),
        ClassicPerk(id: "double-tap", title: "DOUBLE TAP", symbol: "burst.fill",
                    color: UIColor(red: 0.72, green: 0.62, blue: 0.12, alpha: 1))
    ]

    static func install(mapID: String, in root: SCNNode) {
        let classicIDs: Set<String>
        let exclusive: [ExclusivePerkMachineAssets.Perk]

        switch mapID {
        case "kino-der-toten":
            classicIDs = []
            exclusive = [.muleKick]
        case "five":
            classicIDs = Set(["juggernog", "speed-cola", "quick-revive", "double-tap"])
            exclusive = [.muleKick]
        case "ascension":
            classicIDs = Set(["juggernog", "speed-cola", "quick-revive"])
            exclusive = [.staminUp, .phdFlopper, .muleKick]
        case "call-of-the-dead":
            classicIDs = Set(["juggernog", "speed-cola", "quick-revive", "double-tap"])
            exclusive = [.staminUp, .phdFlopper, .deadshotDaiquiri, .muleKick]
        case "shangri-la":
            classicIDs = Set(["juggernog", "speed-cola", "quick-revive", "double-tap"])
            exclusive = [.staminUp, .phdFlopper, .deadshotDaiquiri, .muleKick]
        case "moon":
            classicIDs = Set(["juggernog", "speed-cola", "quick-revive", "double-tap"])
            exclusive = [.staminUp, .phdFlopper, .deadshotDaiquiri, .muleKick]
        case "nacht-der-untoten":
            classicIDs = []
            exclusive = [.muleKick]
        case "verruckt", "shi-no-numa", "der-riese":
            classicIDs = Set(["juggernog", "speed-cola", "quick-revive", "double-tap"])
            exclusive = [.muleKick]
        default:
            classicIDs = []
            exclusive = []
        }

        // Keep the Kino remaster machines already authored in KinoDerTotenExpansion.
        if mapID != "kino-der-toten" {
            let selected = classics.filter { classicIDs.contains($0.id) }
            for (index, perk) in selected.enumerated() {
                let positions: [SCNVector3] = [
                    SCNVector3(-7.0, 0, -13.0),
                    SCNVector3(7.0, 0, -13.0),
                    SCNVector3(-7.0, 0, -3.0),
                    SCNVector3(7.0, 0, -3.0)
                ]
                root.addChildNode(makeClassicMachine(perk, at: positions[index]))
            }
        }

        let exclusivePositions: [SCNVector3] = [
            SCNVector3(-14.0, 0, -25.0),
            SCNVector3(-5.0, 0, -25.0),
            SCNVector3(5.0, 0, -25.0),
            SCNVector3(14.0, 0, -25.0)
        ]
        var positions: [ExclusivePerkMachineAssets.Perk: SCNVector3] = [:]
        for (index, perk) in exclusive.enumerated() where index < exclusivePositions.count {
            positions[perk] = exclusivePositions[index]
        }
        ExclusivePerkMachineAssets.install(exclusive, in: root, positions: positions)
    }

    private static func makeClassicMachine(_ perk: ClassicPerk, at position: SCNVector3) -> SCNNode {
        let root = SCNNode()
        root.name = "classicPerkMachine_\(perk.id)"
        let shell = UIColor(red: 0.075, green: 0.071, blue: 0.064, alpha: 1)
        let metal = UIColor(red: 0.43, green: 0.34, blue: 0.23, alpha: 1)
        let ivory = UIColor(red: 0.78, green: 0.72, blue: 0.59, alpha: 1)

        func addBox(_ name: String, _ size: SCNVector3, _ point: SCNVector3, _ color: UIColor) {
            let geometry = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y),
                                  length: CGFloat(size.z), chamferRadius: 0.045)
            let material = SCNMaterial()
            material.diffuse.contents = color
            material.roughness.contents = 0.78
            material.metalness.contents = 0.18
            geometry.firstMaterial = material
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = point
            root.addChildNode(node)
        }

        addBox("cabinet", SCNVector3(1.55, 2.75, 1.05), SCNVector3(0, 1.375, 0), shell)
        addBox("enamel", SCNVector3(1.45, 2.35, 0.055), SCNVector3(0, 1.42, -0.55), perk.color)
        addBox("nameplate", SCNVector3(1.32, 0.34, 0.06), SCNVector3(0, 2.12, -0.59), ivory)

        let text = SCNText(string: perk.title, extrusionDepth: 0.004)
        text.font = UIFont.systemFont(ofSize: 0.18, weight: .black)
        text.firstMaterial?.diffuse.contents = shell
        let title = SCNNode(geometry: text)
        title.name = "perkTitle"
        let bounds = text.boundingBox
        let textWidth = max(0.01, bounds.max.x - bounds.min.x)
        let scale = min(1.0, 1.12 / textWidth)
        title.scale = SCNVector3(scale, scale, scale)
        title.position = SCNVector3(-textWidth * scale / 2, 2.06, -0.64)
        title.eulerAngles.y = Float.pi
        root.addChildNode(title)

        let badge = SCNCylinder(radius: 0.27, height: 0.09)
        badge.firstMaterial?.diffuse.contents = metal
        let badgeNode = SCNNode(geometry: badge)
        badgeNode.position = SCNVector3(0, 2.95, -0.48)
        badgeNode.eulerAngles.x = Float.pi / 2
        root.addChildNode(badgeNode)

        let disc = SCNCylinder(radius: 0.22, height: 0.035)
        disc.firstMaterial?.diffuse.contents = perk.color
        disc.firstMaterial?.emission.contents = perk.color
        let discNode = SCNNode(geometry: disc)
        discNode.position = SCNVector3(0, 2.95, -0.55)
        discNode.eulerAngles.x = Float.pi / 2
        root.addChildNode(discNode)

        if let image = UIImage(systemName: perk.symbol)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
            let icon = SCNNode(geometry: SCNPlane(width: 0.30, height: 0.30))
            icon.geometry?.firstMaterial?.diffuse.contents = image
            icon.geometry?.firstMaterial?.isDoubleSided = true
            icon.position = SCNVector3(0, 2.95, -0.59)
            root.addChildNode(icon)
        }

        addBox("glass", SCNVector3(0.62, 0.55, 0.035), SCNVector3(0, 1.18, -0.59),
               UIColor(red: 0.035, green: 0.045, blue: 0.05, alpha: 1))
        for x: Float in [-0.16, 0.16] {
            let bottle = SCNCylinder(radius: 0.075, height: 0.32)
            bottle.firstMaterial?.diffuse.contents = perk.color
            let node = SCNNode(geometry: bottle)
            node.position = SCNVector3(x, 1.18, -0.65)
            root.addChildNode(node)
        }
        root.position = position
        return root
    }
}
