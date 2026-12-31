// The posture engine contract. The engine owns no clock and no timer:
// it only moves when it receives an input, and time is whatever the input says.

import Foundation

nonisolated struct EngineConfiguration: Sendable, Equatable {
    /// Calibrated neutral pitch in raw sensor degrees.
    var neutralPitch: Double
    /// +1 or -1. `tilt = pitchSign * (pitch - neutralPitch)`, positive is head down.
    var pitchSign: Double
    /// The user's line, T, in degrees of tilt.
    var thresholdDegrees: Double
    /// S: seconds past the line before the first alert. Snapshot and record keep it.
    var waitSeconds: Int
    var quietHours: QuietHours
    /// Used to evaluate quiet hours.
    var calendar: Calendar

    init(
        neutralPitch: Double = 0,
        pitchSign: Double = -1,
        thresholdDegrees: Double = Double(PostureRules.defaultThresholdDegrees),
        waitSeconds: Int = PostureRules.defaultWaitSeconds,
        quietHours: QuietHours = QuietHours(),
        calendar: Calendar = .current
    ) {
        self.neutralPitch = neutralPitch
        self.pitchSign = pitchSign
        self.thresholdDegrees = thresholdDegrees
        self.waitSeconds = waitSeconds
        self.quietHours = quietHours
        self.calendar = calendar
    }

    /// The configuration for a session: neutral and sign from the calibration,
    /// line, wait and quiet hours from the settings.
    init(calibration: CalibrationRecord?, settings: AppSettings, calendar: Calendar = .current) {
        let calibration = calibration ?? .fallback
        self.init(
            neutralPitch: calibration.neutralPitch,
            pitchSign: calibration.pitchSign,
            thresholdDegrees: Double(settings.thresholdDegrees),
            waitSeconds: settings.waitSeconds,
            quietHours: settings.quietHours,
            calendar: calendar
        )
    }
}

/// Every `at:` is in the time base of `MotionSample.timestamp` (`MotionSource.currentTime`).
nonisolated enum EngineInput: Sendable, Equatable {
    /// Starts a session: `ready` or `ended` to `centering`.
    /// `date` anchors wall-clock time; all dates in the record derive from it.
    case start(at: TimeInterval, date: Date)
    case sample(MotionSample)
    /// Send about once a second while a session is active, so that silence from the
    /// sensor, snoozes and pause limits advance without samples.
    case tick(at: TimeInterval)
    /// Re-anchors wall-clock time. Send when the app returns to the foreground, before
    /// anything else. A pause that by then lasted `maximumPauseSeconds` ends the session.
    case syncClock(date: Date, at: TimeInterval)
    /// A cause of pause appeared. Send it as soon as it happens: for `.walking` the engine
    /// itself waits until it has lasted 3 seconds, the others pause at once.
    /// `.noSignal` is never sent, the engine detects it from samples and ticks.
    case beginPause(PauseReason, at: TimeInterval)
    /// That cause is gone. With no causes left the engine goes back to `centering`.
    case endPause(PauseReason, at: TimeInterval)
    case snooze(SnoozeDuration, at: TimeInterval)
    case cancelSnooze(at: TimeInterval)
    /// The user says the latest alert was wrong.
    case falseAlarm(at: TimeInterval)
    /// Answer to `askPostureConfirmation`: `true` uses the centered pose, `false` centers again.
    case confirmPosture(accepted: Bool, at: TimeInterval)
    /// Settings or calibration changed during a session.
    case updateConfiguration(EngineConfiguration, at: TimeInterval)
    case end(at: TimeInterval)
}

nonisolated struct SnoozeState: Sendable, Equatable {
    var duration: SnoozeDuration
    /// `nil` when snoozed until the session ends.
    var remaining: TimeInterval?

    init(duration: SnoozeDuration, remaining: TimeInterval?) {
        self.duration = duration
        self.remaining = remaining
    }
}

