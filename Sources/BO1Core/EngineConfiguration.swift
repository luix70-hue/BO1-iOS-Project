import Foundation

/// Conservative renderer and simulation limits. Values are configuration targets,
/// not measured performance guarantees for a particular device.
public struct EngineConfiguration: Equatable, Sendable {
    public var preferredFramesPerSecond: Int
    public var renderScale: Float
    public var maximumInFlightFrames: Int
    public var maximumActiveEnemies: Int

    public init(
        preferredFramesPerSecond: Int = 30,
        renderScale: Float = 0.75,
        maximumInFlightFrames: Int = 2,
        maximumActiveEnemies: Int = 6
    ) {
        self.preferredFramesPerSecond = min(max(preferredFramesPerSecond, 15), 60)
        self.renderScale = min(max(renderScale.isFinite ? renderScale : 0.75, 0.5), 1.0)
        self.maximumInFlightFrames = min(max(maximumInFlightFrames, 1), 3)
        self.maximumActiveEnemies = min(max(maximumActiveEnemies, 1), 24)
    }

    /// Experimental starting profile for the iPhone 12 mini (A14, 4 GB).
    /// The 24-enemy value is a hard simulation ceiling, not a promise of 60 FPS.
    public static let iPhone12Mini = EngineConfiguration(
        preferredFramesPerSecond: 60,
        renderScale: 0.75,
        maximumInFlightFrames: 2,
        maximumActiveEnemies: 24
    )
}
