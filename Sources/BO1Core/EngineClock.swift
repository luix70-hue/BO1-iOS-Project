import Foundation

/// Fixed-contract frame timing for the engine simulation.
/// The caller supplies elapsed wall-clock time; large pauses are capped to avoid simulation jumps.
public struct EngineFrameStep: Equatable, Sendable {
    public let deltaTime: TimeInterval
    public let elapsedTime: TimeInterval
    public let frameIndex: UInt64
    public let isPaused: Bool
}

public struct EngineClock: Sendable {
    public let maximumDeltaTime: TimeInterval
    public private(set) var elapsedTime: TimeInterval = 0
    public private(set) var frameIndex: UInt64 = 0
    public private(set) var isPaused = false

    public init(maximumDeltaTime: TimeInterval = 1.0 / 15.0) {
        self.maximumDeltaTime = min(max(maximumDeltaTime, 1.0 / 240.0), 0.25)
    }

    public mutating func setPaused(_ paused: Bool) {
        isPaused = paused
    }

    public mutating func advance(realDeltaTime: TimeInterval) -> EngineFrameStep {
        let safeDelta = realDeltaTime.isFinite ? max(realDeltaTime, 0) : 0
        let simulationDelta = isPaused ? 0 : min(safeDelta, maximumDeltaTime)

        if !isPaused {
            elapsedTime += simulationDelta
            frameIndex &+= 1
        }

        return EngineFrameStep(
            deltaTime: simulationDelta,
            elapsedTime: elapsedTime,
            frameIndex: frameIndex,
            isPaused: isPaused
        )
    }

    public mutating func reset() {
        elapsedTime = 0
        frameIndex = 0
        isPaused = false
    }
}
