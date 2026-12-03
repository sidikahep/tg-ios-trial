import SwiftUI
import PuzzleBoxCore

struct TrialCanvas: View {
    var bike: TrialBike
    var track: Track
    var trace: [TrackPoint]
    var showTrace: Bool
    var crashed: Bool

    var body: some View {
        Canvas { context, size in
            let air = bike.frontPen <= 0 && bike.rearPen <= 0
            let framing = RideCamera(width: size.width, height: size.height, airborne: air)
            let scale = framing.scale
            let camera = bike.x + bike.vx * 0.18
            func project(_ point: TrackPoint) -> CGPoint {
                let placed = framing.project(
                    pointX: point.x,
                    pointY: point.y,
                    cameraX: camera,
                    width: size.width,
                    height: size.height
                )
                return CGPoint(x: placed.x, y: placed.y)
            }

            drawSky(in: &context, size: size, camera: camera, scale: scale)
            drawGround(in: &context, size: size, project: project, scale: scale)
            drawScenery(in: &context, size: size)
            if showTrace, trace.count > 1 {
                var path = Path()
                path.move(to: project(trace[0]))
                for point in trace.dropFirst() {
                    path.addLine(to: project(point))
                }
                context.stroke(path, with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 2, dash: [5, 6]))
            }
            drawBike(in: &context, project: project, scale: CGFloat(scale))
        }
    }

    private func drawSky(in context: inout GraphicsContext, size: CGSize, camera: Double, scale: Double) {
        let sky = skyColors
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: sky),
                startPoint: CGPoint(x: 0, y: 0),
                endPoint: CGPoint(x: 0, y: size.height)
            )
        )
        for layer in 0..<2 {
            let parallax = CGFloat(camera * scale * (layer == 0 ? 0.15 : 0.32))
            let base = size.height * (layer == 0 ? 0.48 : 0.56)
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: size.height))
            let step = size.width / 8
            for index in 0...8 {
                let x = CGFloat(index) * step
                let wave = sin((x + parallax) / 90) * (layer == 0 ? 18 : 28)
                hill.addLine(to: CGPoint(x: x, y: base + wave))
            }
            hill.addLine(to: CGPoint(x: size.width, y: size.height))
            hill.closeSubpath()
            let shade = layer == 0 ? farHill : nearHill
            context.fill(hill, with: .color(shade))
        }
    }

    private func drawGround(
        in context: inout GraphicsContext,
        size: CGSize,
        project: (TrackPoint) -> CGPoint,
        scale: Double
    ) {
        guard track.points.count > 1 else { return }
        var ribbon = Path()
        var edge: [CGPoint] = []
        for point in track.points {
            let screen = project(point)
            let lip = CGPoint(x: screen.x, y: screen.y - CGFloat(scale * 0.08))
            edge.append(lip)
        }
        if let first = edge.first {
            ribbon.move(to: first)
            for point in edge.dropFirst() { ribbon.addLine(to: point) }
            ribbon.addLine(to: CGPoint(x: edge.last?.x ?? size.width, y: size.height))
            ribbon.addLine(to: CGPoint(x: first.x, y: size.height))
            ribbon.closeSubpath()
        }
        context.fill(ribbon, with: .color(soil))
        var crest = Path()
        if let first = edge.first {
            crest.move(to: first)
            for point in edge.dropFirst() { crest.addLine(to: point) }
        }
        context.stroke(crest, with: .color(lip), style: StrokeStyle(lineWidth: 5, lineJoin: .round))
        if let start = track.points.first {
            drawFlag(at: project(start), color: .white, in: &context)
        }
        let finish = TrackPoint(x: track.finishX, y: track.height(at: track.finishX))
        drawFlag(at: project(finish), color: Color(red: 0.95, green: 0.28, blue: 0.22), in: &context)
    }

    private func drawScenery(in context: inout GraphicsContext, size: CGSize) {
        switch bike.world {
        case .moon:
            for index in 0..<4 {
                let x = size.width * (0.12 + CGFloat(index) * 0.22)
                let y = size.height * 0.7
                let radius = CGFloat(8 + index * 4)
                let crater = CGRect(x: x, y: y, width: radius * 2, height: radius * 0.55)
                context.stroke(Path(ellipseIn: crater), with: .color(.white.opacity(0.28)), lineWidth: 1)
            }
        case .sand:
            var dune = Path()
            dune.move(to: CGPoint(x: 0, y: size.height * 0.58))
            dune.addQuadCurve(
                to: CGPoint(x: size.width, y: size.height * 0.62),
                control: CGPoint(x: size.width * 0.5, y: size.height * 0.48)
            )
            context.stroke(dune, with: .color(Color(red: 0.86, green: 0.72, blue: 0.42).opacity(0.7)), lineWidth: 3)
        case .jungle:
            for index in 0..<5 {
                let x = size.width * (0.08 + CGFloat(index) * 0.2)
                var trunk = Path()
                trunk.move(to: CGPoint(x: x, y: size.height * 0.72))
                trunk.addLine(to: CGPoint(x: x, y: size.height * 0.34))
                context.stroke(trunk, with: .color(Color(red: 0.18, green: 0.28, blue: 0.12)), lineWidth: 4)
                let crown = CGRect(x: x - 16, y: size.height * 0.28, width: 32, height: 18)
                context.fill(Path(ellipseIn: crown), with: .color(Color(red: 0.08, green: 0.32, blue: 0.14).opacity(0.85)))
            }
        case .caldera:
            let glow = CGRect(x: size.width * 0.58, y: size.height * 0.4, width: 90, height: 26)
            context.fill(Path(ellipseIn: glow), with: .color(Color.orange.opacity(0.55)))
        case .ice:
            for index in 0..<6 {
                let x = size.width * (0.1 + CGFloat(index) * 0.15)
                var flake = Path()
                flake.move(to: CGPoint(x: x, y: size.height * 0.2))
                flake.addLine(to: CGPoint(x: x, y: size.height * 0.2 + 8))
                context.stroke(flake, with: .color(.white.opacity(0.7)), lineWidth: 1)
            }
        case .earth, .mars:
            break
        }
    }

    private func drawFlag(at point: CGPoint, color: Color, in context: inout GraphicsContext) {
        var pole = Path()
        pole.move(to: point)
        pole.addLine(to: CGPoint(x: point.x, y: point.y - 28))
        context.stroke(pole, with: .color(.white), lineWidth: 2)
        let cloth = CGRect(x: point.x, y: point.y - 28, width: 16, height: 10)
        context.fill(Path(cloth), with: .color(color))
    }

    private func drawBike(in context: inout GraphicsContext, project: (TrackPoint) -> CGPoint, scale: CGFloat) {
        let look = BikeLook.of(bike.vehicle)
        let rear = project(bike.wheel(rear: true))
        let front = project(bike.wheel(rear: false))
        let spec = bike.vehicle.spec
        let rearRadius = CGFloat(spec.radius) * scale * look.rearScale
        let frontRadius = CGFloat(spec.radius) * scale * look.frontScale
        let spread = crashed ? 10 * sin(bike.time * 18) : 0
        drawWheel(at: CGPoint(x: rear.x - spread, y: rear.y), radius: rearRadius, spin: bike.x * 6, in: &context)
        drawWheel(at: CGPoint(x: front.x + spread, y: front.y), radius: frontRadius, spin: bike.x * 6, in: &context)
        if look.twinRear {
            drawWheel(
                at: CGPoint(x: rear.x - rearRadius * 0.45, y: rear.y + 3),
                radius: rearRadius * 0.92,
                spin: bike.x * 6,
                in: &context
            )
        }
        var frame = Path()
        frame.move(to: rear)
        frame.addLine(to: front)
        context.stroke(frame, with: .color(paint), style: StrokeStyle(lineWidth: look.frameWidth, lineCap: .round))
        let mid = CGPoint(x: (rear.x + front.x) / 2, y: (rear.y + front.y) / 2 - look.seatDrop * 0.4)
        let engine = CGRect(
            x: mid.x - look.bodyWidth / 2,
            y: mid.y - look.bodyHeight / 2,
            width: look.bodyWidth,
            height: look.bodyHeight
        )
        context.fill(Path(roundedRect: engine, cornerRadius: 3), with: .color(paint.opacity(0.9)))
        drawRider(rear: rear, front: front, seatDrop: look.seatDrop, in: &context)
        if bike.rearPen > 0, bike.vx > 1 {
            let dust = CGRect(x: rear.x - 16, y: rear.y - 4, width: 10, height: 6)
            context.fill(Path(ellipseIn: dust), with: .color(dustColor.opacity(0.55)))
        }
    }

    private func drawWheel(at center: CGPoint, radius: CGFloat, spin: Double, in context: inout GraphicsContext) {
        let tire = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.stroke(Path(ellipseIn: tire), with: .color(Color(white: 0.12)), lineWidth: max(2, radius * 0.28))
        let hub = radius * 0.28
        context.fill(Path(ellipseIn: CGRect(x: center.x - hub, y: center.y - hub, width: hub * 2, height: hub * 2)), with: .color(.white.opacity(0.85)))
        var spoke = Path()
        let angle = spin
        spoke.move(to: CGPoint(x: center.x + CGFloat(cos(angle)) * radius * 0.75, y: center.y + CGFloat(sin(angle)) * radius * 0.75))
        spoke.addLine(to: CGPoint(x: center.x - CGFloat(cos(angle)) * radius * 0.75, y: center.y - CGFloat(sin(angle)) * radius * 0.75))
        context.stroke(spoke, with: .color(.white.opacity(0.7)), lineWidth: 1.5)
    }

    private func drawRider(rear: CGPoint, front: CGPoint, seatDrop: CGFloat, in context: inout GraphicsContext) {
        let lean = CGFloat(bike.lean)
        let seat = CGPoint(x: rear.x + (front.x - rear.x) * 0.42, y: rear.y + (front.y - rear.y) * 0.42 - seatDrop)
        let hip = CGPoint(x: seat.x + lean * 6, y: seat.y)
        let shoulder = CGPoint(x: hip.x + lean * 10, y: hip.y - 16)
        let helmet = CGPoint(x: shoulder.x + lean * 4, y: shoulder.y - 8)
        var body = Path()
        body.move(to: hip)
        body.addLine(to: shoulder)
        context.stroke(body, with: .color(suit), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        let bar = CGPoint(x: front.x - 6, y: front.y - 14)
        var arm = Path()
        arm.move(to: shoulder)
        arm.addLine(to: bar)
        context.stroke(arm, with: .color(suit), lineWidth: 3)
        var leg = Path()
        leg.move(to: hip)
        leg.addLine(to: CGPoint(x: rear.x + 8, y: rear.y - 4))
        context.stroke(leg, with: .color(suit), lineWidth: 3)
        let head = CGRect(x: helmet.x - 5, y: helmet.y - 5, width: 10, height: 10)
        context.fill(Path(ellipseIn: head), with: .color(suit))
        context.fill(
            Path(ellipseIn: CGRect(x: helmet.x - 2, y: helmet.y - 2, width: 4, height: 3)),
            with: .color(.white.opacity(0.8))
        )
    }

    private var skyColors: [Color] {
        switch bike.world {
        case .earth:
            [Color(red: 0.45, green: 0.72, blue: 0.95), Color(red: 0.86, green: 0.93, blue: 0.86)]
        case .sand:
            [Color(red: 0.95, green: 0.78, blue: 0.45), Color(red: 0.98, green: 0.9, blue: 0.7)]
        case .jungle:
            [Color(red: 0.12, green: 0.28, blue: 0.18), Color(red: 0.45, green: 0.62, blue: 0.32)]
        case .moon:
            [Color(red: 0.02, green: 0.03, blue: 0.06), Color(red: 0.16, green: 0.17, blue: 0.20)]
        case .mars:
            [Color(red: 0.55, green: 0.28, blue: 0.22), Color(red: 0.86, green: 0.55, blue: 0.38)]
        case .caldera:
            [Color(red: 0.18, green: 0.05, blue: 0.04), Color(red: 0.72, green: 0.28, blue: 0.08)]
        case .ice:
            [Color(red: 0.75, green: 0.88, blue: 0.95), Color(red: 0.93, green: 0.97, blue: 1)]
        }
    }

    private var farHill: Color {
        switch bike.world {
        case .earth: Color(red: 0.35, green: 0.55, blue: 0.38).opacity(0.45)
        case .sand: Color(red: 0.72, green: 0.55, blue: 0.28).opacity(0.4)
        case .jungle: Color(red: 0.08, green: 0.22, blue: 0.1).opacity(0.55)
        case .moon: Color(white: 0.35).opacity(0.35)
        case .mars: Color(red: 0.45, green: 0.22, blue: 0.16).opacity(0.45)
        case .caldera: Color(red: 0.28, green: 0.08, blue: 0.05).opacity(0.5)
        case .ice: Color(red: 0.75, green: 0.86, blue: 0.95).opacity(0.7)
        }
    }

    private var nearHill: Color {
        switch bike.world {
        case .earth: Color(red: 0.22, green: 0.40, blue: 0.26).opacity(0.55)
        case .sand: Color(red: 0.62, green: 0.42, blue: 0.18).opacity(0.55)
        case .jungle: Color(red: 0.05, green: 0.18, blue: 0.08).opacity(0.65)
        case .moon: Color(white: 0.25).opacity(0.55)
        case .mars: Color(red: 0.38, green: 0.16, blue: 0.12).opacity(0.6)
        case .caldera: Color(red: 0.2, green: 0.05, blue: 0.04).opacity(0.65)
        case .ice: Color(red: 0.62, green: 0.78, blue: 0.9).opacity(0.75)
        }
    }

    private var soil: Color {
        switch bike.world {
        case .earth: Color(red: 0.32, green: 0.22, blue: 0.12)
        case .sand: Color(red: 0.76, green: 0.58, blue: 0.28)
        case .jungle: Color(red: 0.16, green: 0.24, blue: 0.1)
        case .moon: Color(red: 0.45, green: 0.45, blue: 0.47)
        case .mars: Color(red: 0.55, green: 0.24, blue: 0.14)
        case .caldera: Color(red: 0.22, green: 0.1, blue: 0.08)
        case .ice: Color(red: 0.82, green: 0.92, blue: 0.96)
        }
    }

    private var lip: Color {
        switch bike.world {
        case .earth: Color(red: 0.55, green: 0.72, blue: 0.32)
        case .sand: Color(red: 0.9, green: 0.74, blue: 0.36)
        case .jungle: Color(red: 0.25, green: 0.55, blue: 0.18)
        case .moon: Color(white: 0.82)
        case .mars: Color(red: 0.82, green: 0.45, blue: 0.28)
        case .caldera: Color(red: 0.85, green: 0.32, blue: 0.08)
        case .ice: Color.white
        }
    }

    private var dustColor: Color {
        switch bike.world {
        case .earth: Color(red: 0.62, green: 0.48, blue: 0.32)
        case .sand: Color(red: 0.9, green: 0.78, blue: 0.45)
        case .jungle: Color(red: 0.3, green: 0.4, blue: 0.18)
        case .moon: Color(white: 0.75)
        case .mars: Color(red: 0.8, green: 0.45, blue: 0.28)
        case .caldera: Color(red: 0.7, green: 0.25, blue: 0.08)
        case .ice: Color.white
        }
    }

    private var paint: Color {
        switch bike.vehicle {
        case .trial: Color(red: 0.86, green: 0.16, blue: 0.12)
        case .pitbike: Color(red: 0.95, green: 0.35, blue: 0.55)
        case .quad: Color(red: 0.12, green: 0.45, blue: 0.28)
        case .buggy: Color(red: 0.95, green: 0.62, blue: 0.1)
        case .enduro: Color(red: 0.15, green: 0.35, blue: 0.75)
        case .monster: Color(red: 0.45, green: 0.08, blue: 0.08)
        }
    }

    private var suit: Color {
        switch bike.vehicle {
        case .trial: Color(red: 0.95, green: 0.82, blue: 0.15)
        case .pitbike: Color(red: 0.2, green: 0.75, blue: 0.85)
        case .quad: Color(red: 0.2, green: 0.55, blue: 0.35)
        case .buggy: Color(red: 0.25, green: 0.25, blue: 0.28)
        case .enduro: Color(red: 0.85, green: 0.9, blue: 0.95)
        case .monster: Color(red: 0.15, green: 0.15, blue: 0.16)
        }
    }
}

