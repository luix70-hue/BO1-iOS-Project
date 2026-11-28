import Foundation

/// Connects the deterministic chunk planner to a project-owned resource provider.
/// Payloads are cached in CPU memory; a platform renderer may upload them to the GPU.
public struct StreamableWorldChunk: Equatable, Sendable {
    public let descriptor: WorldChunkDescriptor
    public let resourceKey: String

    public init(descriptor: WorldChunkDescriptor, resourceKey: String) {
        self.descriptor = descriptor
        self.resourceKey = resourceKey
    }
}

public struct WorldChunkRuntimeSnapshot: Equatable, Sendable {
    public let newlyLoadedIDs: [String]
    public let unloadedIDs: [String]
    public let failedIDs: [String]
    public let loadedIDs: [String]
    public let residentBytes: Int
    public let budgetExceededByRequiredChunks: Bool
}

/// Runtime CPU-side chunk cache with a hard resident-byte budget.
/// It never interprets console disc images or proprietary game formats.
public struct WorldChunkStreamingRuntime {
    private var payloads: [String: Data] = [:]
    private var resourceKeys: [String: String] = [:]

    public init() {}

    public var loadedIDs: [String] {
        payloads.keys.sorted()
    }

    public var residentBytes: Int {
        payloads.values.reduce(0) { partial, data in
            let (sum, overflow) = partial.addingReportingOverflow(data.count)
            return overflow ? Int.max : sum
        }
    }

    public func payload(for chunkID: String) -> Data? {
        payloads[chunkID]
    }

    @discardableResult
    public mutating func update(
        chunks: [StreamableWorldChunk],
        memoryBudgetBytes: Int,
        provider: ResourceProvider
    ) -> WorldChunkRuntimeSnapshot {
        let budget = max(memoryBudgetBytes, 0)
        var unique: [String: StreamableWorldChunk] = [:]
        for chunk in chunks where !chunk.descriptor.id.isEmpty && !chunk.resourceKey.isEmpty {
            if unique[chunk.descriptor.id] == nil {
                unique[chunk.descriptor.id] = chunk
            }
        }

        let plan = WorldChunkStreamingPlanner.makePlan(
            chunks: unique.values.map(\.descriptor),
            currentlyLoadedIDs: Set(payloads.keys),
            memoryBudgetBytes: budget
        )

        var unloaded: [String] = []
        for id in plan.chunksToUnload {
            if payloads.removeValue(forKey: id) != nil {
                unloaded.append(id)
            }
            resourceKeys.removeValue(forKey: id)
        }

        var loaded: [String] = []
        var failed: [String] = []
        var requiredOverflow = plan.budgetExceededByRequiredChunks
        var used = residentBytes

        for id in plan.chunksToLoad {
            guard let chunk = unique[id],
                  let key = ResourceKey(chunk.resourceKey) else {
                failed.append(id)
                if unique[id]?.descriptor.isRequiredForCollision == true {
                    requiredOverflow = true
                }
                continue
            }

            do {
                let data = try provider.load(key)
                guard data.count <= budget - min(used, budget) else {
                    failed.append(id)
                    if chunk.descriptor.isRequiredForCollision {
                        requiredOverflow = true
                    }
                    continue
                }

                payloads[id] = data
                resourceKeys[id] = chunk.resourceKey
                used += data.count
                loaded.append(id)
            } catch {
                failed.append(id)
            }
        }

        return WorldChunkRuntimeSnapshot(
            newlyLoadedIDs: loaded,
            unloadedIDs: unloaded,
            failedIDs: failed,
            loadedIDs: loadedIDs,
            residentBytes: residentBytes,
            budgetExceededByRequiredChunks: requiredOverflow
        )
    }

    public mutating func removeAll() {
        payloads.removeAll(keepingCapacity: false)
        resourceKeys.removeAll(keepingCapacity: false)
    }
}
