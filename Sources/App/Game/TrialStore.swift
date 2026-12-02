import Foundation
import PuzzleBoxCore

@MainActor
@Observable
final class TrialStore {
    var career: Career
    var ultras: UltraSet
    var best: [String: Double]

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Key.career),
           let stored = try? JSONDecoder().decode(Career.self, from: data) {
            career = stored
        } else {
            career = Career()
        }
        if let data = defaults.data(forKey: Key.ultras),
           let stored = try? JSONDecoder().decode(UltraSet.self, from: data) {
            ultras = stored
        } else {
            ultras = .off
        }
        if let data = defaults.data(forKey: Key.best),
           let stored = try? JSONDecoder().decode([String: Double].self, from: data) {
            best = stored
        } else {
            best = [:]
        }
    }

    func allows(_ vehicle: VehicleKind) -> Bool {
        career.allows(vehicle, ultras: ultras)
    }

    func bestTime(vehicle: VehicleKind, world: WorldKind, seed: UInt64, trackID: String) -> Double? {
        best[RecordBook.key(vehicle: vehicle, world: world, seed: seed, trackID: trackID)]
    }

    func noteFinish(time: Double, vehicle: VehicleKind, world: WorldKind, seed: UInt64, trackID: String, leagueID: String?) {
        if let leagueID {
            career = career.clearing(leagueID)
            save(career, key: Key.career)
        }
        guard RecordBook.allowsWrite(ultras) else { return }
        let key = RecordBook.key(vehicle: vehicle, world: world, seed: seed, trackID: trackID)
        if let previous = best[key], previous <= time { return }
        best[key] = time
        save(best, key: Key.best)
    }

    func saveUltras() {
        save(ultras, key: Key.ultras)
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    private enum Key {
        static let career = "gravity.career"
        static let ultras = "gravity.ultras"
        static let best = "gravity.best"
    }
}
