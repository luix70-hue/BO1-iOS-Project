import Foundation

/// Conservative defaults for the initial iPhone rendering prototype.
/// These are configuration placeholders, not measured performance targets.
public struct EngineConfiguration: Equatable, Sendable {
    public var preferredFramesPerSecond: Int
    public var renderScale: Float
    public var maximumInFlightFrames: Int

    public init(
        preferredFramesPerSecond: Int = 30,
        renderScale: Float = 0.75,
        maximumInFlightFrames: Int = 2
    ) {
        self.preferredFramesPerSecond = min(max(preferredFramesPerSecond, 15), 60)
        self.renderScale = min(max(renderScale, 0.5), 1.0)
        self.maximumInFlightFrames = min(max(maximumInFlightFrames, 1), 3)
    }
}
