import Foundation

public enum ZombiesMapID: String, CaseIterable, Codable, Sendable, Identifiable {
    case kinoDerToten
    case five
    case deadOpsArcade
    case ascension
    case callOfTheDead
    case shangriLa
    case moon
    case nachtDerUntoten
    case verruckt
    case shiNoNuma
    case derRiese

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .kinoDerToten: return "Kino der Toten"
        case .five: return "Five"
        case .deadOpsArcade: return "Dead Ops Arcade"
        case .ascension: return "Ascension"
        case .callOfTheDead: return "Call of the Dead"
        case .shangriLa: return "Shangri-La"
        case .moon: return "Moon"
        case .nachtDerUntoten: return "Nacht der Untoten"
        case .verruckt: return "Verrückt"
        case .shiNoNuma: return "Shi No Numa"
        case .derRiese: return "Der Riese"
        }
    }
}

public struct MapPoint3D: Codable, Hashable, Sendable {
    public var x: Float
    public var y: Float
    public var z: Float
    public init(_ x: Float, _ y: Float, _ z: Float) { self.x = x; self.y = y; self.z = z }
}

public enum MapCameraMode: String, Codable, Sendable {
    case firstPerson
    case topDown
}

public enum MapContentStatus: String, Codable, Sendable {
    case catalogOnly
    case playableData
}

public enum MapMachineKind: String, Codable, CaseIterable, Sendable {
    case juggernog
    case quickRevive
    case speedCola
    case doubleTapRootBeer
    case phdFlopper
    case staminUp
    case deadshotDaiquiri
    case muleKick
    case packAPunch
    case teleporter
    case powerSwitch
}

public enum MachineSpawnRule: String, Codable, Sendable {
    case fixed
    case randomAmongEligibleZones
    case enabledAfterPower
    case patchDependent
}

public struct MapMachineSpawn: Codable, Sendable, Identifiable {
    public let id: String
    public let kind: MapMachineKind
    public let zoneID: String
    public let position: MapPoint3D
    public let spawnRule: MachineSpawnRule
    public let requiredPatch: String?

    public init(id: String, kind: MapMachineKind, zoneID: String, position: MapPoint3D,
                spawnRule: MachineSpawnRule = .fixed, requiredPatch: String? = nil) {
        self.id = id
        self.kind = kind
        self.zoneID = zoneID
        self.position = position
        self.spawnRule = spawnRule
        self.requiredPatch = requiredPatch
    }
}

public struct MapZombieSpawn: Codable, Sendable, Identifiable {
    public let id: String
    public let zoneID: String
    public let position: MapPoint3D
    public let weight: Float
    public init(id: String, zoneID: String, position: MapPoint3D, weight: Float = 1) {
        self.id = id
        self.zoneID = zoneID
        self.position = position
        self.weight = max(0, weight)
    }
}

public struct MapZoneDefinition: Codable, Sendable, Identifiable {
    public let id: String
    public let displayName: String
    public let boundsCenter: MapPoint3D
    public let boundsSize: MapPoint3D
    public let isStartingZone: Bool
    public let geometryKey: String
    public let zombieSpawns: [MapZombieSpawn]

    public init(id: String, displayName: String, boundsCenter: MapPoint3D,
                boundsSize: MapPoint3D, isStartingZone: Bool = false,
                geometryKey: String, zombieSpawns: [MapZombieSpawn] = []) {
        self.id = id
        self.displayName = displayName
        self.boundsCenter = boundsCenter
        self.boundsSize = boundsSize
        self.isStartingZone = isStartingZone
        self.geometryKey = geometryKey
        self.zombieSpawns = zombieSpawns
    }
}

public struct MapDoorDefinition: Codable, Sendable, Identifiable {
    public let id: String
    public let fromZoneID: String
    public let toZoneID: String
    public let price: Int
    public let requiresPower: Bool
    public init(id: String, fromZoneID: String, toZoneID: String, price: Int,
                requiresPower: Bool = false) {
        self.id = id
        self.fromZoneID = fromZoneID
        self.toZoneID = toZoneID
        self.price = max(0, price)
        self.requiresPower = requiresPower
    }
}

