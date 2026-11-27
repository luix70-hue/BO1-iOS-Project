import Foundation

/// Original, renderer-independent entity data for the native prototype.
public struct Entity3D: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public var position: Vector3
    public var rotationRadians: Vector3
    public var scale: Vector3
    public var velocity: Vector3

    public init(
        id: UInt64,
        position: Vector3 = .zero,
        rotationRadians: Vector3 = .zero,
        scale: Vector3 = Vector3(x: 1, y: 1, z: 1),
        velocity: Vector3 = .zero
    ) {
        self.id = id
        self.position = position
        self.rotationRadians = rotationRadians
        self.scale = scale
        self.velocity = velocity
    }

    /// Integrates linear velocity using a bounded, finite time step.
    public mutating func update(deltaTime: TimeInterval) {
        guard deltaTime.isFinite, deltaTime > 0 else { return }
        let step = Float(min(deltaTime, 0.25))
        position = position + velocity * step
    }
}

/// A small entity collection with deterministic IDs and predictable iteration order.
public struct EntityWorld: Sendable {
    private var entities: [UInt64: Entity3D] = [:]
    private var nextID: UInt64 = 1

    public init() {}

    public var count: Int { entities.count }

    public var allEntities: [Entity3D] {
        entities.values.sorted { $0.id < $1.id }
    }

    @discardableResult
    public mutating func create(
        position: Vector3 = .zero,
        velocity: Vector3 = .zero,
        scale: Vector3 = Vector3(x: 1, y: 1, z: 1)
    ) -> Entity3D? {
        guard nextID < UInt64.max else { return nil }
        let entity = Entity3D(id: nextID, position: position, scale: scale, velocity: velocity)
        entities[nextID] = entity
        nextID += 1
        return entity
    }

    public func entity(id: UInt64) -> Entity3D? {
        entities[id]
    }

    @discardableResult
    public mutating func updateEntity(_ entity: Entity3D) -> Bool {
        guard entities[entity.id] != nil else { return false }
        entities[entity.id] = entity
        return true
    }

    @discardableResult
    public mutating func remove(id: UInt64) -> Entity3D? {
        entities.removeValue(forKey: id)
    }

    public mutating func update(deltaTime: TimeInterval) {
        guard deltaTime.isFinite, deltaTime > 0 else { return }
        for id in entities.keys.sorted() {
            guard var entity = entities[id] else { continue }
            entity.update(deltaTime: deltaTime)
            entities[id] = entity
        }
    }

    public mutating func removeAll(keepingIDSequence: Bool = true) {
        entities.removeAll(keepingCapacity: false)
        if !keepingIDSequence {
            nextID = 1
        }
    }
}
