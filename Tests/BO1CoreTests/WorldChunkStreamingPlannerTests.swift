import XCTest
@testable import BO1Core

final class WorldChunkStreamingPlannerTests: XCTestCase {
    func testLoadsNearestChunksWithinBudget() {
        let chunks = [
            WorldChunkDescriptor(id: "far", estimatedMemoryBytes: 70, distanceToPlayer: 30),
            WorldChunkDescriptor(id: "near", estimatedMemoryBytes: 50, distanceToPlayer: 2),
            WorldChunkDescriptor(id: "middle", estimatedMemoryBytes: 40, distanceToPlayer: 10)
        ]

        let plan = WorldChunkStreamingPlanner.makePlan(
            chunks: chunks,
            currentlyLoadedIDs: [],
            memoryBudgetBytes: 90
        )

        XCTAssertEqual(plan.chunksToLoad, ["near", "middle"])
        XCTAssertEqual(plan.retainedMemoryBytes, 90)
        XCTAssertFalse(plan.budgetExceededByRequiredChunks)
    }

    func testCollisionChunksArePrioritizedAndOverflowIsReported() {
        let chunks = [
            WorldChunkDescriptor(id: "visual", estimatedMemoryBytes: 80, distanceToPlayer: 0),
            WorldChunkDescriptor(id: "collision", estimatedMemoryBytes: 60, distanceToPlayer: 20, isRequiredForCollision: true)
        ]

        let plan = WorldChunkStreamingPlanner.makePlan(
            chunks: chunks,
            currentlyLoadedIDs: ["old"],
            memoryBudgetBytes: 50
        )

        XCTAssertTrue(plan.chunksToLoad.isEmpty)
        XCTAssertEqual(plan.chunksToUnload, ["old"])
        XCTAssertEqual(plan.retainedMemoryBytes, 0)
        XCTAssertTrue(plan.budgetExceededByRequiredChunks)
    }

    func testAlreadyLoadedChunksAreNotRequestedAgain() {
        let chunks = [
            WorldChunkDescriptor(id: "room-a", estimatedMemoryBytes: 20, distanceToPlayer: 1)
        ]

        let plan = WorldChunkStreamingPlanner.makePlan(
            chunks: chunks,
            currentlyLoadedIDs: ["room-a"],
            memoryBudgetBytes: 100
        )

        XCTAssertTrue(plan.chunksToLoad.isEmpty)
        XCTAssertTrue(plan.chunksToUnload.isEmpty)
        XCTAssertEqual(plan.retainedMemoryBytes, 20)
    }

    func testDuplicateIDsAreCountedOnlyOnce() {
        let chunks = [
            WorldChunkDescriptor(id: "same", estimatedMemoryBytes: 30, distanceToPlayer: 1),
            WorldChunkDescriptor(id: "same", estimatedMemoryBytes: 30, distanceToPlayer: 2)
        ]

        let plan = WorldChunkStreamingPlanner.makePlan(
            chunks: chunks,
            currentlyLoadedIDs: [],
            memoryBudgetBytes: 100
        )

        XCTAssertEqual(plan.chunksToLoad, ["same"])
        XCTAssertEqual(plan.retainedMemoryBytes, 30)
    }
}
