// Connects the sensor, the engine, the outputs, the store and the app lifecycle
// for the running session. One per `AppServices`, read it as `services.session`.

import Foundation
import Observation
import OSLog
import SwiftUI
import UIKit

/// The app runs in mode B (DESIGN section 8): motion is not expected in the
/// background, so leaving the screen pauses the session.
@MainActor
@Observable
final class SessionController {
    /// Something the engine proposes and the user has not answered.
    nonisolated enum Offer: String, Sendable, Equatable {
        case pause
        case recalibration
    }

    /// A session that just ended and was saved, waiting for its summary.
    nonisolated struct FinishedSession: Identifiable, Sendable, Equatable {
        let id: UUID
    }

    /// The running session's current moment; `ready` when there is no session.
    private(set) var snapshot = EngineSnapshot()
    /// The running session as last saved.
    private(set) var record: SessionRecord?
    /// What the latest alert really used. Empty when nothing reached the user.
    private(set) var alertChannels: AlertChannels = []
    private(set) var offer: Offer?
    private(set) var isFalseAlarmNoted = false
    private(set) var todayTotals = DayTotals()
    /// The last session had some measured time, but under the minimum.
    private(set) var wasTooShort = false
    var finishedSession: FinishedSession?

    var isSessionActive: Bool { snapshot.phase.isSessionActive }

    @ObservationIgnored private let services: AppServices
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let tickInterval: Duration?
    @ObservationIgnored private let setKeepAwake: (Bool) -> Void

    @ObservationIgnored private var engine: (any PostureEngine)?
    @ObservationIgnored private var calibration: CalibrationRecord?
    @ObservationIgnored private var configuration: EngineConfiguration?
    /// Causes of pause that are true right now, with or without a session.
    @ObservationIgnored private var causes: Set<PauseReason> = []
    /// The system's own interruption, apart from the one calibration adds.
    @ObservationIgnored private var isInterrupted = false
    @ObservationIgnored private var isInBackground = false
    @ObservationIgnored private var isStarting = false
    @ObservationIgnored private var notificationPermission = NotificationPermission.notDetermined
    /// Store writes, in order. Starts by closing what a dead app left open.
    @ObservationIgnored private var persistence: Task<Void, Never>?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var listeners: [Task<Void, Never>] = []

    private static let log = Logger(subsystem: "AirAlign", category: "session")

    /// - Parameters:
    ///   - tickInterval: `nil` leaves ticking to the caller, as tests do.
    ///   - setKeepAwake: keeps the screen from turning off.
    init(
        services: AppServices,
        now: @escaping () -> Date = { Date() },
        tickInterval: Duration? = .seconds(1),
        setKeepAwake: ((Bool) -> Void)? = nil
    ) {
        self.services = services
        self.now = now
        self.tickInterval = tickInterval
        self.setKeepAwake = setKeepAwake ?? { UIApplication.shared.isIdleTimerDisabled = $0 }
        persist { [store = services.store] in
            try await store.closeOrphanedSessions()
        }
        listen()
        adoptPreviewScenario()
    }

    deinit {
        ticker?.cancel()
        for listener in listeners { listener.cancel() }
    }

    // MARK: - Actions

    /// Starts a session when there are headphones and permission.
    @discardableResult
    func start() async -> Bool {
        guard !isStarting, !isSessionActive, canStart else { return false }
        isStarting = true
        defer { isStarting = false }

        await persistence?.value
        calibration = await latestCalibration()
        notificationPermission = await services.notifier.authorization()
        guard !isSessionActive, canStart else { return false }

        let configuration = makeConfiguration()
        self.configuration = configuration
        engine = services.makeEngine(configuration)
        record = nil
        alertChannels = []
        offer = nil
        isFalseAlarmNoted = false
        wasTooShort = false
        // Connected right now, whatever an earlier event said.
        causes.remove(.airPodsRemoved)

        services.motion.start()
        send(.start(at: services.motion.currentTime, date: now()))
        for cause in PauseReason.allCases where causes.contains(cause) {
            send(.beginPause(cause, at: services.motion.currentTime))
        }
        setKeepAwake(true)
        startTicking()
        return true
    }

    func end() {
        guard isSessionActive else { return }
        send(.end(at: services.motion.currentTime))
    }

    func snooze(_ duration: SnoozeDuration) {
        guard isSessionActive else { return }
        services.alertPlayer.stop()
        offer = nil
        alertChannels = []
        send(.snooze(duration, at: services.motion.currentTime))
    }

    func cancelSnooze() {
        send(.cancelSnooze(at: services.motion.currentTime))
    }

