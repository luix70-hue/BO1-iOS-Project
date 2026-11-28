import XCTest
@testable import BO1Core

private struct TestChunkProvider: ResourceProvider {
    let values: [String: Data]
    func load(_ key: ResourceKey) throws -> Data {
        guard let value = values[key.value] else {
            throw TestProviderError.missing
        }
        return value
    }
    enum TestProviderError: Error { case missing }
}

final class WorldChunkStreamingRuntimeTests: XCTestCase {
    func testLoadsPayloadsAndRespectsActualByteBudget() {
        let chunks = [
            StreamableWorldChunk(
                descriptor: WorldChunkDescriptor(id: "near", estimatedMemoryBytes: 2, distanceToPlayer: 1),
                resourceKey: "room.near"
            ),
            StreamableWorldChunk(
                descriptor: WorldChunkDescriptor(id: "far", estimatedMemoryBytes: 2, distanceToPlayer: 10),
                resourceKey: "room.far"
            )
        ]
        let provider = TestChunkProvider(values: [
            "room.near": Data(repeating: 1, count: 6),
            "room.far": Data(repeating: 2, count: 6)
        ])

        var runtime = WorldChunkStreamingRuntime()
        let snapshot = runtime.update(chunks: chunks, memoryBudgetBytes: 8, provider: provider)

        XCTAssertEqual(snapshot.newlyLoadedIDs, ["near"])
        XCTAssertEqual(snapshot.failedIDs, ["far"])
        XCTAssertEqual(snapshot.residentBytes, 6)
        XCTAssertEqual(runtime.payload(for: "near")?.count, 6)
        XCTAssertNil(runtime.payload(for: "far"))
    }

    func testUnloadsChunksThatLeaveTheStreamingSet() {
        let provider = TestChunkProvider(values: ["room.a": Data(repeating: 0, count: 4)])
        let chunk = StreamableWorldChunk(
            descriptor: WorldChunkDescriptor(id: "a", estimatedMemoryBytes: 4, distanceToPlayer: 1),
            resourceKey: "room.a"
        )
        var runtime = WorldChunkStreamingRuntime()
        _ = runtime.update(chunks: [chunk], memoryBudgetBytes: 16, provider: provider)

        let snapshot = runtime.update(chunks: [], memoryBudgetBytes: 16, provider: provider)
        XCTAssertEqual(snapshot.unloadedIDs, ["a"])
        XCTAssertEqual(snapshot.loadedIDs, [])
        XCTAssertEqual(snapshot.residentBytes, 0)
    }

    func testRequiredCollisionChunkReportsBudgetFailure() {
        let chunk = StreamableWorldChunk(
            descriptor: WorldChunkDescriptor(
                id: "collision",
                estimatedMemoryBytes: 4,
                distanceToPlayer: 5,
                isRequiredForCollision: true
            ),
            resourceKey: "collision.data"
        )
        let provider = TestChunkProvider(values: ["collision.data": Data(repeating: 0, count: 12)])
        var runtime = WorldChunkStreamingRuntime()

        let snapshot = runtime.update(chunks: [chunk], memoryBudgetBytes: 8, provider: provider)
        XCTAssertTrue(snapshot.budgetExceededByRequiredChunks)
        XCTAssertEqual(snapshot.failedIDs, ["collision"])
        XCTAssertEqual(snapshot.residentBytes, 0)
    }

    func testDoesNotReloadAlreadyResidentChunk() {
        let chunk = StreamableWorldChunk(
            descriptor: WorldChunkDescriptor(id: "a", estimatedMemoryBytes: 4, distanceToPlayer: 1),
            resourceKey: "room.a"
        )
        let provider = TestChunkProvider(values: ["room.a": Data(repeating: 7, count: 4)])
        var runtime = WorldChunkStreamingRuntime()
        let first = runtime.update(chunks: [chunk], memoryBudgetBytes: 8, provider: provider)
        let second = runtime.update(chunks: [chunk], memoryBudgetBytes: 8, provider: provider)

        XCTAssertEqual(first.newlyLoadedIDs, ["a"])
        XCTAssertEqual(second.newlyLoadedIDs, [])
        XCTAssertEqual(second.loadedIDs, ["a"])
    }
}
