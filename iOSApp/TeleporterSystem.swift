import Foundation
import simd

public enum KinoLinkStation: Sendable {
    case stageTeleporter
    case lobbyMainframe
}

public enum KinoSideRoom: String, CaseIterable, Codable, Sendable {
    case samanthaRoom
    case conferenceRoom
}

public enum KinoTeleporterPhase: Equatable, Sendable {
    case unlinked
    case linkedAtStage
    case linkedAtLobby
    case projectionRoom(remaining: TimeInterval)
    case sideRoom(KinoSideRoom, remaining: TimeInterval)
    case cooldown(remaining: TimeInterval)
}

public enum KinoTeleporterEvent: Equatable, Sendable {
    case linkProgress(KinoLinkStation)
    case playersArrivedAtProjection([UUID])
    case playersArrivedAtSideRoom([UUID], KinoSideRoom)
    case playersReturnedToLobby([UUID])
    case cooldownFinished
}

public struct KinoTeleporterSystem: Sendable {
    public private(set) var phase: KinoTeleporterPhase = .unlinked
    public private(set) var linkedPlayers: [UUID] = []
    public let projectionDuration: TimeInterval
    public let sideRoomDuration: TimeInterval
    public let cooldownDuration: TimeInterval
    private var randomState: UInt64

    public init(projectionDuration: TimeInterval = 30,
                sideRoomDuration: TimeInterval = 5,
                cooldownDuration: TimeInterval = 30,
                randomSeed: UInt64 = 0x4B494E4F) {
        self.projectionDuration = max(0, projectionDuration)
        self.sideRoomDuration = max(0, sideRoomDuration)
        self.cooldownDuration = max(0, cooldownDuration)
        self.randomState = randomSeed
    }

    @discardableResult
    public mutating func interact(with station: KinoLinkStation) -> KinoTeleporterEvent? {
        switch (phase, station) {
        case (.unlinked, .stageTeleporter):
            phase = .linkedAtStage
            return .linkProgress(.stageTeleporter)
        case (.linkedAtStage, .lobbyMainframe):
            phase = .linkedAtLobby
            return .linkProgress(.lobbyMainframe)
        default:
            return nil
        }
    }

    @discardableResult
    public mutating func activateAtStage(playersOnPad: [UUID]) -> KinoTeleporterEvent? {
        guard phase == .linkedAtLobby, !playersOnPad.isEmpty else { return nil }
        linkedPlayers = Array(Set(playersOnPad))
        phase = .projectionRoom(remaining: projectionDuration)
        return .playersArrivedAtProjection(linkedPlayers)
    }

    public mutating func update(deltaTime: TimeInterval) -> [KinoTeleporterEvent] {
        guard deltaTime > 0 else { return [] }
        var remainingDelta = deltaTime
        var events: [KinoTeleporterEvent] = []
        var transitions = 0

        while remainingDelta >= 0 && transitions < 4 {
            transitions += 1
            switch phase {
            case .projectionRoom(let remaining):
                if remainingDelta < remaining {
                    phase = .projectionRoom(remaining: remaining - remainingDelta)
                    remainingDelta = 0
                } else {
                    remainingDelta -= remaining
                    let room = nextSideRoom()
                    phase = .sideRoom(room, remaining: sideRoomDuration)
                    events.append(.playersArrivedAtSideRoom(linkedPlayers, room))
                }
            case .sideRoom(let room, let remaining):
                if remainingDelta < remaining {
                    phase = .sideRoom(room, remaining: remaining - remainingDelta)
                    remainingDelta = 0
                } else {
                    remainingDelta -= remaining
                    events.append(.playersReturnedToLobby(linkedPlayers))
                    phase = .cooldown(remaining: cooldownDuration)
                }
            case .cooldown(let remaining):
                if remainingDelta < remaining {
                    phase = .cooldown(remaining: remaining - remainingDelta)
                    remainingDelta = 0
                } else {
                    remainingDelta -= remaining
                    phase = .unlinked
                    linkedPlayers.removeAll()
                    events.append(.cooldownFinished)
                }
            case .unlinked, .linkedAtStage, .linkedAtLobby:
                return events
            }
            if remainingDelta == 0 { break }
        }
        return events
    }

    private mutating func nextSideRoom() -> KinoSideRoom {
        randomState &+= 0x9E3779B97F4A7C15
        var z = randomState
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z ^= z >> 31
        return z & 1 == 0 ? .samanthaRoom : .conferenceRoom
    }
}

public enum MoonLocation: String, Codable, Sendable {
    case noMansLand
    case receivingBay
}

