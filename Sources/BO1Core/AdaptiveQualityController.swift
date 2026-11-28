import Foundation

/// Render tiers selected from measured frame rate, with hysteresis to avoid quality flicker.
public enum RenderQualityTier: Int, CaseIterable, Equatable, Sendable {
    case performance
    case balanced
    case quality
}

/// Platform-neutral render settings. The iOS renderer maps sample count to SceneKit antialiasing.
public struct RenderQualitySettings: Equatable, Sendable {
    public let tier: RenderQualityTier
    public let renderScale: Float
    public let antialiasingSampleCount: Int
    public let preferredFramesPerSecond: Int

    public init(tier: RenderQualityTier) {
        self.tier = tier
        switch tier {
        case .performance:
            renderScale = 0.70
            antialiasingSampleCount = 0
            preferredFramesPerSecond = 60
        case .balanced:
            renderScale = 0.85
            antialiasingSampleCount = 0
            preferredFramesPerSecond = 60
        case .quality:
            renderScale = 1.0
            antialiasingSampleCount = 2
            preferredFramesPerSecond = 60
        }
    }
}

/// Smooths quality changes across multiple FPS samples instead of reacting to one slow frame.
public struct AdaptiveQualityController: Sendable {
    public private(set) var tier: RenderQualityTier
    public let lowFPSThreshold: Int
    public let highFPSThreshold: Int
    public let samplesToDowngrade: Int
    public let samplesToUpgrade: Int

    private var lowFPSStreak = 0
    private var highFPSStreak = 0

    public init(
        initialTier: RenderQualityTier = .balanced,
        lowFPSThreshold: Int = 38,
        highFPSThreshold: Int = 54,
        samplesToDowngrade: Int = 2,
        samplesToUpgrade: Int = 4
    ) {
        self.tier = initialTier
        self.lowFPSThreshold = max(1, lowFPSThreshold)
        self.highFPSThreshold = max(self.lowFPSThreshold + 1, highFPSThreshold)
        self.samplesToDowngrade = max(1, samplesToDowngrade)
        self.samplesToUpgrade = max(1, samplesToUpgrade)
    }

    public var settings: RenderQualitySettings {
        RenderQualitySettings(tier: tier)
    }

    @discardableResult
    public mutating func record(measuredFPS: Int) -> RenderQualitySettings {
        guard measuredFPS > 0 else { return settings }

        if measuredFPS < lowFPSThreshold {
            lowFPSStreak += 1
            highFPSStreak = 0
            if lowFPSStreak >= samplesToDowngrade {
                tier = RenderQualityTier(rawValue: max(RenderQualityTier.performance.rawValue, tier.rawValue - 1)) ?? .performance
                lowFPSStreak = 0
            }
        } else if measuredFPS >= highFPSThreshold {
            highFPSStreak += 1
            lowFPSStreak = 0
            if highFPSStreak >= samplesToUpgrade {
                tier = RenderQualityTier(rawValue: min(RenderQualityTier.quality.rawValue, tier.rawValue + 1)) ?? .quality
                highFPSStreak = 0
            }
        } else {
            lowFPSStreak = 0
            highFPSStreak = 0
        }

        return settings
    }

    public mutating func reset(to tier: RenderQualityTier = .balanced) {
        self.tier = tier
        lowFPSStreak = 0
        highFPSStreak = 0
    }
}
