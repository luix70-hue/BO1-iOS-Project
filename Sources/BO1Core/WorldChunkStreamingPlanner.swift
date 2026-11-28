import Foundation

/// Metadata for one independently streamable, project-owned world chunk.
/// Memory estimates are supplied by the asset manifest; this type never reads game files.
public struct WorldChunkDescriptor: Equatable, Sendable {
    public let id: String
    public let estimatedMemoryBytes: Int
    public let distanceToPlayer: Float
    public let isRequiredForCollision: Bool

    public init(
        id: String,
        estimatedMemoryBytes: Int,
        distanceToPlayer: Float,
        isRequiredForCollision: Bool = false
    ) {
        self.id = id
        self.estimatedMemoryBytes = max(estimatedMemoryBytes, 0)
        self.distanceToPlayer = distanceToPlayer.isFinite ? max(distanceToPlayer, 0) : .greatestFiniteMagnitude
        self.isRequiredForCollision = isRequiredForCollision
    }
}

public struct WorldStreamingPlan: Equatable, Sendable {
    public let chunksToLoad: [String]
    public let chunksToUnload: [String]
    public let retainedMemoryBytes: Int
    public let budgetExceededByRequiredChunks: Bool
}

/// Deterministic memory-budget planner for an original chunk-streamed level.
/// It plans only; the platform layer performs actual file I/O and GPU uploads.
public enum WorldChunkStreamingPlanner {
    public static func makePlan(
        chunks: [WorldChunkDescriptor],
        currentlyLoadedIDs: Set<String>,
        memoryBudgetBytes: Int
    ) -> WorldStreamingPlan {
        let budget = max(memoryBudgetBytes, 0)
        var unique: [String: WorldChunkDescriptor] = [:]
        for chunk in chunks where !chunk.id.isEmpty {
            if unique[chunk.id] == nil {
                unique[chunk.id] = chunk
            }
        }

        let ordered = unique.values.sorted {
            if $0.isRequiredForCollision != $1.isRequiredForCollision {
                return $0.isRequiredForCollision && !$1.isRequiredForCollision
            }
            if $0.distanceToPlayer != $1.distanceToPlayer {
                return $0.distanceToPlayer < $1.distanceToPlayer
            }
            return $0.id < $1.id
        }

        var selected: [String] = []
        var used = 0
        var requiredOverflow = false

        for chunk in ordered where chunk.isRequiredForCollision {
            if chunk.estimatedMemoryBytes <= budget - min(used, budget) {
                selected.append(chunk.id)
                used += chunk.estimatedMemoryBytes
            } else {
                requiredOverflow = true
            }
        }

        for chunk in ordered where !chunk.isRequiredForCollision {
            guard !selected.contains(chunk.id) else { continue }
            if chunk.estimatedMemoryBytes <= budget - min(used, budget) {
                selected.append(chunk.id)
                used += chunk.estimatedMemoryBytes
            }
        }

        let selectedSet = Set(selected)
        let loads = selected.filter { !currentlyLoadedIDs.contains($0) }
        let unloads = currentlyLoadedIDs.subtracting(selectedSet).sorted()

        return WorldStreamingPlan(
            chunksToLoad: loads,
            chunksToUnload: unloads,
            retainedMemoryBytes: used,
            budgetExceededByRequiredChunks: requiredOverflow
        )
    }
}
