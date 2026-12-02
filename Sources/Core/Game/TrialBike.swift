import Foundation

public struct TrialInput: Equatable, Sendable {
    public var throttle: Double
    public var brake: Double
    public var lean: Double

    public init(throttle: Double, brake: Double, lean: Double) {
        self.throttle = throttle
        self.brake = brake
        self.lean = lean
    }

    public static let idle = TrialInput(throttle: 0, brake: 0, lean: 0)
}

public struct TrialBike: Equatable, Sendable {
    public var vehicle: VehicleKind
    public var world: WorldKind
    public var x: Double
    public var y: Double
    public var angle: Double
    public var vx: Double
    public var vy: Double
    public var omega: Double
    public var lean: Double
    public var crashed: Bool
    public var finished: Bool
    public var time: Double
    public var frontAir: Double
    public var rearAir: Double
    public var frontPen: Double
    public var rearPen: Double

    public init(vehicle: VehicleKind, world: WorldKind) {
        self.vehicle = vehicle
        self.world = world
        x = 3
        y = 1
        angle = 0
        vx = 0
        vy = 0
        omega = 0
        lean = 0
        crashed = false
        finished = false
        time = 0
        frontAir = 0
        rearAir = 0
        frontPen = 0
        rearPen = 0
    }

    var spec: VehicleSpec { vehicle.spec }

    public static func spawned(vehicle: VehicleKind, world: WorldKind, track: Track, x: Double = 3) -> TrialBike {
        var bike = TrialBike(vehicle: vehicle, world: world)
        let spec = vehicle.spec
        let normal = track.normal(at: x)
        let ground = track.height(at: x)
        bike.x = x + normal.x * (spec.radius + spec.rest)
        bike.y = ground + normal.y * (spec.radius + spec.rest)
        bike.angle = atan(track.slope(at: x))
        return bike
    }

    public mutating func stepFrame(input: TrialInput, track: Track, ultras: UltraSet) {
        let dt = (1.0 / 60.0) * (ultras.slowMotion ? 0.5 : 1)
        for _ in 0..<4 {
            advance(input: input, track: track, ultras: ultras, dt: dt / 4, depth: 0)
        }
    }

    public mutating func advance(input: TrialInput, track: Track, ultras: UltraSet, dt: Double, depth: Int) {
        let dist = (vx * vx + vy * vy).squareRoot() * dt
        if dist > spec.radius * 0.45, depth < 6, dt > 1e-4 {
            advance(input: input, track: track, ultras: ultras, dt: dt * 0.5, depth: depth + 1)
            advance(input: input, track: track, ultras: ultras, dt: dt * 0.5, depth: depth + 1)
            return
        }
        substep(input: input, track: track, ultras: ultras, dt: dt)
    }

