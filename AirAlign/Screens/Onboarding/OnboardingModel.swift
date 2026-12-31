// The state of the first minute and of a recalibration: sensor, captures,
// the line, the test alert and saving.

import Foundation
import Observation

nonisolated enum OnboardingFlowKind: Sendable, Equatable {
    /// O1 to O6.
    case firstRun
    /// O3 to O5 over a calibrated app.
    case recalibration

    /// Prefix of the accessibility identifiers.
    var identifierPrefix: String {
        switch self {
        case .firstRun: "onboarding"
        case .recalibration: "recalibration"
        }
    }
}

nonisolated enum OnboardingStep: Sendable, Equatable {
    /// O1.
    case welcome
    /// O2.
    case connect
    /// O3.
    case neutral
    /// O4.
    case slump
    /// O5.
    case line
    /// O6.
    case alertTest
    /// "Try without AirPods".
    case demo
}

/// What the sensor can give right now. Only `ready` can calibrate.
nonisolated enum OnboardingSensorState: Sendable, Equatable {
    case unsupported
    case needsPermission
    case denied
    case restricted
    /// Allowed, but no head motion is arriving.
    case waiting(hasDevice: Bool)
    case ready
}

@MainActor
@Observable
final class OnboardingModel {
    /// Silence from the sensor this long means there is no data.
    static let staleAfter: TimeInterval = 1.5
    static let neutralLeadIn: TimeInterval = 1
    /// Long enough to read the instruction and let go.
    static let slumpLeadIn: TimeInterval = 2
    /// A smaller drop is not worth a mark over the wings.
    private static let smallestMark = 3.0
    /// The head is still when its angle stays within this many degrees.
    private static let steadyDegrees = 3.0
    private static let steadyWindow: TimeInterval = 0.4
    /// Below this the user has not let the head drop yet.
    static let smallestSlump = 4.0
    /// Moving this much proves the drop is following.
    private static let provenMovement = 5.0

    let kind: OnboardingFlowKind

    private(set) var step: OnboardingStep
    private(set) var capture = OnboardingCapture(duration: 0, leadIn: 0)
    /// Non-nil while the last capture waits for a retry.
    private(set) var rejection: CalibrationRejection?
    private(set) var neutral: NeutralReading?
    private(set) var result: CalibrationResult?
    /// The line the user is choosing.
    var threshold = PostureRules.defaultThresholdDegrees
    /// Degrees of forward tilt for the instrument.
    private(set) var tilt = 0.0
    private(set) var isReceiving = false
    /// The head has been still for a moment. Captures only run then.
    private(set) var isSteady = false
    /// The head moved since the sensor woke up, so the user saw it respond.
    private(set) var hasMoved = false
    @ObservationIgnored private var recent: [(time: TimeInterval, pitch: Double)] = []
    private(set) var trigger = OnboardingAlertTrigger()
    /// What the test alert really used; `nil` until it has played.
    private(set) var playedChannels: AlertChannels?
    private(set) var isSaving = false
    private(set) var saveFailed = false

    @ObservationIgnored private let services: AppServices
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var filter = EngineSignalFilter()
    @ObservationIgnored private var lastSample: TimeInterval?
    /// Pitch of the first reading on O2, where nothing is calibrated yet.
    @ObservationIgnored private var previewPitch: Double?
    @ObservationIgnored private var startedMotion = false
    /// Set once the flow is leaving: nothing may start the source again.
    @ObservationIgnored private var isClosed = false
    private var highestSlump = 0.0

    init(services: AppServices, kind: OnboardingFlowKind, now: @escaping () -> Date = Date.init) {
        self.services = services
        self.kind = kind
        self.now = now
        // No side effects here: SwiftUI may build a model and throw it away.
        switch kind {
        case .firstRun:
            step = .welcome
        case .recalibration:
            step = .neutral
            capture = Self.neutralCapture
        }
    }

    // MARK: - Sensor

    var deviceName: String? { services.motion.connectedDeviceName }

    var sensorState: OnboardingSensorState {
        guard services.motion.isSupported else { return .unsupported }
        switch services.motion.authorization {
        case .notDetermined: return .needsPermission
        case .denied: return .denied
        case .restricted: return .restricted
        case .authorized: return isReceiving ? .ready : .waiting(hasDevice: deviceName != nil)
        }
    }

