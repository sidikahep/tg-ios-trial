import Foundation

public struct VehicleSpec: Equatable, Sendable {
    public var mass: Double
    public var wheelbase: Double
    public var radius: Double
    public var rest: Double
    public var travel: Double
    public var stiffness: Double
    public var damping: Double
    public var grip: Double
    public var engine: Double
    public var brake: Double
    public var airTorque: Double
    public var inertia: Double
    public var tip: Double
    public var grace: Double
}

public enum VehicleKind: String, CaseIterable, Codable, Sendable, Equatable {
    case trial
    case pitbike
    case quad
    case buggy
    case enduro
    case monster

    public var title: String {
        switch self {
        case .trial: "Триал"
        case .pitbike: "Питбайк"
        case .quad: "Квадроцикл"
        case .buggy: "Багги"
        case .enduro: "Эндуро"
        case .monster: "Монстр"
        }
    }

    /// League that must be cleared before this machine is available. Trial is open.
    public var leagueGate: Int? {
        switch self {
        case .trial, .pitbike: nil
        case .quad: 0
        case .buggy: 1
        case .enduro, .monster: 2
        }
    }

    public var spec: VehicleSpec {
        switch self {
        case .trial:
            VehicleSpec(mass: 78, wheelbase: 1.28, radius: 0.30, rest: 0.46, travel: 0.24, stiffness: 16_000, damping: 1_500, grip: 1.05, engine: 340, brake: 640, airTorque: 220, inertia: 18, tip: 1.25, grace: 0.75)
        case .quad:
            VehicleSpec(mass: 130, wheelbase: 1.55, radius: 0.34, rest: 0.42, travel: 0.20, stiffness: 26_000, damping: 2_400, grip: 0.95, engine: 460, brake: 900, airTorque: 110, inertia: 48, tip: 1.45, grace: 0.9)
        case .buggy:
            VehicleSpec(mass: 170, wheelbase: 1.95, radius: 0.40, rest: 0.48, travel: 0.22, stiffness: 32_000, damping: 3_000, grip: 0.88, engine: 560, brake: 1_100, airTorque: 70, inertia: 90, tip: 1.35, grace: 0.85)
        case .pitbike:
            VehicleSpec(mass: 62, wheelbase: 1.05, radius: 0.26, rest: 0.40, travel: 0.22, stiffness: 14_000, damping: 1_200, grip: 1.0, engine: 300, brake: 520, airTorque: 320, inertia: 12, tip: 1.15, grace: 0.65)
        case .enduro:
            VehicleSpec(mass: 74, wheelbase: 1.42, radius: 0.31, rest: 0.50, travel: 0.28, stiffness: 15_000, damping: 1_400, grip: 1.15, engine: 480, brake: 700, airTorque: 280, inertia: 16, tip: 1.3, grace: 0.7)
        case .monster:
            VehicleSpec(mass: 210, wheelbase: 2.05, radius: 0.52, rest: 0.58, travel: 0.32, stiffness: 36_000, damping: 3_400, grip: 0.9, engine: 680, brake: 1_300, airTorque: 45, inertia: 130, tip: 1.55, grace: 1.05)
        }
    }

    /// Rise-over-run budget the generator is allowed to use on this machine and world.
    public func slopeBudget(in world: WorldKind) -> Double {
        let mu = spec.grip * world.grip * 0.45
        return atan(mu) * 0.62
    }
}