private struct BikeLook {
    var rearScale: CGFloat
    var frontScale: CGFloat
    var twinRear: Bool
    var frameWidth: CGFloat
    var bodyWidth: CGFloat
    var bodyHeight: CGFloat
    var seatDrop: CGFloat

    static func of(_ vehicle: VehicleKind) -> BikeLook {
        switch vehicle {
        case .trial:
            BikeLook(rearScale: 1, frontScale: 1, twinRear: false, frameWidth: 4, bodyWidth: 18, bodyHeight: 10, seatDrop: 16)
        case .pitbike:
            BikeLook(rearScale: 0.82, frontScale: 0.78, twinRear: false, frameWidth: 3, bodyWidth: 12, bodyHeight: 7, seatDrop: 18)
        case .quad:
            BikeLook(rearScale: 1, frontScale: 0.92, twinRear: true, frameWidth: 5, bodyWidth: 22, bodyHeight: 12, seatDrop: 14)
        case .buggy:
            BikeLook(rearScale: 1.15, frontScale: 0.82, twinRear: false, frameWidth: 5, bodyWidth: 34, bodyHeight: 14, seatDrop: 12)
        case .enduro:
            BikeLook(rearScale: 1.05, frontScale: 1.05, twinRear: false, frameWidth: 3.5, bodyWidth: 16, bodyHeight: 8, seatDrop: 20)
        case .monster:
            BikeLook(rearScale: 1.35, frontScale: 1.35, twinRear: false, frameWidth: 7, bodyWidth: 40, bodyHeight: 16, seatDrop: 8)
        }
    }
}
