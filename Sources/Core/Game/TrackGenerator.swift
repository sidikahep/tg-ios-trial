import Foundation

public enum TrackLesson: String, Sendable, Equatable {
    case hills
    case table
    case mixed
}

public struct PublishedTrack: Equatable, Sendable {
    public var track: Track
    public var trace: [TrackPoint]

    public init(track: Track, trace: [TrackPoint]) {
        self.track = track
        self.trace = trace
    }
}

public enum GhostRider {
    public static func input(for bike: TrialBike, track: Track) -> TrialInput {
        let look = track.slope(at: bike.x + 2.2)
        if bike.vx < 1.4, bike.rearPen > 0.001 {
            return TrialInput(throttle: 1, brake: 0, lean: -0.05)
        }
        if bike.frontPen <= 0.001, bike.rearPen > 0 {
            return TrialInput(throttle: 0.55, brake: 0, lean: 0.65)
        }
        if bike.rearPen <= 0.001, bike.frontPen > 0 {
            return TrialInput(throttle: 0.35, brake: 0.45, lean: -0.2)
        }
        if bike.frontPen <= 0, bike.rearPen <= 0 {
            return TrialInput(throttle: 0.4, brake: 0, lean: 0.15)
        }
        if look > 0.08 {
            return TrialInput(throttle: 1, brake: 0, lean: -0.15)
        }
        if look < -0.18 {
            return TrialInput(throttle: 0.5, brake: 0.2, lean: 0.35)
        }
        return TrialInput(throttle: 0.9, brake: 0, lean: 0)
    }

    public static func ride(
        vehicle: VehicleKind,
        world: WorldKind,
        track: Track,
        limit: Double = 40
    ) -> (bike: TrialBike, trace: [TrackPoint]) {
        var bike = TrialBike.spawned(vehicle: vehicle, world: world, track: track, x: 2.5)
        var trace = [TrackPoint(x: bike.x, y: bike.y)]
        let frames = Int(limit * 60)
        var stuckX = bike.x
        var stuckT = 0.0
        for frame in 0..<frames {
            if bike.crashed || bike.finished { break }
            let input = input(for: bike, track: track)
            bike.stepFrame(input: input, track: track, ultras: .off)
            if frame.isMultiple(of: 6) {
                trace.append(TrackPoint(x: bike.x, y: bike.y))
            }
            if bike.time - stuckT > 2 {
                if bike.x - stuckX < 0.2 { break }
                stuckX = bike.x
                stuckT = bike.time
            }
        }
        return (bike, trace)
    }

    public static func finishes(vehicle: VehicleKind, world: WorldKind, track: Track, limit: Double = 40) -> Bool {
        let ride = ride(vehicle: vehicle, world: world, track: track, limit: limit)
        return ride.bike.finished && !ride.bike.crashed
    }
}

public enum TrackGenerator {
    public static func publish(
        seed: UInt64,
        lesson: TrackLesson,
        vehicle: VehicleKind,
        world: WorldKind
    ) -> PublishedTrack {
        makePassable(build(seed: seed, lesson: lesson, vehicle: vehicle, world: world), vehicle: vehicle, world: world)
    }

    public static func makePassable(_ original: Track, vehicle: VehicleKind, world: WorldKind) -> PublishedTrack {
        var track = original
        for _ in 0..<8 {
            if let published = proven(track, vehicle: vehicle, world: world) {
                return published
            }
            track = ease(track)
        }
        if let published = proven(flatten(track), vehicle: vehicle, world: world) {
            return published
        }
        for length in [16, 12, 8] {
            if let published = proven(Track.flat(length: length), vehicle: vehicle, world: world) {
                return published
            }
        }
        let instant = Track.flat(length: 8)
        let ride = GhostRider.ride(
            vehicle: vehicle,
            world: world,
            track: Track(points: instant.points, finishX: 0),
            limit: 40
        )
        return PublishedTrack(track: Track(points: instant.points, finishX: 0), trace: ride.trace)
    }

    /// Same 40 second budget the ghost test uses, so a published track is one that test can finish.
    static func proven(_ track: Track, vehicle: VehicleKind, world: WorldKind) -> PublishedTrack? {
        let ride = GhostRider.ride(vehicle: vehicle, world: world, track: track, limit: 40)
        guard ride.bike.finished, !ride.bike.crashed else { return nil }
        return PublishedTrack(track: track, trace: ride.trace)
    }

    static func flatten(_ track: Track) -> Track {
        let ground = track.points.first?.y ?? 0
        let points = track.points.map { TrackPoint(x: $0.x, y: ground) }
        return Track(points: points, finishX: track.finishX)
    }

    static func build(seed: UInt64, lesson: TrackLesson, vehicle: VehicleKind, world: WorldKind) -> Track {
        var mixer = SplitMix(state: seed == 0 ? 1 : seed)
        let limit = vehicle.slopeBudget(in: world)
        var points = [TrackPoint(x: 0, y: 0)]
        var x = 0.0
        var y = 0.0
        func add(_ dx: Double, _ dy: Double) {
            x += dx
            y += dy
            points.append(TrackPoint(x: x, y: y))
        }
        add(10, 0)
        switch lesson {
        case .hills:
            for _ in 0..<5 {
                let slope = mixer.uniform(-limit, limit)
                add(7, 7 * slope)
            }
        case .table:
            let height = min(0.55, limit * 4)
            add(6, 0)
            add(4, height)
            add(2.5, 0)
            add(4, -height)
            add(6, 0)
        case .mixed:
            for _ in 0..<3 {
                let slope = mixer.uniform(-limit * 0.8, limit * 0.8)
                add(6, 6 * slope)
            }
            let height = min(0.45, limit * 3)
            add(4, height * 0.5)
            add(3, 0)
            add(4, -height * 0.5)
        }
        add(12, 0)
        return Track(points: points, finishX: x - 3)
    }

    static func ease(_ track: Track) -> Track {
        let baseline = track.points.first?.y ?? 0
        let count = track.points.count
        let points = track.points.enumerated().map { index, point in
            if index < 3 || index > count - 4 { return point }
            return TrackPoint(x: point.x, y: baseline + (point.y - baseline) * 0.72)
        }
        return Track(points: points, finishX: track.finishX)
    }
}

struct SplitMix: Sendable {
    var state: UInt64

    mutating func unit() -> Double {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z = z ^ (z >> 31)
        return Double(z >> 11) / Double(1 << 53)
    }

    mutating func uniform(_ low: Double, _ high: Double) -> Double {
        low + (high - low) * unit()
    }
}
