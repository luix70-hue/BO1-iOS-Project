import Foundation

/// Platform-independent input snapshot. iOS touch controls can map into this type.
public struct EngineInputState: Equatable, Sendable {
    public var movement: Vector3
    public var lookDelta: Vector3
    public var primaryActionPressed: Bool

    public init(
        movement: Vector3 = .zero,
        lookDelta: Vector3 = .zero,
        primaryActionPressed: Bool = false
    ) {
        self.movement = movement
        self.lookDelta = lookDelta
        self.primaryActionPressed = primaryActionPressed
    }
}

/// Stable identifier for a project-owned resource. This is not a BO1 file-format identifier.
public struct ResourceKey: Hashable, Sendable {
    public let value: String

    public init?(_ value: String) {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty, normalized.count <= 128 else { return nil }
        self.value = normalized
    }
}

/// Abstraction for loading documented, legally usable resources.
/// Implementations must validate sizes and offsets before allocating or decoding.
public protocol ResourceProvider {
    func load(_ key: ResourceKey) throws -> Data
}

/// Rendering boundary. The iOS implementation can use Metal; core code stays platform-independent.
public protocol NativeRenderBackend {
    func render(level: PrototypeLevel, camera: Camera3D)
}

/// Audio events are semantic; the iOS backend decides how to play them.
public enum EngineAudioEvent: Equatable, Sendable {
    case ambient
    case interaction
    case roundStarted(number: Int)
}

public protocol NativeAudioBackend {
    func play(_ event: EngineAudioEvent)
    func stopAll()
}
