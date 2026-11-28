import Foundation
import UIKit
import SceneKit
import simd

public enum WorldInteraction: String, CaseIterable, Equatable {
    case mysteryBox, packAPunch, juggernog, quickRevive, speedCola
    case doubleTap, staminUp, deadshot, phdFlopper, muleKick
    case wallMP40, wallCommando
}

public enum WorldInteractionResult {
    case mysteryBox(MysteryBoxResult)
    case packAPunch(PackAPunchResult)
    case perk(PerkPurchaseResult)
    case wallBuy(WallBuyResult)
    case unavailable
}

/// Original placeholder props plus bindings to the existing gameplay systems.
/// The generated meshes are project-authored; no .ff/.ipak model data is decoded.
public final class InteractiveWorldController {
    public let mysteryBox: MysteryBoxAndWallBuys
    private weak var sceneRoot: SCNNode?
    private var nodes: [WorldInteraction: SCNNode] = [:]
    private var boxLid: SCNNode?
    private var displayedWeapon: SCNNode?
    private var teddyBearNode: SCNNode?
    private var animationClock: Float = 0

    public init(boxPosition: SIMD3<Float> = SIMD3<Float>(0, 0, -4),
                relocationPoints: [SIMD3<Float>] = [
                    SIMD3<Float>(-5, 0, -3), SIMD3<Float>(5, 0, -3),
                    SIMD3<Float>(0, 0, 5)
                ]) {
        mysteryBox = MysteryBoxAndWallBuys(boxPosition: boxPosition,
                                           relocationPoints: relocationPoints)
    }

    public func installVisuals(in scene: SCNScene) {
        sceneRoot?.enumerateChildNodes { node, _ in
            if node.name?.hasPrefix("nightShiftInteractive_") == true {
                node.removeFromParentNode()
            }
        }
        sceneRoot = scene.rootNode
        nodes.removeAll(keepingCapacity: true)

        let box = makeProp(name: "mysteryBox", color: UIColor(red: 0.35, green: 0.19, blue: 0.08, alpha: 1),
                           position: SCNVector3(mysteryBox.boxPosition.x, 0.55, mysteryBox.boxPosition.z))
        let lid = SCNNode(geometry: SCNBox(width: 1.18, height: 0.16, length: 0.82, chamferRadius: 0.08))
        lid.name = "nightShiftInteractive_boxLid"
        lid.position = SCNVector3(0, 0.48, 0)
        lid.geometry?.firstMaterial = material(UIColor(red: 0.58, green: 0.31, blue: 0.10, alpha: 1))
        box.addChildNode(lid)
        boxLid = lid
        nodes[.mysteryBox] = box

        nodes[.packAPunch] = makeProp(name: "packAPunch", color: UIColor(red: 0.08, green: 0.34, blue: 0.48, alpha: 1),
                                      position: SCNVector3(4, 0.75, -5))
        let perks: [(WorldInteraction, UIColor, SCNVector3)] = [
            (.juggernog, .systemRed, SCNVector3(-5, 0.8, -5)),
            (.quickRevive, .systemBlue, SCNVector3(-3, 0.8, -5)),
            (.speedCola, .systemGreen, SCNVector3(-1, 0.8, -5)),
            (.doubleTap, .systemOrange, SCNVector3(1, 0.8, -5)),
            (.staminUp, .systemYellow, SCNVector3(3, 0.8, -5)),
            (.deadshot, .systemPurple, SCNVector3(5, 0.8, -5)),
            (.phdFlopper, .systemTeal, SCNVector3(-5, 0.8, -8)),
            (.muleKick, .systemIndigo, SCNVector3(-3, 0.8, -8))
        ]
        for (id, color, position) in perks {
            nodes[id] = makeProp(name: id.rawValue, color: color, position: position)
        }
        nodes[.wallMP40] = makeProp(name: "wallMP40", color: .darkGray, position: SCNVector3(-7, 0.65, 1))
        nodes[.wallCommando] = makeProp(name: "wallCommando", color: .gray, position: SCNVector3(7, 0.65, 1))
    }

    @discardableResult
    public func interact(_ target: WorldInteraction,
                         player: inout PlayerPerkState,
                         weapons: WeaponController,
                         replacingActive: Bool = false) -> WorldInteractionResult {
        switch target {
        case .mysteryBox:
            let result = mysteryBox.openBox(player: &player)
            if case .started = result { animateBoxOpening() }
            return .mysteryBox(result)
        case .packAPunch:
            return .packAPunch(mysteryBox.usePackAPunch(player: &player, weapons: weapons))
        case .juggernog: return .perk(player.purchase(.juggernog))
        case .quickRevive: return .perk(player.purchase(.quickRevive))
        case .speedCola: return .perk(player.purchase(.speedCola))
        case .doubleTap: return .perk(player.purchase(.doubleTapRootBeer))
        case .staminUp: return .perk(player.purchase(.staminUp))
        case .deadshot: return .perk(player.purchase(.deadshotDaiquiri))
        case .phdFlopper: return .perk(player.purchase(.phdFlopper))
        case .muleKick: return .perk(player.purchase(.muleKick))
        case .wallMP40, .wallCommando:
            let id = target == .wallMP40 ? "wall_mp40" : "wall_commando"
            guard let definition = WallBuyCatalog.all.first(where: { $0.id == id }) else { return .unavailable }
            return .wallBuy(mysteryBox.purchaseWallWeapon(definition, player: &player,
                                                           weapons: weapons, replacingActive: replacingActive))
        }
    }