    /// Follows the motion source until the task is cancelled.
    func run() async {
        let events = services.motion.events()
        activate()
        for await event in events {
            handle(event)
        }
    }

    /// Starts the source once it is allowed. Starting it earlier would show the
    /// system prompt before the user asks for it.
    func activate() {
        let motion = services.motion
        guard !isClosed, motion.authorization == .authorized, motion.isSupported, !motion.isRunning else { return }
        motion.start()
        if motion.isRunning { startedMotion = true }
    }

    func requestPermission() async {
        _ = await services.motion.requestAuthorization()
        activate()
    }

    /// The permission may have changed in the Settings app.
    func refreshPermission() async {
        let status = services.motion.authorization
        if status == .denied || status == .restricted {
            _ = await services.motion.requestAuthorization()
        }
        activate()
    }

    /// Silences the alert and stops the source if this flow started it. A source
    /// that was already running belongs to someone else.
    func shutdown() {
        services.alertPlayer.stop()
        if startedMotion {
            services.motion.stop()
            startedMotion = false
        }
    }

    /// Leaving for good, saved or not.
    func close() {
        isClosed = true
        shutdown()
    }

    func handle(_ event: MotionEvent) {
        switch event {
        case .sample(let sample):
            receive(sample)
        case .connected, .authorizationChanged:
            activate()
        case .disconnected:
            loseSignal()
        case .walking, .call, .interruption:
            break
        }
    }

    /// Send a few times a second: silence from the sensor is only seen this way.
    func tick() {
        guard isReceiving, let lastSample,
              services.motion.currentTime - lastSample > Self.staleAfter else { return }
        loseSignal()
    }

    private func loseSignal() {
        isReceiving = false
        lastSample = nil
        previewPitch = nil
        filter = EngineSignalFilter()
        tilt = 0
        forgetSteadiness()
        hasMoved = false
        trigger.interrupt()
        if rejection == nil { capture.reset() }
    }

    private func receive(_ sample: MotionSample) {
        guard filter.add(sample), let pose = filter.pose else { return }
        lastSample = sample.timestamp
        isReceiving = true
        judgeSteadiness(sample)

        switch step {
        case .connect:
            let reference = previewPitch ?? pose.pitch
            previewPitch = reference
            tilt = CalibrationRecord.fallback.pitchSign * (pose.pitch - reference)
            if abs(tilt) >= Self.provenMovement { hasMoved = true }
        case .neutral:
            let reference = previewPitch ?? pose.pitch
            previewPitch = reference
            tilt = CalibrationRecord.fallback.pitchSign * (pose.pitch - reference)
            collect(sample, when: isSteady)
        case .slump:
            // The direction is not known until this capture ends.
            tilt = abs(pose.pitch - (neutral?.pitch ?? pose.pitch))
            highestSlump = max(highestSlump, tilt)
            collect(sample, when: isSteady && tilt >= Self.smallestSlump)
        case .alertTest:
            guard let result else { return }
            tilt = result.pitchSign * (pose.pitch - result.neutralPitch)
            if trigger.add(tilt: tilt, limit: Double(threshold), at: sample.timestamp) {
                playAlert()
            }
        case .welcome, .line, .demo:
            break
        }
    }

    // MARK: - Steps

    func showConnect() {
        enter(.connect)
    }

    func showDemo() {
        enter(.demo)
    }

    func leaveDemo() {
        enter(.connect)
    }

    func startCalibration() {
        guard sensorState == .ready else { return }
        enter(.neutral)
    }

    /// Cancel on O3 during the first run.
    func cancelCapture() {
        enter(.connect)
    }

    func retry() {
        rejection = nil
        capture.reset()
        highestSlump = 0
    }

    func skipSlump() {
        guard step == .slump, let neutral else { return }
        do throws(CalibrationRejection) {
            highestSlump = 0
            propose(try services.calibrator.result(neutral: neutral, slumped: nil))
        } catch {
            rejection = error
        }
    }

    func repeatMeasurement() {
        neutral = nil
        result = nil
        enter(.neutral)
    }

    func showAlertTest() {
        guard result != nil else { return }
        enter(.alertTest)
    }

