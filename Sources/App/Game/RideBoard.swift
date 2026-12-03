import SwiftUI
import UIKit
import PuzzleBoxCore

/// The ride the buttons drive. The finger lives on the buttons, not in a flag a redraw can clear.
@MainActor
final class RideEngine {
    var bike: TrialBike
    let track: Track
    var ultras: UltraSet
    var paused = false
    var allow = true

    init(bike: TrialBike, track: Track, ultras: UltraSet) {
        self.bike = bike
        self.track = track
        self.ultras = ultras
    }
}

/// Four plain buttons and the clock that steps the bike. Nothing in the loop moves the buttons.
struct RideBoard: UIViewControllerRepresentable {
    var engine: RideEngine
    var allow: Bool
    var paused: Bool
    var ultras: UltraSet
    var onFrame: (TrialBike) -> Void

    func makeUIViewController(context: Context) -> RideBoardController {
        let controller = RideBoardController()
        controller.attach(engine: engine, allow: allow, paused: paused, ultras: ultras, onFrame: onFrame)
        return controller
    }

    func updateUIViewController(_ controller: RideBoardController, context: Context) {
        controller.attach(engine: engine, allow: allow, paused: paused, ultras: ultras, onFrame: onFrame)
    }

    static func dismantleUIViewController(_ controller: RideBoardController, coordinator: ()) {
        controller.stop()
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiViewController: RideBoardController,
        context: Context
    ) -> CGSize? {
        CGSize(width: proposal.width ?? 320, height: 76)
    }
}

@MainActor
final class RideBoardController: UIViewController {
    private let back = HeldButton(title: "Назад")
    private let forward = HeldButton(title: "Вперёд")
    private let brake = HeldButton(title: "Тормоз")
    private let gas = HeldButton(title: "Газ")
    private let pump = BoardPump()
    private var link: CADisplayLink?
    private var engine: RideEngine?
    private var onFrame: ((TrialBike) -> Void)?
    private var stepping = false
    private var lastTick: CFTimeInterval = 0
    private var bank: CFTimeInterval = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true
        pump.board = self
        for button in [back, forward, brake, gas] {
            button.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(button)
            button.topAnchor.constraint(equalTo: view.topAnchor).isActive = true
            button.bottomAnchor.constraint(equalTo: view.bottomAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            back.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            forward.leadingAnchor.constraint(equalTo: back.trailingAnchor, constant: 8),
            forward.widthAnchor.constraint(equalTo: back.widthAnchor),
            brake.leadingAnchor.constraint(equalTo: forward.trailingAnchor, constant: 12),
            brake.widthAnchor.constraint(equalTo: back.widthAnchor),
            gas.leadingAnchor.constraint(equalTo: brake.trailingAnchor, constant: 8),
            gas.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            gas.widthAnchor.constraint(equalTo: back.widthAnchor)
        ])
    }

    func attach(
        engine: RideEngine,
        allow: Bool,
        paused: Bool,
        ultras: UltraSet,
        onFrame: @escaping (TrialBike) -> Void
    ) {
        engine.allow = allow
        engine.paused = paused
        engine.ultras = ultras
        self.engine = engine
        self.onFrame = onFrame
        view.isUserInteractionEnabled = true
        view.isMultipleTouchEnabled = true
        start()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        start()
    }

    func stop() {
        link?.invalidate()
        link = nil
        lastTick = 0
        bank = 0
    }

    private func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: pump, selector: #selector(BoardPump.fire))
        link.preferredFramesPerSecond = 60
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    fileprivate func pulse() {
        guard !stepping, let engine else { return }
        guard engine.allow, !engine.paused else {
            lastTick = 0
            bank = 0
            return
        }
        let now = CACurrentMediaTime()
        if lastTick == 0 {
            lastTick = now
            return
        }
        bank += now - lastTick
        lastTick = now
        if bank > 0.25 { bank = 1.0 / 60.0 }
        var steps = 0
        while bank >= 1.0 / 60.0, steps < 3 {
            bank -= 1.0 / 60.0
            steps += 1
            stepOnce(engine)
        }
    }

    private func stepOnce(_ engine: RideEngine) {
        stepping = true
        defer { stepping = false }
        var bike = engine.bike
        let lean = (forward.pressed ? 1.0 : 0) + (back.pressed ? -1.0 : 0)
        bike.stepFrame(
            input: TrialInput(
                throttle: gas.pressed ? 1 : 0,
                brake: brake.pressed ? 1 : 0,
                lean: lean
            ),
            track: engine.track,
            ultras: engine.ultras
        )
        engine.bike = bike
        onFrame?(bike)
    }
}

@MainActor
private final class BoardPump: NSObject {
    weak var board: RideBoardController?
    @objc func fire() { board?.pulse() }
}

private final class HeldButton: UIButton {
    private var fingerDown = false
    var pressed: Bool { fingerDown || isTracking }

    init(title: String) {
        super.init(frame: .zero)
        setTitle(title, for: .normal)
        titleLabel?.font = .systemFont(ofSize: 17, weight: .bold)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.55
        titleLabel?.numberOfLines = 1
        setTitleColor(.black, for: .normal)
        backgroundColor = Self.resting
        layer.cornerRadius = 16
        clipsToBounds = true
        isExclusiveTouch = false
        isMultipleTouchEnabled = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        _ = super.beginTracking(touch, with: event)
        mark(true)
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        _ = super.continueTracking(touch, with: event)
        mark(true)
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        super.endTracking(touch, with: event)
        mark(false)
    }

    override func cancelTracking(with event: UIEvent?) {
        super.cancelTracking(with: event)
        mark(false)
    }

    private func mark(_ pressed: Bool) {
        fingerDown = pressed
        backgroundColor = pressed ? .systemYellow : Self.resting
    }

    private static let resting = UIColor.white.withAlphaComponent(0.94)
}
