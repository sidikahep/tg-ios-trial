import Foundation

public enum WorldKind: String, CaseIterable, Codable, Sendable, Equatable {
    case earth
    case moon
    case mars
    case ice

    public var title: String {
        switch self {
        case .earth: "Земля"
        case .moon: "Луна"
        case .mars: "Марс"
        case .ice: "Лёд"
        }
    }

    public var gravity: Double {
        switch self {
        case .earth: 12
        case .moon: 2
        case .mars: 4.56
        case .ice: 12
        }
    }

    /// Multiplier on the vehicle's tire friction.
    public var grip: Double {
        switch self {
        case .earth: 1
        case .moon: 0.55
        case .mars: 0.82
        case .ice: 0.16
        }
    }
}
