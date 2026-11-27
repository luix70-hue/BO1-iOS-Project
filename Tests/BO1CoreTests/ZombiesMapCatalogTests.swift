import XCTest
@testable import BO1Core

final class ZombiesMapCatalogTests: XCTestCase {
    func testCatalogContainsTenClassicMaps() {
        XCTAssertEqual(ZombiesMapCatalog.all.count, 10)
        XCTAssertEqual(ZombiesMapCatalog.map(withID: "moon")?.displayName, "Moon")
        XCTAssertEqual(ZombiesMapCatalog.map(withID: "kino-der-toten")?.pack, .baseGame)
    }

    func testRezurrectionContainsMoonAndWorldAtWarClassics() {
        let maps = ZombiesMapCatalog.all.filter { $0.pack == .rezurrection }
        XCTAssertEqual(
            maps.map(\.id),
            ["moon", "nacht-der-untoten", "verruckt", "shi-no-numa", "der-riese"]
        )
    }

    func testSelectionDefaultsToKino() {
        let selection = ZombiesMapSelection()
        XCTAssertEqual(selection.selectedMap.id, "kino-der-toten")
    }

    func testSelectionChangesToMoon() {
        var selection = ZombiesMapSelection()
        XCTAssertTrue(selection.select(mapID: "moon"))
        XCTAssertEqual(selection.selectedMap.displayName, "Moon")
    }

    func testUnknownMapCannotBeSelected() {
        var selection = ZombiesMapSelection()
        XCTAssertFalse(selection.select(mapID: "not-a-real-map"))
        XCTAssertEqual(selection.selectedMap.id, "kino-der-toten")
    }
}
