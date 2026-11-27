import Foundation

public enum ZombiesMapPack: String, Equatable, Sendable {
    case baseGame
    case firstStrike
    case escalation
    case annihilation
    case rezurrection
}

public struct ZombiesMapDefinition: Equatable, Sendable, Identifiable {
    public let id: String
    public let displayName: String
    public let pack: ZombiesMapPack

    public init(id: String, displayName: String, pack: ZombiesMapPack) {
        self.id = id
        self.displayName = displayName
        self.pack = pack
    }
}

/// Names and pack grouping for the ten classic BO1 Zombies maps.
/// This catalog contains metadata only; it does not include map geometry or game assets.
public enum ZombiesMapCatalog {
    public static let all: [ZombiesMapDefinition] = [
        ZombiesMapDefinition(id: "kino-der-toten", displayName: "Kino der Toten", pack: .baseGame),
        ZombiesMapDefinition(id: "five", displayName: "Five", pack: .baseGame),
        ZombiesMapDefinition(id: "ascension", displayName: "Ascension", pack: .firstStrike),
        ZombiesMapDefinition(id: "call-of-the-dead", displayName: "Call of the Dead", pack: .escalation),
        ZombiesMapDefinition(id: "shangri-la", displayName: "Shangri-La", pack: .annihilation),
        ZombiesMapDefinition(id: "moon", displayName: "Moon", pack: .rezurrection),
        ZombiesMapDefinition(id: "nacht-der-untoten", displayName: "Nacht der Untoten", pack: .rezurrection),
        ZombiesMapDefinition(id: "verruckt", displayName: "Verrückt", pack: .rezurrection),
        ZombiesMapDefinition(id: "shi-no-numa", displayName: "Shi No Numa", pack: .rezurrection),
        ZombiesMapDefinition(id: "der-riese", displayName: "Der Riese", pack: .rezurrection)
    ]

    public static func map(withID id: String) -> ZombiesMapDefinition? {
        all.first { $0.id == id }
    }
}

/// Stores the currently selected map from the catalog.
public struct ZombiesMapSelection: Equatable, Sendable {
    public private(set) var selectedMapID: String

    public init(defaultMapID: String = "kino-der-toten") {
        self.selectedMapID = ZombiesMapCatalog.map(withID: defaultMapID)?.id
            ?? "kino-der-toten"
    }

    public var selectedMap: ZombiesMapDefinition {
        ZombiesMapCatalog.map(withID: selectedMapID)!
    }

    @discardableResult
    public mutating func select(mapID: String) -> Bool {
        guard let map = ZombiesMapCatalog.map(withID: mapID) else { return false }
        selectedMapID = map.id
        return true
    }
}