public enum MoonPerkCycle: String, Codable, Sendable {
    case juggernog
    case speedCola
}

public enum MoonTravelPhase: Equatable, Sendable {
    case idle
    case travelling(from: MoonLocation, to: MoonLocation, remaining: TimeInterval)
}

public enum MoonTeleporterEvent: Equatable, Sendable {
    case playersTravelled([UUID], MoonLocation)
    case earthWaveStarted(round: Int, activePerk: MoonPerkCycle)
}

public struct MoonTeleporterSystem: Sendable {
    public private(set) var phase: MoonTravelPhase = .idle
    public private(set) var currentLocation: MoonLocation = .noMansLand
    public private(set) var round: Int = 1
    public private(set) var activeEarthPerk: MoonPerkCycle = .juggernog
    public private(set) var isPackAPunchAvailable = true
    public private(set) var playersOnPlatform: Set<UUID> = []
    public let playerIDs: Set<UUID>
    public let travelDuration: TimeInterval

    public init(playerIDs: Set<UUID>, travelDuration: TimeInterval = 3) {
        self.playerIDs = playerIDs
        self.travelDuration = max(0, travelDuration)
    }

    public mutating func setPlayer(_ playerID: UUID, onPlatform isOnPlatform: Bool) {
        guard playerIDs.contains(playerID) else { return }
        if isOnPlatform { playersOnPlatform.insert(playerID) }
        else { playersOnPlatform.remove(playerID) }
    }

    @discardableResult
    public mutating func activateArea51Teleporter() -> Bool {
        guard phase == .idle,
              !playerIDs.isEmpty,
              playersOnPlatform == playerIDs else { return false }
        let destination: MoonLocation = currentLocation == .noMansLand ? .receivingBay : .noMansLand
        phase = .travelling(from: currentLocation, to: destination, remaining: travelDuration)
        playersOnPlatform.removeAll()
        return true
    }

    public mutating func update(deltaTime: TimeInterval) -> [MoonTeleporterEvent] {
        guard deltaTime >= 0 else { return [] }
        guard case .travelling(_, let destination, let remaining) = phase else { return [] }
        if deltaTime < remaining {
            phase = .travelling(from: currentLocation, to: destination, remaining: remaining - deltaTime)
            return []
        }
        currentLocation = destination
        phase = .idle
        if destination == .noMansLand {
            return [.playersTravelled(Array(playerIDs), destination)]
        }
        return [.playersTravelled(Array(playerIDs), destination)]
    }

    @discardableResult
    public mutating func startNextNoMansLandWave() -> MoonTeleporterEvent? {
        guard currentLocation == .noMansLand, phase == .idle else { return nil }
        round += 1
        activeEarthPerk = round.isMultiple(of: 2) ? .speedCola : .juggernog
        isPackAPunchAvailable = true
        return .earthWaveStarted(round: round, activePerk: activeEarthPerk)
    }

    public mutating func setPackAPunchAvailable(_ available: Bool) {
        guard currentLocation == .noMansLand else { return }
        isPackAPunchAvailable = available
    }
}

public struct TeleportDestination: Codable, Sendable, Hashable {
    public let id: String
    public let position: SIMD3<Float>

    public init(id: String, position: SIMD3<Float>) {
        self.id = id
        self.position = position
    }
}

public struct GershVortex: Sendable {
    public let center: SIMD3<Float>
    public let radius: Float
    public let destinations: [TeleportDestination]

    public init(center: SIMD3<Float>, radius: Float, destinations: [TeleportDestination]) {
        self.center = center
        self.radius = max(0, radius)
        self.destinations = destinations
    }

    public func contains(_ position: SIMD3<Float>) -> Bool {
        simd_distance(center, position) <= radius
    }
}

public struct QuantumTeleportSystem: Sendable {
    private var randomState: UInt64
    public init(randomSeed: UInt64 = 0x514544) { randomState = randomSeed }

    public mutating func gershDestination(for playerPosition: SIMD3<Float>,
                                          vortex: GershVortex) -> TeleportDestination? {
        guard vortex.contains(playerPosition) else { return nil }
        return choose(vortex.destinations)
    }

    public mutating func qedDestination(from destinations: [TeleportDestination]) -> TeleportDestination? {
        choose(destinations)
    }

    private mutating func choose(_ destinations: [TeleportDestination]) -> TeleportDestination? {
        guard !destinations.isEmpty else { return nil }
        randomState &+= 0x9E3779B97F4A7C15
        var z = randomState
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z ^= z >> 31
        return destinations[Int(z % UInt64(destinations.count))]
    }
}