    private mutating func substep(input: TrialInput, track: Track, ultras: UltraSet, dt: Double) {
        if crashed || finished { return }
        let spec = self.spec
        var gravity = world.gravity
        var tire = spec.grip * world.grip
        if ultras.moonGravity { gravity = WorldKind.moon.gravity }
        if ultras.superGrip { tire *= 3 }
        let engine = spec.engine * (ultras.powerMotor ? 2.3 : 1)
        let target = clamp(input.lean, -1, 1)
        let rate = 3 * dt
        lean += clamp(target - lean, -rate, rate)

        let mass = spec.mass
        let inertia = spec.inertia
        vy += -gravity * dt
        let com = rotate(lean * 0.34, 0.05, angle)
        omega += (-mass * gravity * com.x) / inertia * dt

        let fork = rotate(0, -1, angle)
        let rearHub = hub(localX: -spec.wheelbase * 0.5)
        let frontHub = hub(localX: spec.wheelbase * 0.5)
        let hubs = [rearHub, frontHub]
        var contacts: [Contact] = []
        for (index, hub) in hubs.enumerated() {
            let wx = hub.x + fork.x * spec.rest
            let wy = hub.y + fork.y * spec.rest
            let (a, b) = track.segment(at: wx)
            let dx = b.x - a.x
            let dy = b.y - a.y
            let span = (dx * dx + dy * dy).squareRoot()
            let scale = span == 0 ? 1 : span
            var nx = -dy / scale
            var ny = dx / scale
            if ny < 0 {
                nx = -nx
                ny = -ny
            }
            let signed = (wx - a.x) * nx + (wy - a.y) * ny
            let pen = spec.radius - signed
            let rear = index == 0
            let band = spec.radius + spec.travel + 0.4
            if pen >= band, !ultras.immortal {
                crashed = true
            }
            if pen > 0.001 {
                let used = min(pen, band - 0.001)
                contacts.append(Contact(x: wx, y: wy, nx: nx, ny: ny, pen: used, rear: rear))
            }
            if rear {
                rearPen = max(0, pen)
                rearAir = pen > 0.001 ? 0 : rearAir + dt
            } else {
                frontPen = max(0, pen)
                frontAir = pen > 0.001 ? 0 : frontAir + dt
            }
        }

        if contacts.isEmpty {
            omega += (-target * spec.airTorque) / inertia * dt
        }

        let snap = (vx, vy, omega)
        let throttle = input.throttle
        let brake = input.brake
        for contact in contacts {
            let velocity = velocity(at: contact.x, contact.y, snap: snap)
            let approach = -(velocity.x * contact.nx + velocity.y * contact.ny)
            var normalForce = spec.stiffness * contact.pen + spec.damping * approach
            if normalForce < 0 { normalForce = 0 }
            apply(forceX: contact.nx * normalForce, forceY: contact.ny * normalForce, at: contact.x, contact.y, mass: mass, inertia: inertia, dt: dt)
            var tx = -contact.ny
            var ty = contact.nx
            let forward = (cos(angle), sin(angle))
            if tx * forward.0 + ty * forward.1 < 0 {
                tx = -tx
                ty = -ty
            }
            let vt = velocity.x * tx + velocity.y * ty
            let drive = contact.rear ? throttle * engine : 0
            let share = contact.rear ? 0.62 : 1.0
            var brakeForce = 0.0
            if brake > 0, abs(vt) > 0.05 {
                brakeForce = -copysign(brake * spec.brake * share, vt)
            }
            let along = -gravity * ty
            let hold = -mass * 0.5 * along
            let damp = -70 * vt
            var request = hold + drive + brakeForce + damp
            let cap = tire * max(normalForce, 0)
            request = clamp(request, -cap, cap)
            apply(forceX: tx * request, forceY: ty * request, at: contact.x, contact.y, mass: mass, inertia: inertia, dt: dt)
            if contact.pen > spec.travel, approach > 4, !ultras.immortal {
                crashed = true
            }
        }

        x += vx * dt
        y += vy * dt
        angle += omega * dt
        let speed = (vx * vx + vy * vy).squareRoot()
        if speed > 28 {
            let scale = 28 / speed
            vx *= scale
            vy *= scale
        }
        if abs(omega) > 8 { omega = copysign(8, omega) }
        if [x, y, angle, vx, vy, omega].contains(where: { $0.isNaN || $0.isInfinite }) {
            crashed = true
            vx = 0
            vy = 0
            omega = 0
        }

        let head = worldPoint(0.02, 0.62)
        let belly = worldPoint(0, -0.22)
        if (below(head, track: track) || below(belly, track: track)), !ultras.immortal {
            crashed = true
        }
        let oneWheel = (frontPen > 0) != (rearPen > 0)
        let longAir = frontAir > spec.grace || rearAir > spec.grace
        if oneWheel, longAir, abs(angle) > spec.tip, !ultras.immortal {
            crashed = true
        }
        let frontX = x + rotate(spec.wheelbase * 0.5, 0, angle).x
        if frontX >= track.finishX, !crashed {
            finished = true
        }
        time += dt
    }

    public func wheel(rear: Bool) -> TrackPoint {
        let spec = self.spec
        let local = (rear ? -1 : 1) * spec.wheelbase * 0.5
        let hub = self.hub(localX: local)
        let fork = rotate(0, -1, angle)
        return TrackPoint(x: hub.x + fork.x * spec.rest, y: hub.y + fork.y * spec.rest)
    }

    func hub(localX: Double) -> TrackPoint {
        let offset = rotate(localX, 0, angle)
        return TrackPoint(x: x + offset.x, y: y + offset.y)
    }

    private func worldPoint(_ localX: Double, _ localY: Double) -> TrackPoint {
        let offset = rotate(localX, localY, angle)
        return TrackPoint(x: x + offset.x, y: y + offset.y)
    }

    private func below(_ point: TrackPoint, track: Track) -> Bool {
        point.y < track.height(at: point.x) - 0.03
    }

    private func velocity(at px: Double, _ py: Double, snap: (Double, Double, Double)) -> TrackPoint {
        let rx = px - x
        let ry = py - y
        return TrackPoint(x: snap.0 - snap.2 * ry, y: snap.1 + snap.2 * rx)
    }

    private mutating func apply(
        forceX: Double,
        forceY: Double,
        at px: Double,
        _ py: Double,
        mass: Double,
        inertia: Double,
        dt: Double
    ) {
        vx += forceX / mass * dt
        vy += forceY / mass * dt
        let rx = px - x
        let ry = py - y
        omega += (rx * forceY - ry * forceX) / inertia * dt
    }
}

private struct Contact {
    var x: Double
    var y: Double
    var nx: Double
    var ny: Double
    var pen: Double
    var rear: Bool
}

func rotate(_ x: Double, _ y: Double, _ angle: Double) -> TrackPoint {
    let c = cos(angle)
    let s = sin(angle)
    return TrackPoint(x: x * c - y * s, y: x * s + y * c)
}

func clamp(_ value: Double, _ low: Double, _ high: Double) -> Double {
    min(max(value, low), high)
}
