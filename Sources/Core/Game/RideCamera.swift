import Foundation

/// Side view for a phone held upright. The chassis sits left of center so the hill ahead stays on screen, and above the buttons.
public struct RideCamera: Equatable, Sendable {
    public var scale: Double
    public var anchorX: Double
    public var anchorY: Double

    public init(width: Double, height: Double, airborne: Bool) {
        let shortSide = min(max(width, 1), max(height, 1))
        let zoom = airborne ? 34.0 : 40.0
        scale = zoom * shortSide / 390
        anchorX = 0.26
        anchorY = 0.68
    }

    public func project(
        pointX: Double,
        pointY: Double,
        cameraX: Double,
        width: Double,
        height: Double
    ) -> (x: Double, y: Double) {
        (
            width * anchorX + (pointX - cameraX) * scale,
            height * anchorY - pointY * scale
        )
    }
}
