import Foundation

public struct TouchRect: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public func contains(x: Double, y: Double) -> Bool {
        guard width > 0, height > 0 else { return false }
        return x >= self.x && y >= self.y && x <= self.x + width && y <= self.y + height
    }

    public func intersects(_ other: TouchRect) -> Bool {
        let maxX = min(x + width, other.x + other.width)
        let maxY = min(y + height, other.y + other.height)
        let minX = max(x, other.x)
        let minY = max(y, other.y)
        return maxX > minX && maxY > minY
    }
}

public enum RecordHoldRule {
    /// Five seconds on the record tile is the only way into the hidden site.
    public static let seconds: TimeInterval = 5

    public static func opensSecret(
        duration: TimeInterval,
        startX: Double,
        startY: Double,
        record: TouchRect
    ) -> Bool {
        duration >= seconds && record.contains(x: startX, y: startY)
    }
}

public enum RideClock {
    /// The secret layer and pause both freeze the ride. The picture stays up.
    public static func advances(secretOpen: Bool, paused: Bool) -> Bool {
        !secretOpen && !paused
    }
}
