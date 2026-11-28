import Foundation

/// Converts irregular display callbacks into deterministic fixed simulation steps.
public struct FixedStepClock: Equatable, Sendable {
    public let stepDuration: TimeInterval
    public let maximumFrameDelta: TimeInterval
    public let maximumStepsPerAdvance: Int
    public private(set) var accumulatedTime: TimeInterval = 0
    public private(set) var droppedTime: TimeInterval = 0

    public init(
        stepDuration: TimeInterval = 1.0 / 60.0,
        maximumFrameDelta: TimeInterval = 0.25,
        maximumStepsPerAdvance: Int = 5
    ) {
        self.stepDuration = stepDuration.isFinite && stepDuration > 0 ? stepDuration : 1.0 / 60.0
        self.maximumFrameDelta = maximumFrameDelta.isFinite && maximumFrameDelta > 0
            ? maximumFrameDelta : 0.25
        self.maximumStepsPerAdvance = max(1, maximumStepsPerAdvance)
    }

    /// Returns the number of fixed updates to run. Excess backlog is discarded
    /// after the per-callback step cap so a slow frame cannot create a spiral of death.
    @discardableResult
    public mutating func advance(realDelta: TimeInterval) -> Int {
        guard realDelta.isFinite, realDelta > 0 else { return 0 }
        let accepted = min(realDelta, maximumFrameDelta)
        droppedTime += max(0, realDelta - accepted)
        accumulatedTime += accepted

        let available = Int(accumulatedTime / stepDuration)
        let steps = min(available, maximumStepsPerAdvance)
        accumulatedTime -= Double(steps) * stepDuration

        if available > maximumStepsPerAdvance {
            let retained = min(accumulatedTime, stepDuration * 0.999)
            droppedTime += accumulatedTime - retained
            accumulatedTime = retained
        }
        return steps
    }

    public mutating func reset() {
        accumulatedTime = 0
        droppedTime = 0
    }
}