    private func enter(_ step: OnboardingStep) {
        self.step = step
        rejection = nil
        saveFailed = false
        tilt = 0
        filter = EngineSignalFilter()
        previewPitch = nil
        forgetSteadiness()
        services.alertPlayer.stop()
        switch step {
        case .neutral:
            capture = Self.neutralCapture
        case .slump:
            capture = OnboardingCapture(duration: PostureRules.slumpedCaptureSeconds, leadIn: Self.slumpLeadIn)
            highestSlump = 0
        case .alertTest:
            trigger = OnboardingAlertTrigger()
            playedChannels = nil
        case .welcome, .connect, .line, .demo:
            break
        }
    }

    // MARK: - Capture

    private static var neutralCapture: OnboardingCapture {
        OnboardingCapture(duration: PostureRules.neutralCaptureSeconds, leadIn: neutralLeadIn)
    }

    private func judgeSteadiness(_ sample: MotionSample) {
        recent.append((sample.timestamp, sample.pitch))
        // Keeps one reading just older than the window, so its length can be judged.
        while recent.count > 1, sample.timestamp - recent[1].time >= Self.steadyWindow {
            recent.removeFirst()
        }
        let pitches = recent.map(\.pitch)
        let spread = (pitches.max() ?? 0) - (pitches.min() ?? 0)
        isSteady = sample.timestamp - (recent.first?.time ?? sample.timestamp) >= Self.steadyWindow - 0.001
            && spread <= Self.steadyDegrees
    }

    private func forgetSteadiness() {
        recent = []
        isSteady = false
    }

    /// The capture waits for the user: it only runs while they are ready, and
    /// starts over if they stop being.
    private func collect(_ sample: MotionSample, when isReady: Bool) {
        guard rejection == nil else { return }
        guard isReady else {
            capture.reset()
            return
        }
        switch capture.add(sample) {
        case .none: break
        case .pulse: services.haptics.calibrationPulse()
        case .finished: completeCapture()
        }
    }

    private func completeCapture() {
        do throws(CalibrationRejection) {
            if step == .neutral {
                neutral = try services.calibrator.neutral(from: capture.samples)
                services.haptics.calibrationSucceeded()
                enter(.slump)
            } else if let neutral {
                let result = try services.calibrator.result(neutral: neutral, slumped: capture.samples)
                services.haptics.calibrationSucceeded()
                propose(result)
            }
        } catch {
            rejection = error
        }
    }

    private func propose(_ result: CalibrationResult) {
        self.result = result
        threshold = result.thresholdDegrees
        enter(.line)
    }

    /// "You drop to N°": the lowest the head got, `nil` when skipped or tiny.
    var slumpMark: Double? {
        let measured = step == .slump ? 0 : (result?.slumpDegrees ?? 0)
        let mark = max(highestSlump, measured)
        return mark >= Self.smallestMark ? mark : nil
    }

    // MARK: - Test alert

    /// Plays the user's alert with the channels they have on.
    func playAlert() {
        let settings = services.settings
        playedChannels = services.alertPlayer.play(
            rhythm: settings.rhythm,
            sound: settings.soundOn ? settings.sound : nil,
            vibrate: settings.vibrationOn
        )
    }

    /// The button of O6, for who cannot or will not drop the head.
    func playAlertNow() {
        trigger.markFired()
        playAlert()
    }

    var sound: AlertSound { services.settings.sound }
    var waitSeconds: Int { services.settings.waitSeconds }

    func changeSound() {
        let sounds = AlertSound.allCases
        let index = sounds.firstIndex(of: sound) ?? 0
        let next = sounds[(index + 1) % sounds.count]
        services.updateSettings { $0.sound = next }
        playAlert()
    }

    // MARK: - Saving

    /// Saves the calibration and the chosen line. The first run also asks for
    /// notifications. Returns `true` once, when the flow can close.
    func finish() async -> Bool {
        guard let result, !isSaving else { return false }
        isSaving = true
        saveFailed = false
        services.alertPlayer.stop()
        do {
            try await services.store.save(CalibrationRecord(result: result, date: now()))
        } catch {
            isSaving = false
            saveFailed = true
            return false
        }
        let line = threshold
        let completesOnboarding = kind == .firstRun
        services.updateSettings { settings in
            settings.thresholdDegrees = line
            if completesOnboarding { settings.hasCompletedOnboarding = true }
        }
        if completesOnboarding {
            _ = await services.notifier.requestAuthorization()
        }
        // `isSaving` stays set: the flow is closing.
        close()
        return true
    }
}
