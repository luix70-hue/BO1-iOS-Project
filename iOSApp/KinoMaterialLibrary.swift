import UIKit
import SceneKit

/// Runtime-generated, original surface maps for the Kino-inspired scene.
/// Textures are synthesized locally; no game textures or extracted assets are used.
enum KinoMaterialLibrary {
    private static let plaster = makeTexture(seed: 17, base: UIColor(red: 0.31, green: 0.275, blue: 0.225, alpha: 1), detail: UIColor(red: 0.12, green: 0.105, blue: 0.085, alpha: 1), style: .plaster)
    private static let stone = makeTexture(seed: 31, base: UIColor(red: 0.20, green: 0.175, blue: 0.15, alpha: 1), detail: UIColor(red: 0.075, green: 0.07, blue: 0.065, alpha: 1), style: .stone)
    private static let velvet = makeTexture(seed: 53, base: UIColor(red: 0.29, green: 0.018, blue: 0.032, alpha: 1), detail: UIColor(red: 0.075, green: 0.008, blue: 0.014, alpha: 1), style: .fabric)
    private static let wood = makeTexture(seed: 71, base: UIColor(red: 0.25, green: 0.13, blue: 0.075, alpha: 1), detail: UIColor(red: 0.07, green: 0.035, blue: 0.02, alpha: 1), style: .wood)
    private static let metal = makeTexture(seed: 89, base: UIColor(red: 0.16, green: 0.15, blue: 0.13, alpha: 1), detail: UIColor(red: 0.045, green: 0.04, blue: 0.035, alpha: 1), style: .metal)

    static func apply(to scene: SCNScene) {
        for node in scene.rootNode.childNodes where node.geometry != nil {
            guard let name = node.name?.lowercased() else { continue }
            let texture: UIImage
            let roughness: CGFloat
            if name.contains("seat") || name.contains("curtain") || name.contains("carpet") || name.contains("stagewing") {
                texture = velvet
                roughness = 0.92
            } else if name.contains("crate") || name.contains("stage") || name.contains("wood") {
                texture = wood
                roughness = 0.78
            } else if name.contains("lamp") || name.contains("rail") || name.contains("baluster") || name.contains("metal") {
                texture = metal
                roughness = 0.48
            } else if name.contains("wall") || name.contains("facade") || name.contains("pilaster") || name.contains("arch") || name.contains("column") {
                texture = plaster
                roughness = 0.94
            } else {
                texture = stone
                roughness = 0.86
            }
            for material in node.geometry?.materials ?? [] {
                material.diffuse.contents = texture
                material.diffuse.wrapS = .repeat
                material.diffuse.wrapT = .repeat
                material.diffuse.contentsTransform = SCNMatrix4MakeScale(2.0, 2.0, 1.0)
                material.roughness.contents = roughness
                material.metalness.contents = name.contains("metal") || name.contains("rail") ? 0.32 : 0.06
                material.lightingModel = .physicallyBased
            }
        }
    }

    private enum Style { case plaster, stone, fabric, wood, metal }

    private static func makeTexture(seed: UInt32, base: UIColor, detail: UIColor, style: Style) -> UIImage {
        let size = CGSize(width: 256, height: 256)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(base.cgColor)
            cg.fill(CGRect(origin: .zero, size: size))
            var state = seed
            func next() -> CGFloat {
                state = 1664525 &* state &+ 1013904223
                return CGFloat(state % 10000) / 10000.0
            }
            cg.setAlpha(0.22)
            for _ in 0..<1800 {
                let x = next() * 256
                let y = next() * 256
                let w: CGFloat = style == .fabric ? 1.0 : 1.0 + next() * 4.0
                let h: CGFloat = style == .stone ? 1.0 + next() * 3.0 : 1.0 + next() * 2.0
                cg.setFillColor((next() > 0.5 ? detail : UIColor.white).cgColor)
                cg.fill(CGRect(x: x, y: y, width: w, height: h))
            }
            cg.setAlpha(0.28)
            switch style {
            case .plaster, .stone:
                for _ in 0..<42 {
                    let x = next() * 256, y = next() * 256
                    cg.setStrokeColor(detail.cgColor)
                    cg.setLineWidth(0.5 + next() * 1.4)
                    cg.move(to: CGPoint(x: x, y: y))
                    cg.addLine(to: CGPoint(x: x + (next() - 0.5) * 35, y: y + 8 + next() * 28))
                    cg.strokePath()
                }
            case .fabric:
                cg.setStrokeColor(detail.cgColor)
                cg.setLineWidth(1)
                for x in stride(from: CGFloat(0), to: 256, by: 4) {
                    cg.move(to: CGPoint(x: x, y: 0))
                    cg.addLine(to: CGPoint(x: x + 2, y: 256))
                }
                cg.strokePath()
            case .wood:
                cg.setStrokeColor(detail.cgColor)
                for _ in 0..<24 {
                    let y = next() * 256
                    cg.setLineWidth(1 + next() * 2)
                    cg.move(to: CGPoint(x: 0, y: y))
                    cg.addCurve(to: CGPoint(x: 256, y: y + (next() - 0.5) * 15), control1: CGPoint(x: 80, y: y - 5), control2: CGPoint(x: 180, y: y + 5))
                }
                cg.strokePath()
            case .metal:
                cg.setStrokeColor(UIColor.white.withAlphaComponent(0.18).cgColor)
                cg.setLineWidth(1)
                for y in stride(from: CGFloat(0), to: 256, by: 8) {
                    cg.move(to: CGPoint(x: 0, y: y))
                    cg.addLine(to: CGPoint(x: 256, y: y))
                }
                cg.strokePath()
            }
        }
    }
}
