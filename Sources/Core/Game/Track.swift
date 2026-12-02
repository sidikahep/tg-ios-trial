import Foundation

public struct TrackPoint: Equatable, Sendable, Hashable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct Track: Equatable, Sendable {
    public var points: [TrackPoint]
    public var finishX: Double

    public init(points: [TrackPoint], finishX: Double) {
        self.points = points
        self.finishX = finishX
    }

    public func height(at x: Double) -> Double {
        let (a, b) = segment(at: x)
        let dx = b.x - a.x
        let t = dx == 0 ? 0 : (x - a.x) / dx
        return a.y + (b.y - a.y) * t
    }

    public func slope(at x: Double) -> Double {
        let (a, b) = segment(at: x)
        let dx = b.x - a.x
        if dx == 0 { return 0 }
        return (b.y - a.y) / dx
    }

    public func normal(at x: Double) -> TrackPoint {
        let (a, b) = segment(at: x)
        let dx = b.x - a.x
        let dy = b.y - a.y
        let length = (dx * dx + dy * dy).squareRoot()
        let scale = length == 0 ? 1 : length
        var nx = -dy / scale
        var ny = dx / scale
        if ny < 0 {
            nx = -nx
            ny = -ny
        }
        return TrackPoint(x: nx, y: ny)
    }

    /// A crest with a flat top and a drop. Hill lessons stay under this.
    public var hasJumpTable: Bool {
        guard points.count >= 4 else { return false }
        for index in 1..<(points.count - 2) {
            let rise = points[index].y - points[index - 1].y
            let flat = points[index + 1].y - points[index].y
            let drop = points[index + 2].y - points[index + 1].y
            if rise > 0.3, abs(flat) < 0.08, drop < -0.3 {
                return true
            }
        }
        return false
    }

    func segment(at x: Double) -> (TrackPoint, TrackPoint) {
        let points = self.points
        if points.count < 2 {
            let only = points.first ?? TrackPoint(x: 0, y: 0)
            return (only, TrackPoint(x: only.x + 1, y: only.y))
        }
        if x <= points[0].x { return (points[0], points[1]) }
        for index in 0..<(points.count - 1) where points[index].x <= x && x <= points[index + 1].x {
            return (points[index], points[index + 1])
        }
        return (points[points.count - 2], points[points.count - 1])
    }
}

extension Track {
    public static func flat(length: Int = 40, y: Double = 0) -> Track {
        let points = (0..<length).map { TrackPoint(x: Double($0) * 2, y: y) }
        return Track(points: points, finishX: points[points.count - 1].x - 4)
    }

    public static func slope(degrees: Double, length: Int = 30) -> Track {
        let angle = degrees * .pi / 180
        var points: [TrackPoint] = (0..<4).map { TrackPoint(x: Double($0) * 2, y: 0) }
        var x = points[points.count - 1].x
        var y = 0.0
        for _ in 0..<length {
            x += 1
            y += tan(angle)
            points.append(TrackPoint(x: x, y: y))
        }
        for _ in 0..<6 {
            x += 2
            points.append(TrackPoint(x: x, y: y))
        }
        return Track(points: points, finishX: x - 2)
    }

    /// A wall the raw builder would not publish.
    public static func spike() -> Track {
        let points = [
            TrackPoint(x: 0, y: 0),
            TrackPoint(x: 8, y: 0),
            TrackPoint(x: 8.3, y: 3.2),
            TrackPoint(x: 8.6, y: 0),
            TrackPoint(x: 24, y: 0),
        ]
        return Track(points: points, finishX: 20)
    }
}
