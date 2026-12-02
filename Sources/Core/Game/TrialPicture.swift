import Foundation

public enum TrialPicture {
    public struct Mark: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var angle: Double
        public var lean: Double
    }

    /// Drawing reads the bike and returns marks. It does not step the ride.
    public static func mark(of bike: TrialBike) -> Mark {
        Mark(x: bike.x, y: bike.y, angle: bike.angle, lean: bike.lean)
    }
}
