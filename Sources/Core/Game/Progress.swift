import Foundation

public struct Career: Equatable, Sendable, Codable {
    public var cleared: Set<String>

    public init(cleared: Set<String> = []) {
        self.cleared = cleared
    }

    public func clearing(_ id: String) -> Career {
        var next = self
        next.cleared.insert(id)
        return next
    }

    public func clearedLeague(_ league: Int) -> Bool {
        (0..<3).allSatisfy { cleared.contains("\(league)-\($0)") }
    }

    public func allows(_ vehicle: VehicleKind, ultras: UltraSet) -> Bool {
        if ultras.allPark { return true }
        guard let gate = vehicle.leagueGate else { return true }
        return clearedLeague(gate)
    }
}

public enum RecordBook {
    public static func allowsWrite(_ ultras: UltraSet) -> Bool {
        ultras.allowsRecord
    }

    public static func key(vehicle: VehicleKind, world: WorldKind, seed: UInt64, trackID: String) -> String {
        "\(vehicle.rawValue)|\(world.rawValue)|\(seed)|\(trackID)"
    }
}

public struct LeagueTrack: Equatable, Sendable, Identifiable {
    public var league: Int
    public var index: Int
    public var name: String
    public var seed: UInt64
    public var lesson: TrackLesson
    public var vehicle: VehicleKind

    public var id: String { "\(league)-\(index)" }

    public init(league: Int, index: Int, name: String, seed: UInt64, lesson: TrackLesson, vehicle: VehicleKind) {
        self.league = league
        self.index = index
        self.name = name
        self.seed = seed
        self.lesson = lesson
        self.vehicle = vehicle
    }
}

public enum Campaign {
    public static let tracks: [LeagueTrack] = [
        LeagueTrack(league: 0, index: 0, name: "Пологий", seed: 11, lesson: .hills, vehicle: .trial),
        LeagueTrack(league: 0, index: 1, name: "Стол", seed: 12, lesson: .table, vehicle: .trial),
        LeagueTrack(league: 0, index: 2, name: "Гребень", seed: 13, lesson: .mixed, vehicle: .trial),
        LeagueTrack(league: 1, index: 0, name: "Карьер", seed: 21, lesson: .hills, vehicle: .quad),
        LeagueTrack(league: 1, index: 1, name: "Ребро", seed: 22, lesson: .table, vehicle: .quad),
        LeagueTrack(league: 1, index: 2, name: "Косогор", seed: 23, lesson: .mixed, vehicle: .quad),
        LeagueTrack(league: 2, index: 0, name: "Овраг", seed: 31, lesson: .hills, vehicle: .buggy),
        LeagueTrack(league: 2, index: 1, name: "Плита", seed: 32, lesson: .table, vehicle: .buggy),
        LeagueTrack(league: 2, index: 2, name: "Дюна", seed: 33, lesson: .mixed, vehicle: .buggy),
    ]

    public static func tracks(in league: Int) -> [LeagueTrack] {
        tracks.filter { $0.league == league }
    }
}
