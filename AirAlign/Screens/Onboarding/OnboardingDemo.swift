// "Try without AirPods": a slider drives a real engine. Nothing is saved.

import Foundation
import Observation

@MainActor
@Observable
final class OnboardingDemo {
    /// The shortest wait, so the alert is worth waiting for.
    static let waitSeconds = PostureRules.waitRange.lowerBound
    static let tiltRange = 0.0...30.0

    private(set) var snapshot: EngineSnapshot
    /// Degrees of forward tilt set with the slider.
    var tilt = 0.0 {
        didSet { source.demoTilt = tilt }
    }

    @ObservationIgnored private let services: AppServices
    @ObservationIgnored private let source: any DemoMotionSource
    @ObservationIgnored private var engine: any PostureEngine

    init(services: AppServices) {
        self.services = services
        source = services.makeDemoMotion()
        var configuration = EngineConfiguration(calibration: .fallback, settings: services.settings)
        configuration.waitSeconds = Self.waitSeconds
        // Quiet hours would make the demo silent for no visible reason.
        configuration.quietHours = QuietHours()
        engine = services.makeEngine(configuration)
        snapshot = engine.snapshot
    }

    var currentTime: TimeInterval { source.currentTime }

    /// Runs until the task is cancelled.
    func run() async {
        let events = source.events()
        start()
        for await event in events {
            handle(event)
        }
    }

    func start() {
        source.demoTilt = tilt
        source.start()
        apply(.start(at: source.currentTime, date: Date()))
    }

    func handle(_ event: MotionEvent) {
        guard case .sample(let sample) = event else { return }
        apply(.sample(sample))
    }

    func tick() {
        apply(.tick(at: source.currentTime))
    }

    func stop() {
        source.stop()
        services.alertPlayer.stop()
    }

    /// Posture notifications, records and offers are dropped on purpose.
    private func apply(_ input: EngineInput) {
        for effect in engine.handle(input) {
            switch effect {
            case .playAlert:
                let settings = services.settings
                services.alertPlayer.play(
                    rhythm: settings.rhythm,
                    sound: settings.soundOn ? settings.sound : nil,
                    vibrate: settings.vibrationOn
                )
            case .returnedToRange:
                services.haptics.returnedToRange()
            case .askPostureConfirmation:
                apply(.confirmPosture(accepted: false, at: source.currentTime))
            case .phaseChanged, .postNotification, .offerPause, .offerRecalibration, .recordChanged, .ended:
                break
            }
        }
        snapshot = engine.snapshot
    }
}
