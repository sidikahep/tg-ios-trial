import Foundation

public enum WorldKind: String, CaseIterable, Codable, Sendable, Equatable {
    case earth
    case sand
    case jungle
    case ice
    case caldera
    case mars
    case moon

    public var title: String {
        switch self {
        case .earth: "Земля"
        case .sand: "Песок"
        case .jungle: "Чаща"
        case .ice: "Лёд"
        case .caldera: "Кальдера"
        case .mars: "Марс"
        case .moon: "Луна"
        }
    }

    public var gravity: Double {
        switch self {
        case .earth, .sand, .jungle: 12
        case .ice: 12
        case .caldera: 9.2
        case .mars: 4.56
        case .moon: 2
        }
    }

    /// Multiplier on the vehicle's tire friction.
    public var grip: Double {
        switch self {
        case .earth: 1
        case .sand: 0.42
        case .jungle: 1.12
        case .ice: 0.16
        case .caldera: 0.7
        case .mars: 0.82
        case .moon: 0.55
        }
    }
}
