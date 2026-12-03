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
                RideTouchPad(
                    controls: controls,
                    active: !showSettings && router.screen == .game
                )
                .frame(maxWidth: .infinity)
                .frame(height: 72)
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

    /// A finger that is still on a button counts as pressed again on the next frame.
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

/// Gas, brake, and lean sit on the window, not inside the ride view.
/// The ride redraws every frame and was cancelling the press before the bike could read it.
private struct RideTouchPad: UIViewRepresentable {
    var controls: RideControls
    var active: Bool

    func makeUIView(context: Context) -> RideTouchSlot {
        RideTouchSlot()
    }

    func updateUIView(_ slot: RideTouchSlot, context: Context) {
        slot.render(controls: controls, active: active)
    }

    static func dismantleUIView(_ uiView: RideTouchSlot, coordinator: ()) {
        uiView.removePad()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: RideTouchSlot, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 320, height: 72)
    }
}

private final class RideTouchSlot: UIView {
    var controls: RideControls?
    var active = false
    private var pad: RideTouchPadView?
    private let pump = TouchPump()
    private var link: CADisplayLink?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        pump.slot = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func render(controls: RideControls, active: Bool) {
        self.controls = controls
        self.active = active
        guard active else {
            removePad()
            release()
            return
        }
        guard window != nil else { return }
        install()
        startLink()
        follow()
    }

    func removePad() {
        link?.invalidate()
        link = nil
        pad?.removeFromSuperview()
        pad = nil
    }

    /// SwiftUI can stop updating this slot while the ride keeps drawing.
    /// The link keeps the buttons above the game and copies the finger into the ride.
    fileprivate func follow() {
        guard active, window != nil else { return }
        install()
        layoutPad()
        push()
    }

    private func startLink() {
        guard link == nil else { return }
        let link = CADisplayLink(target: pump, selector: #selector(TouchPump.fire))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            removePad()
            release()
        } else if active {
            install()
            startLink()
            follow()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard active, window != nil else { return }
        install()
        startLink()
        follow()
    }

    private func install() {
        guard let window, pad == nil else { return }
        let pad = RideTouchPadView()
        pad.connect { [weak self] in self?.push() }
        window.addSubview(pad)
        self.pad = pad
    }

    private func layoutPad() {
        guard let window, let pad else { return }
        let frame = targetFrame(in: window)
        guard frame.width > 1, frame.height > 1 else { return }
        pad.isHidden = false
        pad.isUserInteractionEnabled = true
        if abs(pad.frame.minX - frame.minX) > 0.5
            || abs(pad.frame.minY - frame.minY) > 0.5
            || abs(pad.frame.width - frame.width) > 0.5
            || abs(pad.frame.height - frame.height) > 0.5 {
            pad.frame = frame
        }
        pad.isUserInteractionEnabled = true
        if !pad.busy, window.subviews.last !== pad {
            window.bringSubviewToFront(pad)
        }
    }

    /// Keeps the four buttons on the bottom band even before SwiftUI has given the slot a size.
    private func targetFrame(in window: UIWindow) -> CGRect {
        var frame = convert(bounds, to: window)
        if frame.width < 2 || frame.height < 2 {
            let safe = window.safeAreaInsets
            frame = CGRect(
                x: 12,
                y: window.bounds.height - safe.bottom - 84,
                width: max(44, window.bounds.width - 24),
                height: 72
            )
        }
        if frame.height > 90 {
            frame = CGRect(x: frame.minX, y: frame.maxY - 72, width: frame.width, height: 72)
        }
        return frame
    }

    private func push() {
        guard active, let controls, let pad else { return }
        pad.read(into: controls)
    }

    private func release() {
        controls?.throttle = false
        controls?.brake = false
        controls?.leanBack = false
        controls?.leanForward = false
    }

    deinit {
        link?.invalidate()
    }
}

@MainActor
private final class TouchPump: NSObject {
    weak var slot: RideTouchSlot?
    @objc func fire() { slot?.follow() }
}

private final class RideTouchPadView: UIView {
    private let back = FingerButton(title: "Назад")
    private let forward = FingerButton(title: "Вперёд")
    private let brake = FingerButton(title: "Тормоз")
    private let gas = FingerButton(title: "Газ")

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        for button in [back, forward, brake, gas] {
            addSubview(button)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func connect(_ sync: @escaping () -> Void) {
        for button in [back, forward, brake, gas] {
            button.onChange = sync
        }
    }

    var busy: Bool {
        [back, forward, brake, gas].contains { $0.busy }
    }

    func read(into controls: RideControls) {
        controls.leanBack = back.down()
        controls.leanForward = forward.down()
        controls.brake = brake.down()
        controls.throttle = gas.down()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let gap: CGFloat = 8
        let middle: CGFloat = 12
        let width = max(44, (bounds.width - gap * 2 - middle) / 4)
        let height = bounds.height
        back.frame = CGRect(x: 0, y: 0, width: width, height: height)
        forward.frame = CGRect(x: width + gap, y: 0, width: width, height: height)
        let brakeX = bounds.width - width * 2 - gap
        brake.frame = CGRect(x: brakeX, y: 0, width: width, height: height)
        gas.frame = CGRect(x: brakeX + width + gap, y: 0, width: width, height: height)
    }
}

private final class FingerButton: UIButton, UIGestureRecognizerDelegate {
    var onChange: () -> Void = {}
    private let press = UILongPressGestureRecognizer()

    init(title: String) {
        super.init(frame: .zero)
        setTitle(title, for: .normal)
        titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.6
        setTitleColor(.label, for: .normal)
        backgroundColor = UIColor.white.withAlphaComponent(0.92)
        layer.cornerRadius = 16
        clipsToBounds = true
        isExclusiveTouch = false
        press.minimumPressDuration = 0.01
        press.allowableMovement = 10_000
        press.cancelsTouchesInView = false
        press.delaysTouchesBegan = false
        press.delaysTouchesEnded = false
        press.delegate = self
        press.addTarget(self, action: #selector(changed))
        addGestureRecognizer(press)
        addTarget(self, action: #selector(changed), for: [
            .touchDown, .touchDragInside, .touchDragOutside,
            .touchUpInside, .touchUpOutside, .touchCancel
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func changed() {
        onChange()
    }

    var busy: Bool {
        isTracking || press.state == .began || press.state == .changed
    }

    func down() -> Bool {
        let on = busy
        backgroundColor = on ? .systemYellow : UIColor.white.withAlphaComponent(0.92)
        setTitleColor(on ? .black : .label, for: .normal)
        return on
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }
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