    func reportFalseAlarm() {
        guard snapshot.phase == .alerted else { return }
        services.alertPlayer.stop()
        alertChannels = []
        isFalseAlarmNoted = true
        send(.falseAlarm(at: services.motion.currentTime))
    }

    /// Answers "are you sitting the way you want to sit?".
    func confirmPosture(accepted: Bool) {
        send(.confirmPosture(accepted: accepted, at: services.motion.currentTime))
    }

    func dismissOffer() {
        offer = nil
    }

    func requestMotionAccess() async {
        _ = await services.motion.requestAuthorization()
        searchForHeadphones()
    }

    // MARK: - Inputs

    func receive(_ event: MotionEvent) {
        switch event {
        case .sample(let sample):
            if isSessionActive { send(.sample(sample)) }
        case .connected:
            setCause(.airPodsRemoved, false)
        case .disconnected:
            setCause(.airPodsRemoved, true)
        case .walking(let isWalking):
            setCause(.walking, isWalking)
        case .call(let isInCall):
            setCause(.call, isInCall)
        case .interruption(let began):
            isInterrupted = began
            setCause(.interruption, began || services.isCalibrating)
        case .authorizationChanged:
            searchForHeadphones()
        }
    }

    func receive(_ action: NotifierAction) {
        switch action {
        case .snoozeRequested:
            guard isSessionActive else { return }
            // Tapped from outside the app: the clock first, so the snooze counts from now.
            if isInBackground { syncClock() }
            snooze(PostureRules.notificationSnooze)
        }
    }

    /// About once a second while a session runs.
    func tick() {
        guard isSessionActive else { return }
        // A screen that captured samples may have stopped the shared source.
        if !isInBackground, !services.motion.isRunning {
            services.motion.start()
        }
        send(.tick(at: services.motion.currentTime))
    }

    func sceneChanged(to phase: ScenePhase) async {
        switch phase {
        case .background:
            enterBackground()
        case .active:
            returnToForeground()
            notificationPermission = await services.notifier.authorization()
            searchForHeadphones()
            await refreshToday()
        case .inactive:
            break
        @unknown default:
            break
        }
    }

    /// The home screen appeared.
    func screenAppeared() async {
        searchForHeadphones()
        notificationPermission = await services.notifier.authorization()
        await refreshToday()
    }

    /// Settings changed: the running session takes the new line, wait and quiet hours.
    func settingsChanged() {
        guard isSessionActive else { return }
        let updated = makeConfiguration()
        guard updated != configuration else { return }
        configuration = updated
        send(.updateConfiguration(updated, at: services.motion.currentTime))
    }

    /// `services.isCalibrating` changed. The slump of a capture is not measured.
    func calibrationChanged() async {
        if services.isCalibrating {
            setCause(.interruption, true)
            return
        }
        if isSessionActive { await reloadCalibration() }
        guard !services.isCalibrating else { return }
        setCause(.interruption, isInterrupted)
        if isSessionActive, !isInBackground { services.motion.start() }
    }

    func reloadCalibration() async {
        await persistence?.value
        calibration = await latestCalibration()
        settingsChanged()
    }

    func refreshToday() async {
        await persistence?.value
        do {
            todayTotals = try await services.store.dayTotals(on: now())
        } catch {
            Self.log.error("Could not read today's totals: \(error)")
        }
    }

    /// Returns when every write asked for so far is done.
    func waitForPersistence() async {
        await persistence?.value
    }

    #if DEBUG
    /// For screenshots of states that take minutes to reach.
    func showOffer(_ offer: Offer) {
        self.offer = offer
    }
    #endif

    // MARK: - Engine

    private func send(_ input: EngineInput) {
        guard engine != nil else { return }
        let effects = engine?.handle(input) ?? []
        if let current = engine?.snapshot { snapshot = current }
        for effect in effects {
            apply(effect)
        }
    }

    private func apply(_ effect: EngineEffect) {
        switch effect {
        case .phaseChanged(_, let next):
            if next == .inRange, offer == .pause { offer = nil }
        case .playAlert(let alert):
            play(alert)
        case .postNotification:
            guard services.settings.notificationOn, notificationPermission == .authorized else { return }
            services.notifier.postPostureReminder()
            alertChannels.insert(.notification)
        case .returnedToRange:
            alertChannels = []
            services.haptics.returnedToRange()
        case .askPostureConfirmation:
            // The snapshot carries the question.
            break
        case .offerPause:
            if offer == nil { offer = .pause }
        case .offerRecalibration:
            offer = .recalibration
        case .recordChanged:
            guard let current = engine?.record else { return }
            record = current
            persist { [store = services.store] in
                try await store.save(current)
            }
        case .ended(let final, let discard):
            finish(final, discard: discard)
        }
    }