public struct MapDefinition: Codable, Sendable, Identifiable {
    public let id: ZombiesMapID
    public let displayName: String
    public let cameraMode: MapCameraMode
    public let contentStatus: MapContentStatus
    public let geometryAssetKey: String
    public let zones: [MapZoneDefinition]
    public let doors: [MapDoorDefinition]
    public let machines: [MapMachineSpawn]
    public let packAPunchPosition: MapPoint3D?
    public let teleporterPositions: [String: MapPoint3D]
    public let zombieSpawnPoints: [MapZombieSpawn]

    public init(id: ZombiesMapID, cameraMode: MapCameraMode = .firstPerson,
                contentStatus: MapContentStatus = .catalogOnly,
                geometryAssetKey: String? = nil,
                zones: [MapZoneDefinition] = [], doors: [MapDoorDefinition] = [],
                machines: [MapMachineSpawn] = [], packAPunchPosition: MapPoint3D? = nil,
                teleporterPositions: [String: MapPoint3D] = [:],
                zombieSpawnPoints: [MapZombieSpawn] = []) {
        self.id = id
        self.displayName = id.displayName
        self.cameraMode = cameraMode
        self.contentStatus = contentStatus
        self.geometryAssetKey = geometryAssetKey ?? "Maps/\(id.rawValue)"
        self.zones = zones
        self.doors = doors
        self.machines = machines
        self.packAPunchPosition = packAPunchPosition
        self.teleporterPositions = teleporterPositions
        self.zombieSpawnPoints = zombieSpawnPoints
    }
}

public enum MapManagerError: Error, Equatable {
    case mapNotRegistered
    case zoneNotFound
    case doorNotFound
    case doorAlreadyUnlocked
    case powerRequired
    case insufficientPoints(required: Int, available: Int)
}

public final class MapManager {
    public private(set) var currentMap: MapDefinition?
    public private(set) var unlockedZoneIDs: Set<String> = []
    public private(set) var unlockedDoorIDs: Set<String> = []
    public private(set) var powerIsOn = false
    private var catalog: [ZombiesMapID: MapDefinition]

    public init(definitions: [MapDefinition] = MapCatalog.definitions) {
        catalog = Dictionary(uniqueKeysWithValues: definitions.map { ($0.id, $0) })
    }

    public func register(_ definition: MapDefinition) {
        catalog[definition.id] = definition
    }

    @discardableResult
    public func load(_ mapID: ZombiesMapID) throws -> MapDefinition {
        guard let definition = catalog[mapID] else { throw MapManagerError.mapNotRegistered }
        currentMap = definition
        unlockedZoneIDs = Set(definition.zones.filter(\.isStartingZone).map(\.id))
        unlockedDoorIDs.removeAll()
        powerIsOn = false
        return definition
    }

    public func activatePower() {
        powerIsOn = true
    }

    @discardableResult
    public func purchaseDoor(_ doorID: String, using points: inout Int) throws -> Int {
        guard let map = currentMap else { throw MapManagerError.mapNotRegistered }
        guard let door = map.doors.first(where: { $0.id == doorID }) else {
            throw MapManagerError.doorNotFound
        }
        guard !unlockedDoorIDs.contains(doorID) else { throw MapManagerError.doorAlreadyUnlocked }
        guard map.zones.contains(where: { $0.id == door.toZoneID }),
              map.zones.contains(where: { $0.id == door.fromZoneID }) else {
            throw MapManagerError.zoneNotFound
        }
        guard unlockedZoneIDs.contains(door.fromZoneID) else {
            throw MapManagerError.zoneNotFound
        }
        guard !door.requiresPower || powerIsOn else { throw MapManagerError.powerRequired }
        guard points >= door.price else {
            throw MapManagerError.insufficientPoints(required: door.price, available: points)
        }
        points -= door.price
        unlockedDoorIDs.insert(doorID)
        unlockedZoneIDs.insert(door.toZoneID)
        return points
    }

    @discardableResult
    public func unlockZone(_ zoneID: String) -> Bool {
        guard let map = currentMap, map.zones.contains(where: { $0.id == zoneID }) else { return false }
        unlockedZoneIDs.insert(zoneID)
        return true
    }

    public func isZoneUnlocked(_ zoneID: String) -> Bool {
        unlockedZoneIDs.contains(zoneID)
    }