    @discardableResult
    public func collectMysteryBoxWeapon(using weapons: WeaponController,
                                        replacingActive: Bool = false) -> MysteryBoxResult {
        let result = mysteryBox.collectWeapon(using: weapons, replacingActive: replacingActive)
        if case .weaponCollected = result {
            displayedWeapon?.removeFromParentNode()
            displayedWeapon = nil
        }
        return result
    }

    public func update(deltaTime: Float) {
        let dt = min(max(deltaTime, 0), 0.1)
        mysteryBox.tick(deltaTime: dt)
        animationClock += dt
        if case .rolling = mysteryBox.phase {
            displayedWeapon?.removeFromParentNode()
            displayedWeapon = nil
        }
        if case .weaponReady(let weapon, _) = mysteryBox.phase, displayedWeapon == nil {
            let item = SCNNode(geometry: SCNSphere(radius: 0.22))
            item.name = "nightShiftInteractive_rollingWeapon"
            item.geometry?.firstMaterial = material(.systemTeal, emissive: .cyan)
            item.position = SCNVector3(mysteryBox.boxPosition.x, 1.8, mysteryBox.boxPosition.z)
            sceneRoot?.addChildNode(item)
            item.runAction(.repeatForever(.sequence([
                .moveBy(x: 0, y: 0.18, z: 0, duration: 0.45),
                .moveBy(x: 0, y: -0.18, z: 0, duration: 0.45),
                .rotateBy(x: 0, y: .pi * 2, z: 0, duration: 0.9)
            ])))
            displayedWeapon = item
            _ = weapon
        }
        if case .teddyBear = mysteryBox.phase, teddyBearNode == nil {
            let bear = SCNNode(geometry: SCNSphere(radius: 0.2))
            bear.name = "nightShiftInteractive_teddyPlaceholder"
            bear.geometry?.firstMaterial = material(.systemBrown)
            bear.position = SCNVector3(mysteryBox.boxPosition.x, 1.25, mysteryBox.boxPosition.z)
            sceneRoot?.addChildNode(bear)
            teddyBearNode = bear
        }
        let target = SCNVector3(mysteryBox.boxPosition.x, 0.55, mysteryBox.boxPosition.z)
        nodes[.mysteryBox]?.position = target
    }

    public func acknowledgeTeddyBear() {
        mysteryBox.acknowledgeTeddyBear()
        teddyBearNode?.removeFromParentNode()
        teddyBearNode = nil
    }

    /// Removes generated nodes and releases references when a map is unloaded.
    public func unloadMap() {
        nodes.values.forEach { $0.removeFromParentNode() }
        displayedWeapon?.removeFromParentNode()
        displayedWeapon = nil
        teddyBearNode?.removeFromParentNode()
        teddyBearNode = nil
        nodes.removeAll(keepingCapacity: false)
        boxLid = nil
        sceneRoot = nil
    }

    public static func installVisuals(in scene: SCNScene) {
        InteractiveWorldController().installVisuals(in: scene)
    }

    private func animateBoxOpening() {
        guard let lid = boxLid else { return }
        lid.removeAllActions()
        lid.runAction(.sequence([
            .rotateTo(x: -.pi * 0.72, y: 0, z: 0, duration: 0.35, usesShortestUnitArc: true),
            .wait(duration: 4),
            .rotateTo(x: 0, y: 0, z: 0, duration: 0.25, usesShortestUnitArc: true)
        ]))
    }

    private func makeProp(name: String, color: UIColor, position: SCNVector3) -> SCNNode {
        let body = SCNNode(geometry: SCNCylinder(radius: 0.38, height: 1.15))
        body.name = "nightShiftInteractive_\(name)"
        body.position = position
        body.geometry?.firstMaterial = material(color, emissive: color.withAlphaComponent(0.18))
        sceneRoot?.addChildNode(body)
        return body
    }

    private func material(_ color: UIColor, emissive: UIColor? = nil) -> SCNMaterial {
        let value = SCNMaterial()
        value.diffuse.contents = color
        value.metalness.contents = 0.62
        value.roughness.contents = 0.34
        if let emissive { value.emission.contents = emissive }
        value.lightingModel = .physicallyBased
        return value
    }
}