/// Everything a screen needs to draw the current moment.
nonisolated struct EngineSnapshot: Sendable, Equatable {
    var phase: PosturePhase
    /// Smoothed forward tilt in degrees from neutral. Positive is head down.
    var tilt: Double
    /// Sideways tilt in degrees from the centered pose.
    var roll: Double
    /// The line, T, in degrees.
    var limit: Double
    /// Fill of the limit line, 0...1. `nil` draws no fill. 1 once an alert has sounded
    /// and until a new countdown starts.
    var countdownProgress: Double?
    /// Whole seconds until the next alert. `nil` when none is coming.
    var secondsToAlert: Int?
    /// Holding back after an alert.
    var isSilenced: Bool
    var snooze: SnoozeState?
    var isQuietHours: Bool
    /// Head turned more than 40 degrees from center: the countdown is frozen.
    var isHeadTurned: Bool
    /// Non-nil exactly when `phase == .paused`.
    var pauseReason: PauseReason?
    /// Non-nil while the engine waits for `confirmPosture`. `phase` stays `.centering`.
    var postureDifferenceToConfirm: Double?
    /// Seconds since the session started, pauses included.
    var elapsed: TimeInterval
    var inRangeSeconds: TimeInterval
    var outSeconds: TimeInterval

    init(
        phase: PosturePhase = .ready,
        tilt: Double = 0,
        roll: Double = 0,
        limit: Double = Double(PostureRules.defaultThresholdDegrees),
        countdownProgress: Double? = nil,
        secondsToAlert: Int? = nil,
        isSilenced: Bool = false,
        snooze: SnoozeState? = nil,
        isQuietHours: Bool = false,
        isHeadTurned: Bool = false,
        pauseReason: PauseReason? = nil,
        postureDifferenceToConfirm: Double? = nil,
        elapsed: TimeInterval = 0,
        inRangeSeconds: TimeInterval = 0,
        outSeconds: TimeInterval = 0
    ) {
        self.phase = phase
        self.tilt = tilt
        self.roll = roll
        self.limit = limit
        self.countdownProgress = countdownProgress
        self.secondsToAlert = secondsToAlert
        self.isSilenced = isSilenced
        self.snooze = snooze
        self.isQuietHours = isQuietHours
        self.isHeadTurned = isHeadTurned
        self.pauseReason = pauseReason
        self.postureDifferenceToConfirm = postureDifferenceToConfirm
        self.elapsed = elapsed
        self.inRangeSeconds = inRangeSeconds
        self.outSeconds = outSeconds
    }
}

nonisolated struct EngineAlert: Sendable, Equatable {
    /// Same id as the `AlertRecord` in the session record.
    var id: UUID
    /// 1 at S seconds, 2 when it repeats 20 seconds later.
    var level: Int
    var peakDegrees: Double

    init(id: UUID, level: Int, peakDegrees: Double) {
        self.id = id
        self.level = level
        self.peakDegrees = peakDegrees
    }
}

/// What the caller must do after an input. The engine never calls devices itself.
/// During quiet hours or a snooze it emits no `playAlert`, `postNotification` or
/// `offerPause`, and the phase never becomes `alerted`; it keeps measuring.
nonisolated enum EngineEffect: Sendable, Equatable {
    case phaseChanged(from: PosturePhase, to: PosturePhase)
    /// Sound and vibrate the user's rhythm, as the settings allow.
    case playAlert(EngineAlert)
    /// Post the posture notification, if the setting allows. Comes with the level 2 alert.
    case postNotification(EngineAlert)
    /// Back in range for 3 seconds after an alert: give the very soft tap.
    case returnedToRange(correctedAfter: TimeInterval)
    /// Centering differs more than 10 degrees from the calibration.
    case askPostureConfirmation(differenceDegrees: Double)
    /// Three cycles ignored: offer to pause (the screen does it with a snooze).
    case offerPause
    /// Three false alarms in one session: offer to recalibrate.
    case offerRecalibration
    /// `record` changed (segment, alert or trace point). Save it.
    case recordChanged
    /// The session is over. Save the record, or with `discard` (under 60 s) delete
    /// what was saved.
    case ended(SessionRecord, discard: Bool)
}

nonisolated protocol PostureEngine: Sendable {
    var snapshot: EngineSnapshot { get }
    /// The current session, up to date to the last input; `nil` before the first `start`.
    /// While active `end` is `nil` and the last segment ends at the latest processed time.
    var record: SessionRecord? { get }

    /// Applies one input and returns the effects in the order they happened.
    mutating func handle(_ input: EngineInput) -> [EngineEffect]
}