    public func availableZombieSpawns() -> [MapZombieSpawn] {
        guard let map = currentMap else { return [] }
        return map.zombieSpawnPoints.filter { unlockedZoneIDs.contains($0.zoneID) }
    }

    public func machineSpawns(of kind: MapMachineKind) -> [MapMachineSpawn] {
        guard let map = currentMap else { return [] }
        return map.machines.filter {
            $0.kind == kind && unlockedZoneIDs.contains($0.zoneID)
        }
    }
}

public enum MapCatalog {
    public static let definitions: [MapDefinition] = [
        MapCatalog.kinoDerToten,
        MapDefinition(id: .five),
        MapDefinition(id: .deadOpsArcade, cameraMode: .topDown),
        MapDefinition(id: .ascension),
        MapDefinition(id: .callOfTheDead),
        MapDefinition(id: .shangriLa),
        MapDefinition(id: .moon),
        MapDefinition(id: .nachtDerUntoten),
        MapDefinition(id: .verruckt),
        MapDefinition(id: .shiNoNuma),
        MapDefinition(id: .derRiese)
    ]

    public static let kinoDerToten: MapDefinition = {
        let spawns = [
            MapZombieSpawn(id: "lobby_window_a", zoneID: "lobby", position: .init(-4, 0, -3)),
            MapZombieSpawn(id: "lobby_window_b", zoneID: "lobby", position: .init(4, 0, -3)),
            MapZombieSpawn(id: "upper_hall_window", zoneID: "upper_hall", position: .init(12, 0, -4)),
            MapZombieSpawn(id: "foyer_drop", zoneID: "foyer", position: .init(18, 2, -1)),
            MapZombieSpawn(id: "lower_hall_window", zoneID: "lower_hall", position: .init(-12, 0, -4)),
            MapZombieSpawn(id: "alley_roof", zoneID: "alley", position: .init(-20, 3, -5)),
            MapZombieSpawn(id: "rear_storage_window", zoneID: "rear_storage", position: .init(-15, 0, 8)),
            MapZombieSpawn(id: "dressing_room_drop", zoneID: "dressing_room", position: .init(12, 2, 8)),
            MapZombieSpawn(id: "stage_back", zoneID: "stage", position: .init(0, 0, 18)),
            MapZombieSpawn(id: "auditorium_seats", zoneID: "auditorium", position: .init(0, 0, 10))
        ]
        let zones = [
            MapZoneDefinition(id: "lobby", displayName: "Lobby / zona inicial",
                boundsCenter: .init(0, 0, 0), boundsSize: .init(10, 4, 10),
                isStartingZone: true, geometryKey: "KinoInspired/Lobby",
                zombieSpawns: Array(spawns.prefix(2))),
            MapZoneDefinition(id: "upper_hall", displayName: "Pasillo superior",
                boundsCenter: .init(12, 0, 0), boundsSize: .init(10, 4, 10),
                geometryKey: "KinoInspired/UpperHall", zombieSpawns: [spawns[2]]),
            MapZoneDefinition(id: "foyer", displayName: "Vestíbulo lateral",
                boundsCenter: .init(18, 0, 0), boundsSize: .init(10, 4, 10),
                geometryKey: "KinoInspired/Foyer", zombieSpawns: [spawns[3]]),
            MapZoneDefinition(id: "dressing_room", displayName: "Camerinos",
                boundsCenter: .init(12, 0, 10), boundsSize: .init(10, 4, 10),
                geometryKey: "KinoInspired/DressingRoom", zombieSpawns: [spawns[7]]),
            MapZoneDefinition(id: "lower_hall", displayName: "Pasillo inferior",
                boundsCenter: .init(-12, 0, 0), boundsSize: .init(10, 4, 10),
                geometryKey: "KinoInspired/LowerHall", zombieSpawns: [spawns[4]]),
            MapZoneDefinition(id: "alley", displayName: "Callejón",
                boundsCenter: .init(-20, 0, 0), boundsSize: .init(10, 4, 10),
                geometryKey: "KinoInspired/Alley", zombieSpawns: [spawns[5]]),
            MapZoneDefinition(id: "rear_storage", displayName: "Almacén posterior",
                boundsCenter: .init(-15, 0, 10), boundsSize: .init(10, 4, 10),
                geometryKey: "KinoInspired/RearStorage", zombieSpawns: [spawns[6]]),
            MapZoneDefinition(id: "stage", displayName: "Escenario",
                boundsCenter: .init(0, 0, 18), boundsSize: .init(14, 5, 8),
                geometryKey: "KinoInspired/Stage", zombieSpawns: [spawns[8]]),
            MapZoneDefinition(id: "auditorium", displayName: "Auditorio",
                boundsCenter: .init(0, 0, 10), boundsSize: .init(16, 5, 10),
                geometryKey: "KinoInspired/Auditorium", zombieSpawns: [spawns[9]]),
            MapZoneDefinition(id: "projection_room", displayName: "Sala de proyección",
                boundsCenter: .init(0, 8, 24), boundsSize: .init(8, 4, 8),
                geometryKey: "KinoInspired/ProjectionRoom")
        ]
        let doors = [
            MapDoorDefinition(id: "lobby_to_upper", fromZoneID: "lobby", toZoneID: "upper_hall", price: 750),
            MapDoorDefinition(id: "lobby_to_lower", fromZoneID: "lobby", toZoneID: "lower_hall", price: 750),
            MapDoorDefinition(id: "upper_to_foyer", fromZoneID: "upper_hall", toZoneID: "foyer", price: 1_000),
            MapDoorDefinition(id: "foyer_to_dressing", fromZoneID: "foyer", toZoneID: "dressing_room", price: 1_250),
            MapDoorDefinition(id: "dressing_to_stage", fromZoneID: "dressing_room", toZoneID: "stage", price: 1_250),
            MapDoorDefinition(id: "lower_to_alley", fromZoneID: "lower_hall", toZoneID: "alley", price: 1_000),
            MapDoorDefinition(id: "alley_to_storage", fromZoneID: "alley", toZoneID: "rear_storage", price: 1_250),
            MapDoorDefinition(id: "storage_to_stage", fromZoneID: "rear_storage", toZoneID: "stage", price: 1_250),
            MapDoorDefinition(id: "stage_to_auditorium", fromZoneID: "stage", toZoneID: "auditorium", price: 0, requiresPower: true)
        ]
        let machines = [
            MapMachineSpawn(id: "kino_quick_revive", kind: .quickRevive, zoneID: "lobby",
                position: .init(3, 0, -3)),
            MapMachineSpawn(id: "kino_speed_cola", kind: .speedCola, zoneID: "foyer",
                position: .init(20, 0, 1)),
            MapMachineSpawn(id: "kino_double_tap", kind: .doubleTapRootBeer, zoneID: "alley",
                position: .init(-23, 0, 2)),
            MapMachineSpawn(id: "kino_juggernog", kind: .juggernog, zoneID: "auditorium",
                position: .init(-5, 0, 10)),
            MapMachineSpawn(id: "kino_mule_kick", kind: .muleKick, zoneID: "upper_hall",
                position: .init(14, 0, -4), spawnRule: .patchDependent,
                requiredPatch: "BO1 post-launch update"),
            MapMachineSpawn(id: "kino_pack_a_punch", kind: .packAPunch, zoneID: "projection_room",
                position: .init(0, 8, 24)),
            MapMachineSpawn(id: "kino_stage_teleporter", kind: .teleporter, zoneID: "stage",
                position: .init(0, 0, 20)),
            MapMachineSpawn(id: "kino_lobby_mainframe", kind: .teleporter, zoneID: "lobby",
                position: .init(0, 0, 0)),
            MapMachineSpawn(id: "kino_power_switch", kind: .powerSwitch, zoneID: "stage",
                position: .init(4, 1, 17))
        ]
        return MapDefinition(id: .kinoDerToten, contentStatus: .playableData,
            geometryAssetKey: "Maps/KinoInspired/Geometry",
            zones: zones, doors: doors, machines: machines,
            packAPunchPosition: .init(0, 8, 24),
            teleporterPositions: [
                "stage": .init(0, 0, 20),
                "lobbyMainframe": .init(0, 0, 0),
                "projectionRoom": .init(0, 8, 24)
            ],
            zombieSpawnPoints: spawns)
    }()
}
