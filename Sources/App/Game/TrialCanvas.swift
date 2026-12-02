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
            let scale = (air ? 46 : 54) * min(size.width, size.height) / 390
            let camera = bike.x + bike.vx * 0.18
            func project(_ point: TrackPoint) -> CGPoint {
                CGPoint(
                    x: size.width * 0.38 + CGFloat((point.x - camera) * scale),
                    y: size.height * 0.62 - CGFloat(point.y * scale)
                )
            }

            drawSky(in: &context, size: size, camera: camera, scale: scale)
            drawGround(in: &context, size: size, project: project, scale: scale)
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

    private func drawFlag(at point: CGPoint, color: Color, in context: inout GraphicsContext) {
        var pole = Path()
        pole.move(to: point)
        pole.addLine(to: CGPoint(x: point.x, y: point.y - 28))
        context.stroke(pole, with: .color(.white), lineWidth: 2)
        let cloth = CGRect(x: point.x, y: point.y - 28, width: 16, height: 10)
        context.fill(Path(cloth), with: .color(color))
    }

    private func drawBike(in context: inout GraphicsContext, project: (TrackPoint) -> CGPoint, scale: CGFloat) {
        let rear = project(bike.wheel(rear: true))
        let front = project(bike.wheel(rear: false))
        let spec = bike.vehicle.spec
        let rearRadius = CGFloat(spec.radius) * scale * (bike.vehicle == .buggy ? 1.15 : 1)
        let frontRadius = CGFloat(spec.radius) * scale * (bike.vehicle == .buggy ? 0.82 : 1)
        let spread = crashed ? 10 * sin(bike.time * 18) : 0
        drawWheel(at: CGPoint(x: rear.x - spread, y: rear.y), radius: rearRadius, spin: bike.x * 6, in: &context)
        drawWheel(at: CGPoint(x: front.x + spread, y: front.y), radius: frontRadius, spin: bike.x * 6, in: &context)
        if bike.vehicle == .quad {
            drawWheel(at: CGPoint(x: rear.x - 8, y: rear.y + 3), radius: rearRadius * 0.92, spin: bike.x * 6, in: &context)
        }
        var frame = Path()
        frame.move(to: rear)
        frame.addLine(to: front)
        context.stroke(frame, with: .color(paint), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        let mid = CGPoint(x: (rear.x + front.x) / 2, y: (rear.y + front.y) / 2 - 8)
        let engine = CGRect(x: mid.x - 10, y: mid.y - 6, width: bike.vehicle == .buggy ? 28 : 18, height: 10)
        context.fill(Path(roundedRect: engine, cornerRadius: 3), with: .color(paint.opacity(0.9)))
        drawRider(rear: rear, front: front, in: &context)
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

    private func drawRider(rear: CGPoint, front: CGPoint, in context: inout GraphicsContext) {
        let lean = CGFloat(bike.lean)
        let seat = CGPoint(x: rear.x + (front.x - rear.x) * 0.42, y: rear.y + (front.y - rear.y) * 0.42 - 16)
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
        case .moon:
            [Color(red: 0.02, green: 0.03, blue: 0.06), Color(red: 0.16, green: 0.17, blue: 0.20)]
        case .mars:
            [Color(red: 0.55, green: 0.28, blue: 0.22), Color(red: 0.86, green: 0.55, blue: 0.38)]
        case .ice:
            [Color(red: 0.75, green: 0.88, blue: 0.95), Color(red: 0.93, green: 0.97, blue: 1)]
        }
    }

    private var farHill: Color {
        switch bike.world {
        case .earth: Color(red: 0.35, green: 0.55, blue: 0.38).opacity(0.45)
        case .moon: Color(white: 0.35).opacity(0.35)
        case .mars: Color(red: 0.45, green: 0.22, blue: 0.16).opacity(0.45)
        case .ice: Color(red: 0.75, green: 0.86, blue: 0.95).opacity(0.7)
        }
    }

    private var nearHill: Color {
        switch bike.world {
        case .earth: Color(red: 0.22, green: 0.40, blue: 0.26).opacity(0.55)
        case .moon: Color(white: 0.25).opacity(0.55)
        case .mars: Color(red: 0.38, green: 0.16, blue: 0.12).opacity(0.6)
        case .ice: Color(red: 0.62, green: 0.78, blue: 0.9).opacity(0.75)
        }
    }

    private var soil: Color {
        switch bike.world {
        case .earth: Color(red: 0.32, green: 0.22, blue: 0.12)
        case .moon: Color(red: 0.45, green: 0.45, blue: 0.47)
        case .mars: Color(red: 0.55, green: 0.24, blue: 0.14)
        case .ice: Color(red: 0.82, green: 0.92, blue: 0.96)
        }
    }

    private var lip: Color {
        switch bike.world {
        case .earth: Color(red: 0.55, green: 0.72, blue: 0.32)
        case .moon: Color(white: 0.82)
        case .mars: Color(red: 0.82, green: 0.45, blue: 0.28)
        case .ice: Color.white
        }
    }

    private var dustColor: Color {
        switch bike.world {
        case .earth: Color(red: 0.62, green: 0.48, blue: 0.32)
        case .moon: Color(white: 0.75)
        case .mars: Color(red: 0.8, green: 0.45, blue: 0.28)
        case .ice: Color.white
        }
    }

    private var paint: Color {
        switch bike.vehicle {
        case .trial: Color(red: 0.86, green: 0.16, blue: 0.12)
        case .quad: Color(red: 0.12, green: 0.45, blue: 0.28)
        case .buggy: Color(red: 0.95, green: 0.62, blue: 0.1)
        case .enduro: Color(red: 0.15, green: 0.35, blue: 0.75)
        }
    }

    private var suit: Color {
        switch bike.vehicle {
        case .trial: Color(red: 0.95, green: 0.82, blue: 0.15)
        case .quad: Color(red: 0.2, green: 0.55, blue: 0.35)
        case .buggy: Color(red: 0.25, green: 0.25, blue: 0.28)
        case .enduro: Color(red: 0.85, green: 0.9, blue: 0.95)
        }
    }
}
