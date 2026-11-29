import SceneKit
import UIKit

/// Lightweight atmospheric particles for the Kino and Moon prototype scenes.
/// Uses a generated soft radial sprite; no external image assets or shader edits.
enum MapAtmosphereEffects {
    static func addKinoAtmosphere(to root: SCNNode) {
        // Fine dust floating through the theater's stage and seating area.
        addSystem(
            to: root,
            name: "kinoFloatingDust",
            position: SCNVector3(0, 3.0, -1.5),
            emitterRadius: SCNVector3(9.0, 3.2, 13.0),
            birthRate: 5.5,
            lifeSpan: 8.0,
            size: 0.026,
            sizeVariation: 0.014,
            velocity: 0.045,
            velocityVariation: 0.07,
            acceleration: SCNVector3(0.008, 0.012, 0),
            color: UIColor(red: 0.88, green: 0.78, blue: 0.58, alpha: 1),
            opacity: 0.34
        )

        // Very restrained haze near the stage floor.
        addSystem(
            to: root,
            name: "kinoStageHaze",
            position: SCNVector3(0, 0.28, -9.0),
            emitterRadius: SCNVector3(5.2, 0.22, 2.0),
            birthRate: 1.1,
            lifeSpan: 7.5,
            size: 0.62,
            sizeVariation: 0.28,
            velocity: 0.055,
            velocityVariation: 0.035,
            acceleration: SCNVector3(0, 0.035, 0),
            color: UIColor(red: 0.55, green: 0.53, blue: 0.49, alpha: 1),
            opacity: 0.10
        )

        // Occasional warm particles around the stage lights, not a constant shower.
        addSystem(
            to: root,
            name: "kinoStageEmbers",
            position: SCNVector3(0, 1.2, -11.0),
            emitterRadius: SCNVector3(2.4, 0.7, 0.8),
            birthRate: 0.32,
            lifeSpan: 2.2,
            size: 0.035,
            sizeVariation: 0.018,
            velocity: 0.16,
            velocityVariation: 0.12,
            acceleration: SCNVector3(0, 0.10, 0),
            color: UIColor(red: 1.0, green: 0.55, blue: 0.22, alpha: 1),
            opacity: 0.72,
            additive: true
        )
    }

    static func addMoonAtmosphere(to root: SCNNode) {
        // Sparse lunar dust drifting across the outdoor surface.
        addSystem(
            to: root,
            name: "moonSurfaceDust",
            position: SCNVector3(0, 1.0, -13.0),
            emitterRadius: SCNVector3(27.0, 2.0, 30.0),
            birthRate: 3.2,
            lifeSpan: 7.0,
            size: 0.032,
            sizeVariation: 0.018,
            velocity: 0.10,
            velocityVariation: 0.08,
            acceleration: SCNVector3(0.025, 0.012, 0.012),
            color: UIColor(red: 0.72, green: 0.75, blue: 0.80, alpha: 1),
            opacity: 0.28
        )

        // A small amount of vapor near the habitat service area.
        addSystem(
            to: root,
            name: "moonHabitatVapor",
            position: SCNVector3(8.0, 4.0, -18.5),
            emitterRadius: SCNVector3(0.7, 0.35, 0.7),
            birthRate: 0.8,
            lifeSpan: 5.0,
            size: 0.34,
            sizeVariation: 0.16,
            velocity: 0.07,
            velocityVariation: 0.035,
            acceleration: SCNVector3(0, 0.045, 0),
            color: UIColor(red: 0.68, green: 0.76, blue: 0.86, alpha: 1),
            opacity: 0.12
        )
    }

    private static func addSystem(
        to root: SCNNode,
        name: String,
        position: SCNVector3,
        emitterRadius: SCNVector3,
        birthRate: CGFloat,
        lifeSpan: CGFloat,
        size: CGFloat,
        sizeVariation: CGFloat,
        velocity: CGFloat,
        velocityVariation: CGFloat,
        acceleration: SCNVector3,
        color: UIColor,
        opacity: CGFloat,
        additive: Bool = false
    ) {
        let system = SCNParticleSystem()
        system.birthRate = birthRate
        system.particleLifeSpan = lifeSpan
        system.particleLifeSpanVariation = lifeSpan * 0.18
        system.particleSize = size
        system.particleSizeVariation = sizeVariation
        system.particleVelocity = velocity
        system.particleVelocityVariation = velocityVariation
        system.acceleration = acceleration
        system.particleColor = color
        system.particleColorVariation = SCNVector4(0.08, 0.08, 0.08, 0.12)
        system.particleImage = softParticleImage()
        system.blendMode = additive ? .additive : .alpha
        system.isAffectedByGravity = false
        system.isLocal = false
        system.loops = true
        system.emitterShape = SCNSphere(radius: 1.0)
        system.birthLocation = .volume
        system.birthDirection = .constant
        system.spreadingAngle = 180
        system.particleAngularVelocity = 3
        system.particleAngularVelocityVariation = 4
        system.particleIntensity = additive ? 0.8 : 0.35
        system.particleIntensityVariation = 0.15
        system.particleImage = softParticleImage()
        system.particleColor = color
        system.particleOpacity = opacity
        system.particleOpacityVariation = opacity * 0.25

        let emitter = SCNNode()
        emitter.name = name
        emitter.position = position
        emitter.scale = emitterRadius
        emitter.addParticleSystem(system)
        root.addChildNode(emitter)
    }

    private static let generatedParticleImage: UIImage = {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64))
        return renderer.image { context in
            let colors = [
                UIColor.white.cgColor,
                UIColor.white.withAlphaComponent(0.72).cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor
            ] as CFArray
            let locations: [CGFloat] = [0.0, 0.42, 1.0]
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: locations
            ) else { return }
            let center = CGPoint(x: 32, y: 32)
            context.cgContext.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: 31,
                options: .drawsAfterEndLocation
            )
        }
    }()

    private static func softParticleImage() -> UIImage {
        generatedParticleImage
    }
}
