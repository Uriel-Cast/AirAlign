import Foundation
import Observation
import Testing
@testable import AirAlign

/// A motion source whose every reading is written by the test.
@MainActor
@Observable
final class OnboardingScriptedSource: DemoMotionSource {
    var isSupported = true
    var authorization = MotionAuthorization.authorized
    var connectedDeviceName: String? = "AirPods Pro"
    private(set) var isRunning = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    /// What a permission request answers.
    var promptAnswer = MotionAuthorization.authorized
    private(set) var promptCount = 0
    var demoTilt = 0.0
    var currentTime: TimeInterval = 1_000

    @ObservationIgnored private let broadcaster = EventBroadcaster<MotionEvent>()

    func requestAuthorization() async -> MotionAuthorization {
        if authorization == .notDetermined {
            promptCount += 1
            authorization = promptAnswer
        }
        return authorization
    }

    func start() {
        startCount += 1
        isRunning = true
    }

    func stop() {
        stopCount += 1
        isRunning = false
    }

    func events() -> AsyncStream<MotionEvent> { broadcaster.stream() }

    func send(_ event: MotionEvent) { broadcaster.send(event) }
}

/// Every service in memory, with the real calibrator and engine.
@MainActor
struct OnboardingHarness {
    static let step: TimeInterval = 0.04

    let source = OnboardingScriptedSource()
    let haptics = PreviewHapticsPlayer()
    let alerts = PreviewAlertPlayer()
    let notifier = PreviewNotifier()
    let store: any SessionStore
    let settingsStore: PreviewSettingsStore
    let services: AppServices

    init(store: (any SessionStore)? = nil, settings: AppSettings = AppSettings()) {
        let store = store ?? PreviewSessionStore(sessions: [], calibration: nil)
        self.store = store
        settingsStore = PreviewSettingsStore(settings: settings)
        let suite = "AirAlign.tests.onboarding.\(UUID().uuidString)"
        let source = source
        services = AppServices(
            motion: source,
            makeDemoMotion: { source },
            makeEngine: { SessionPostureEngine(configuration: $0) },
            calibrator: MedianCalibrator(),
            alertPlayer: alerts,
            haptics: haptics,
            notifier: notifier,
            store: store,
            settingsStore: settingsStore,
            language: LanguageStore(defaults: UserDefaults(suiteName: suite) ?? .standard)
        )
    }

    /// Feeds `seconds` of samples at 25 Hz and moves the source's clock with them.
    func feed(_ model: OnboardingModel, pitch: Double, seconds: TimeInterval) {
        for _ in 0..<Int((seconds / Self.step).rounded()) {
            source.currentTime += Self.step
            model.handle(.sample(MotionSample(timestamp: source.currentTime, pitch: pitch)))
        }
    }

    /// From the welcome screen to the line, sitting at -5 and slumping to -27.
    func calibrate(_ model: OnboardingModel) {
        model.showConnect()
        feed(model, pitch: -5, seconds: 0.2)
        model.startCalibration()
        feed(model, pitch: -5, seconds: 6.5)
        feed(model, pitch: -27, seconds: 6.5)
    }
}
