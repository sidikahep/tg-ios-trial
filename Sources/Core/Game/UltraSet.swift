import Foundation

public struct UltraSet: Equatable, Sendable, Codable {
    public var immortal = false
    public var moonGravity = false
    public var superGrip = false
    public var powerMotor = false
    public var slowMotion = false
    public var allPark = false
    public var ghostTrace = false

    public init(
        immortal: Bool = false,
        moonGravity: Bool = false,
        superGrip: Bool = false,
        powerMotor: Bool = false,
        slowMotion: Bool = false,
        allPark: Bool = false,
        ghostTrace: Bool = false
    ) {
        self.immortal = immortal
        self.moonGravity = moonGravity
        self.superGrip = superGrip
        self.powerMotor = powerMotor
        self.slowMotion = slowMotion
        self.allPark = allPark
        self.ghostTrace = ghostTrace
    }

    public static let off = UltraSet()

    /// Forces the finish must not treat as a fair record.
    public var changesForces: Bool {
        immortal || moonGravity || superGrip || powerMotor || slowMotion
    }

    public var allowsRecord: Bool { !changesForces }
}