    private func play(_ alert: EngineAlert) {
        let settings = services.settings
        let used = services.alertPlayer.play(
            rhythm: settings.rhythm,
            sound: settings.soundOn ? settings.sound : nil,
            vibrate: settings.vibrationOn
        )
        alertChannels = alert.level == 1 ? used : alertChannels.union(used)
        isFalseAlarmNoted = false
    }

    private func finish(_ final: SessionRecord, discard: Bool) {
        ticker?.cancel()
        ticker = nil
        engine = nil
        configuration = nil
        snapshot = EngineSnapshot()
        record = nil
        alertChannels = []
        offer = nil
        isFalseAlarmNoted = false
        services.motion.stop()
        services.alertPlayer.stop()
        services.notifier.cancelAll()
        setKeepAwake(false)

        wasTooShort = discard && final.measuredSeconds > 0
        persist { [weak self, store = services.store] in
            if discard {
                try await store.deleteSession(id: final.id)
            } else {
                // Shown even if the write fails: the summary then says it is not there.
                defer { self?.finishedSession = FinishedSession(id: final.id) }
                try await store.save(final)
            }
        }
        Task { await refreshToday() }
    }

    private func setCause(_ reason: PauseReason, _ isActive: Bool) {
        guard isActive != causes.contains(reason) else { return }
        if isActive {
            causes.insert(reason)
        } else {
            causes.remove(reason)
        }
        guard isSessionActive else { return }
        let time = services.motion.currentTime
        send(isActive ? .beginPause(reason, at: time) : .endPause(reason, at: time))
    }

    private func syncClock() {
        send(.syncClock(date: now(), at: services.motion.currentTime))
    }

    // MARK: - Lifecycle

    private func enterBackground() {
        guard !isInBackground else { return }
        isInBackground = true
        setCause(.appInBackground, true)
        guard isSessionActive else { return }
        // The one notice of mode B. It vibrates, so quiet hours and the rocker silence it.
        let settings = services.settings
        if settings.notificationOn, notificationPermission == .authorized, !settings.quietHours.contains(now()) {
            services.notifier.postPausedInBackground()
        }
    }

    private func returnToForeground() {
        guard isInBackground else { return }
        isInBackground = false
        if isSessionActive {
            services.notifier.cancelAll()
            // Before anything else: a long absence ends the session here.
            syncClock()
        }
        setCause(.appInBackground, false)
        if isSessionActive {
            services.motion.start()
            setKeepAwake(true)
        }
    }

    // MARK: - Helpers

    private var canStart: Bool {
        services.motion.authorization == .authorized && services.motion.connectedDeviceName != nil
    }

    /// The system may report headphones that were already connected only once data
    /// is asked for, so the sensor runs while the home screen waits for them.
    private func searchForHeadphones() {
        guard !isSessionActive, !isInBackground,
              services.motion.authorization == .authorized,
              services.motion.connectedDeviceName == nil
        else { return }
        services.motion.start()
    }

    private func makeConfiguration() -> EngineConfiguration {
        EngineConfiguration(calibration: calibration, settings: services.settings)
    }

    private func latestCalibration() async -> CalibrationRecord? {
        do {
            return try await services.store.latestCalibration()
        } catch {
            Self.log.error("Could not read the calibration: \(error)")
            return calibration
        }
    }

    private func persist(_ write: @escaping () async throws -> Void) {
        let previous = persistence
        persistence = Task {
            await previous?.value
            do {
                try await write()
            } catch {
                Self.log.error("Store write failed: \(error)")
            }
        }
    }

    private func startTicking() {
        guard let tickInterval else { return }
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: tickInterval)
                guard !Task.isCancelled else { return }
                self?.tick()
            }
        }
    }

    private func listen() {
        // Subscribed here, not inside the tasks, so that nothing sent meanwhile is lost.
        let events = services.motion.events()
        let actions = services.notifier.actions()
        let settings = Observations { [services] in services.settings }
        let calibrating = Observations { [services] in services.isCalibrating }

        listeners = [
            Task { [weak self] in
                for await event in events { self?.receive(event) }
            },
            Task { [weak self] in
                for await action in actions { self?.receive(action) }
            },
            Task { [weak self] in
                for await _ in settings { self?.settingsChanged() }
            },
            Task { [weak self] in
                for await _ in calibrating { await self?.calibrationChanged() }
            },
        ]
    }

    /// Previews and `-screen` show a session that is already in the scenario's state.
    private func adoptPreviewScenario() {
        guard let scenario = services.previewScenario else { return }
        let preview = services.makeEngine(makeConfiguration())
        guard preview.snapshot.phase.isSessionActive else { return }
        engine = preview
        snapshot = preview.snapshot
        record = preview.record
        if scenario == .alerted { alertChannels = .sound }
    }
}
