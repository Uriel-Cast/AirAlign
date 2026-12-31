// A controller wired to scripted motion, recording outputs, the real engine and
// an in-memory store. Time only moves when a test says so.

import Foundation
import Observation
import Testing
@testable import AirAlign

@Observable
final class ScriptedMotionSource: MotionSource {
    var isSupported = true
    var authorization = MotionAuthorization.authorized
    var connectedDeviceName: String? = "AirPods Pro"
    private(set) var isRunning = false
    var currentTime: TimeInterval = SessionHarness.origin

    @ObservationIgnored private let broadcaster = EventBroadcaster<MotionEvent>()

    func requestAuthorization() async -> MotionAuthorization {
        authorization = .authorized
        return authorization
    }

    func start() { isRunning = true }
    func stop() { isRunning = false }
    func events() -> AsyncStream<MotionEvent> { broadcaster.stream() }
    func send(_ event: MotionEvent) { broadcaster.send(event) }
}

final class SessionHarness {
    static let origin: TimeInterval = 9_000
    /// Friday 2026-01-09, noon.
    static let startDate = Date(timeIntervalSince1970: 1_767_960_000)
    private static let step: TimeInterval = 0.04

    let motion = ScriptedMotionSource()
    let alerts = PreviewAlertPlayer()
    let haptics = PreviewHapticsPlayer()
    let notifier: PreviewNotifier
    let store: SwiftDataSessionStore
    let settingsStore: PreviewSettingsStore
    let services: AppServices
    private(set) var controller: SessionController!
    private(set) var keepsAwake: [Bool] = []
    /// Wall time the sensor clock did not see, as when the phone sleeps.
    private var slept: TimeInterval = 0
    private var lastTick = SessionHarness.origin

    var now: Date {
        Self.startDate.addingTimeInterval(motion.currentTime - Self.origin + slept)
    }

    init(
        settings: AppSettings = AppSettings(hasCompletedOnboarding: true),
        permission: NotificationPermission = .authorized,
        store: SwiftDataSessionStore? = nil
    ) throws {
        notifier = PreviewNotifier(permission: permission)
        self.store = try store ?? SwiftDataSessionStore.inMemory()
        settingsStore = PreviewSettingsStore(settings: settings)

        let suite = "SessionTests.\(UUID().uuidString)"
        let language = LanguageStore(defaults: UserDefaults(suiteName: suite)!, preferredLanguages: ["en"])
        language.language = .en

        services = AppServices(
            motion: motion,
            makeDemoMotion: { PreviewMotionSource() },
            makeEngine: { SessionPostureEngine(configuration: $0) },
            calibrator: MedianCalibrator(),
            alertPlayer: alerts,
            haptics: haptics,
            notifier: notifier,
            store: self.store,
            settingsStore: settingsStore,
            language: language
        )
        controller = SessionController(
            services: services,
            now: { [unowned self] in now },
            tickInterval: nil,
            setKeepAwake: { [unowned self] in keepsAwake.append($0) }
        )
    }

    /// A session that is centered and measuring.
    static func measuring(settings: AppSettings = AppSettings(hasCompletedOnboarding: true)) async throws -> SessionHarness {
        let harness = try SessionHarness(settings: settings)
        let didStart = await harness.controller.start()
        #expect(didStart)
        harness.hold(0, for: 2.2)
        #expect(harness.controller.snapshot.phase == .inRange)
        return harness
    }

    /// Holds the head at `tilt` degrees, at 25 Hz with a tick per second.
    func hold(_ tilt: Double, for seconds: TimeInterval) {
        let begin = motion.currentTime
        for index in 1...max(1, Int((seconds / Self.step).rounded())) {
            motion.currentTime = begin + Double(index) * Self.step
            // Negative pitch is head down until a calibration says otherwise.
            controller.receive(.sample(MotionSample(timestamp: motion.currentTime, pitch: -tilt)))
            if motion.currentTime - lastTick >= 1 {
                lastTick = motion.currentTime
                controller.tick()
            }
        }
    }

    /// Time passes without samples.
    func wait(_ seconds: TimeInterval) {
        for _ in 0..<Int(seconds) {
            motion.currentTime += 1
            controller.tick()
        }
    }

    /// The phone sleeps: the wall clock moves and the sensor clock does not.
    func sleep(_ seconds: TimeInterval) {
        slept += seconds
    }

    func savedSessions() async throws -> [SessionSummary] {
        await controller.waitForPersistence()
        return try await store.sessionSummaries()
    }

    /// Waits for work that arrives through a stream or an observation.
    func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<200 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return condition()
    }
}
