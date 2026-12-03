import SwiftUI
import UIKit
import PuzzleBoxCore

struct GameView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = TrialStore()
    @State private var ride: Ride?
    @State private var paused = false
    @State private var controls = RideControls()
    @State private var showSettings = false
    @State private var world: WorldKind = .earth
    @State private var vehicle: VehicleKind = .trial
    @State private var roll: UInt64 = 1
    @State private var notedFinish = false
    @State private var lastSecretAttempt = Date.distantPast

    var body: some View {
        ZStack {
            if let ride {
                rideScreen(ride)
            } else {
                menu
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.02))
        .sheet(isPresented: $showSettings) {
            GameSettingsView(store: store)
        }
        .task { await loop() }
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 12) {
            header(title: "Gravity", time: nil, best: menuBest)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(0..<3, id: \.self) { league in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(leagueTitle(league))
                                    .font(.caption.weight(.semibold))
                                ForEach(Campaign.tracks(in: league)) { track in
                                    Button(track.name) { startLeague(track) }
                                        .buttonStyle(.bordered)
                                        .disabled(!store.allows(track.vehicle))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(WorldKind.allCases, id: \.self) { item in
                                chip(item.title, on: world == item) { world = item }
                            }
                            ForEach(VehicleKind.allCases, id: \.self) { item in
                                chip(item.title, on: vehicle == item) { vehicle = item }
                                    .disabled(!store.allows(item))
                            }
                        }
                    }
                    Button("Генерация") { startGenerated() }
                        .buttonStyle(.borderedProminent)
                        .disabled(!store.allows(vehicle))
                }
            }
        }
        .padding(16)
    }

    private func rideScreen(_ ride: Ride) -> some View {
        ZStack {
            TrialCanvas(
                bike: ride.bike,
                track: ride.track,
                trace: ride.trace,
                showTrace: store.ultras.ghostTrace,
                crashed: ride.bike.crashed
            )
            .ignoresSafeArea()
            VStack(spacing: 8) {
                header(title: ride.title, time: ride.bike.time, best: store.bestTime(vehicle: ride.vehicle, world: ride.world, seed: ride.seed, trackID: ride.trackID))
                progress(ride)
                if store.ultras.changesForces {
                    Text("Ультра")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.yellow.opacity(0.85), in: Capsule())
                }
                Spacer()
                controlsBar
            }
            .padding(12)
            if ride.bike.crashed || ride.bike.finished {
                result(ride)
            }
        }
    }

    private func header(title: String, time: Double?, best: Double?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.title3.weight(.heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let time {
                        Text(Self.format(time))
                            .font(.headline.monospacedDigit())
                    }
                }
                Spacer(minLength: 8)
                recordBox(best)
            }
            if ride != nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button(paused ? "Дальше" : "Пауза") { paused.toggle() }
                            .buttonStyle(.bordered)
                        Button("Заново") { restart() }
                            .buttonStyle(.bordered)
                        Button("Новая карта") { startGenerated() }
                            .buttonStyle(.bordered)
                        Button("Меню") { ride = nil }
                            .buttonStyle(.bordered)
                    }
                }
            } else {
                Button("Настройки") { showSettings = true }
                    .buttonStyle(.bordered)
            }
        }
    }

    private func recordBox(_ best: Double?) -> some View {
        VStack(spacing: 2) {
            Text("РЕКОРД").font(.caption2)
            Text(best.map(Self.format) ?? "—")
                .font(.headline.monospacedDigit())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RecordHold(seconds: RecordHoldRule.seconds, onFire: openSecret)
        }
    }

    private func progress(_ ride: Ride) -> some View {
        GeometryReader { geo in
            let span = max(ride.track.finishX, 1)
            let fraction = min(1, max(0, ride.bike.x / span))
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.25))
                Circle()
                    .fill(.white)
                    .frame(width: 10, height: 10)
                    .offset(x: (geo.size.width - 10) * fraction)
            }
        }
        .frame(height: 10)
    }

    private var controlsBar: some View {
        HStack(spacing: 8) {
            hold("Назад") { controls.leanBack = $0 }
            hold("Вперёд") { controls.leanForward = $0 }
            Spacer(minLength: 12)
            hold("Тормоз") { controls.brake = $0 }
            hold("Газ") { controls.throttle = $0 }
        }
    }

    private func hold(_ title: String, set: @escaping (Bool) -> Void) -> some View {
        HoldPad(title: title, set: set)
            .frame(maxWidth: .infinity)
            .frame(height: 72)
    }

    private func result(_ ride: Ride) -> some View {
        VStack(spacing: 8) {
            Text(ride.bike.finished ? "Финиш" : "Падение")
                .font(.title.bold())
            Text(Self.format(ride.bike.time))
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .monospacedDigit()
            Button("Ещё раз") { restart() }
                .buttonStyle(.borderedProminent)
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
    }

    private func chip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .tint(on ? Color.accentColor : Color.secondary)
    }

    private func leagueTitle(_ league: Int) -> String {
        switch league {
        case 0: "Лига 1"
        case 1: "Лига 2"
        default: "Лига 3"
        }
    }

    private var menuBest: Double? {
        nil
    }

    private func startLeague(_ track: LeagueTrack) {
        guard store.allows(track.vehicle) else { return }
        let published = TrackGenerator.publish(seed: track.seed, lesson: track.lesson, vehicle: track.vehicle, world: .earth)
        begin(
            published: published,
            title: track.name,
            seed: track.seed,
            trackID: track.id,
            leagueID: track.id,
            world: .earth,
            vehicle: track.vehicle
        )
    }

    private func startGenerated() {
        guard store.allows(vehicle) else { return }
        roll &+= 1
        let seed = roll &* 0x9E37_79B9_7F4A_7C15 &+ 1
        let published = TrackGenerator.publish(seed: seed, lesson: .mixed, vehicle: vehicle, world: world)
        begin(
            published: published,
            title: "\(world.title) · \(vehicle.title)",
            seed: seed,
            trackID: "gen",
            leagueID: nil,
            world: world,
            vehicle: vehicle
        )
    }

    private func begin(
        published: PublishedTrack,
        title: String,
        seed: UInt64,
        trackID: String,
        leagueID: String?,
        world: WorldKind,
        vehicle: VehicleKind
    ) {
        releaseControls()
        paused = false
        notedFinish = false
        ride = Ride(
            bike: TrialBike.spawned(vehicle: vehicle, world: world, track: published.track),
            track: published.track,
            trace: published.trace,
            title: title,
            seed: seed,
            trackID: trackID,
            leagueID: leagueID,
            world: world,
            vehicle: vehicle
        )
    }

    private func restart() {
        guard let ride else { return }
        releaseControls()
        paused = false
        notedFinish = false
        var next = ride
        next.bike = TrialBike.spawned(vehicle: ride.vehicle, world: ride.world, track: ride.track)
        self.ride = next
    }

    private func releaseControls() {
        controls.throttle = false
        controls.brake = false
        controls.leanBack = false
        controls.leanForward = false
    }

    private func openSecret() {
        let now = Date()
        guard now.timeIntervalSince(lastSecretAttempt) > 1 else { return }
        lastSecretAttempt = now
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        router.enterSecret()
    }

    private func loop() async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 16_000_000)
            tick()
        }
    }

    private func tick() {
        guard var ride else { return }
        let secret = router.screen != .game
        guard RideClock.advances(secretOpen: secret, paused: paused), scenePhase == .active else { return }
        let lean = (controls.leanForward ? 1.0 : 0) + (controls.leanBack ? -1.0 : 0)
        let before = ride.bike
        ride.bike.stepFrame(
            input: TrialInput(throttle: controls.throttle ? 1 : 0, brake: controls.brake ? 1 : 0, lean: lean),
            track: ride.track,
            ultras: store.ultras
        )
        if !before.crashed, ride.bike.crashed {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        if !before.finished, ride.bike.finished, !notedFinish {
            notedFinish = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            store.noteFinish(
                time: ride.bike.time,
                vehicle: ride.vehicle,
                world: ride.world,
                seed: ride.seed,
                trackID: ride.trackID,
                leagueID: ride.leagueID
            )
        }
        if before.rearPen <= 0, ride.bike.rearPen > 0, ride.bike.vy < -1 {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        self.ride = ride
    }

    private static func format(_ time: Double) -> String {
        String(format: "%.2f", time)
    }
}

private struct Ride {
    var bike: TrialBike
    var track: Track
    var trace: [TrackPoint]
    var title: String
    var seed: UInt64
    var trackID: String
    var leagueID: String?
    var world: WorldKind
    var vehicle: VehicleKind
}

/// The ride reads these flags directly, so a redraw cannot drop the press.
@MainActor
final class RideControls {
    var throttle = false
    var brake = false
    var leanBack = false
    var leanForward = false
}

/// A finger-down control. SwiftUI redraws the ride every frame and swallows raw touches, so the press lives in a gesture the same way the record tile does.
private struct HoldPad: UIViewRepresentable {
    var title: String
    var set: (Bool) -> Void

    func makeUIView(context: Context) -> HoldView {
        let view = HoldView()
        view.setTitle(title)
        view.onChange = set
        return view
    }

    func updateUIView(_ view: HoldView, context: Context) {
        view.setTitle(title)
        view.onChange = set
        if view.isPressed {
            set(true)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: HoldView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 72, height: 72)
    }
}

private final class HoldView: UIView, UIGestureRecognizerDelegate {
    var onChange: (Bool) -> Void = { _ in }
    private(set) var isPressed = false
    private let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private let titleLabel = UILabel()
    private let pump = Pump()
    private var link: CADisplayLink?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = true
        isMultipleTouchEnabled = false
        clipsToBounds = true
        layer.cornerRadius = 16
        blur.isUserInteractionEnabled = false
        blur.clipsToBounds = true
        blur.layer.cornerRadius = 16
        addSubview(blur)
        titleLabel.isUserInteractionEnabled = false
        titleLabel.textAlignment = .center
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.7
        addSubview(titleLabel)
        let press = HoldRecognizer(target: self, action: #selector(press(_:)))
        press.delegate = self
        press.cancelsTouchesInView = true
        press.delaysTouchesBegan = false
        press.delaysTouchesEnded = false
        addGestureRecognizer(press)
        pump.view = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setTitle(_ title: String) {
        titleLabel.text = title
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        blur.frame = bounds
        titleLabel.frame = bounds.insetBy(dx: 4, dy: 4)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            link?.invalidate()
            link = nil
            isPressed = false
            onChange(false)
        } else if link == nil {
            let link = CADisplayLink(target: pump, selector: #selector(Pump.fire))
            link.add(to: .main, forMode: .common)
            self.link = link
        }
    }

    @objc private func press(_ gesture: HoldRecognizer) {
        switch gesture.state {
        case .began, .changed:
            isPressed = true
        default:
            isPressed = false
        }
        onChange(isPressed)
    }

    fileprivate func repeatPress() {
        onChange(isPressed)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        false
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }
}

@MainActor
private final class Pump: NSObject {
    weak var view: HoldView?
    @objc func fire() { view?.repeatPress() }
}

private final class HoldRecognizer: UIGestureRecognizer {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        state = .began
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)
        if state == .possible { state = .began }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesEnded(touches, with: event)
        if state == .began || state == .changed { state = .ended }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        if state == .began || state == .changed { state = .cancelled }
    }

    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { true }
}

private struct RecordHold: UIViewRepresentable {
    var seconds: TimeInterval
    var onFire: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFire: onFire)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isOpaque = false
        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.fire(_:)))
        press.minimumPressDuration = seconds
        press.allowableMovement = 220
        view.addGestureRecognizer(press)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onFire = onFire
    }

    @MainActor
    final class Coordinator: NSObject {
        var onFire: () -> Void
        init(onFire: @escaping () -> Void) { self.onFire = onFire }
        @objc func fire(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began else { return }
            onFire()
        }
    }
}
