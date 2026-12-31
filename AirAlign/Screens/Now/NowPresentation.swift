// What the home screen says in each state (DESIGN section 4, D1 to D6).

import Foundation

/// Everything the words of the home screen depend on.
struct NowContext {
    /// The running session, or `ready` when there is none.
    var snapshot = EngineSnapshot()
    var isSupported = true
    var authorization = MotionAuthorization.authorized
    var deviceName: String?
    var settings = AppSettings()
    var totals = DayTotals()
    var alertChannels: AlertChannels = []
    var offer: SessionController.Offer?
    var isFalseAlarmNoted = false
    var wasTooShort = false
    /// The record sits beside the instrument (U2): the calm sentence says how long the
    /// session has run, and the header above it goes.
    var saysDuration = false
}

extension NowContext {
    init(services: AppServices, saysDuration: Bool = false) {
        let session = services.session
        self.init(
            snapshot: session.snapshot,
            isSupported: services.motion.isSupported,
            authorization: services.motion.authorization,
            deviceName: services.motion.connectedDeviceName,
            settings: services.settings,
            totals: session.todayTotals,
            alertChannels: session.alertChannels,
            offer: session.offer,
            isFalseAlarmNoted: session.isFalseAlarmNoted,
            wasTooShort: session.wasTooShort,
            saysDuration: saysDuration
        )
    }
}

struct NowPresentation {
    /// The buttons under the sentence.
    enum Actions: Equatable {
        case start(isEnabled: Bool)
        case allowMotion
        case openSettings
        /// `canCancel` before anything was measured, afterwards the button ends the session.
        case centering(canCancel: Bool)
        case confirmPosture
        /// Snooze and End.
        case running(isSnoozed: Bool)
        /// Snooze and False alarm.
        case alerted
        case offerPause
        case offerRecalibration
        case paused
    }

    /// Headphones name, or the session's duration.
    var header = ""
    var title = ""
    var message = ""
    var footnote: String?
    /// The title is one of the status words; otherwise it is a question that wraps.
    var isStateWord = true
    var titleSize: CGFloat = 72
    var instrument = InstrumentModel()
    var actions: Actions = .start(isEnabled: false)
    var isSessionActive = false

    /// Height of the wings on this screen, 440 of 874.
    static let referenceFraction = 310.0 / 874

    init(_ context: NowContext, language: LanguageStore) {
        isSessionActive = context.snapshot.phase.isSessionActive
        if isSessionActive {
            describeSession(context, language)
        } else {
            describeReady(context, language)
        }
        instrument.referenceFraction = Self.referenceFraction
    }

    // MARK: - No session

    private mutating func describeReady(_ context: NowContext, _ language: LanguageStore) {
        let limit = Double(context.settings.thresholdDegrees)
        header = context.deviceName ?? ""
        instrument = InstrumentModel(limit: limit, showsValue: false)
        if context.wasTooShort {
            footnote = language.string("That session was under a minute, so it was not saved.")
        }

        if !context.isSupported {
            unavailable(word: language.string("No AirPods"), flag: language.string("No signal"), limit: limit)
            message = language.string("This device cannot read headphone motion.")
        } else if context.authorization == .denied || context.authorization == .restricted {
            unavailable(word: language.string("No permission"), flag: language.string("Permission missing"), limit: limit)
            message = language.string("AirAlign needs motion access to notice when you look down. Allow it in Settings.")
            actions = .openSettings
        } else if context.authorization == .notDetermined {
            unavailable(word: language.string("No permission"), flag: language.string("Permission missing"), limit: limit)
            message = language.string("To read how you move your head, iOS will ask you. The data stays on your iPhone.")
            actions = .allowMotion
        } else if context.deviceName == nil {
            unavailable(word: language.string("No AirPods"), flag: language.string("No signal"), limit: limit)
            message = language.string("Put your AirPods in and connect them to start.")
        } else {
            title = language.string("Ready")
            actions = .start(isEnabled: true)
            if let fraction = context.totals.inRangeFraction, context.totals.measuredSeconds >= 60 {
                message = language.string(
                    "Today you have \(language.duration(context.totals.measuredSeconds)), \(language.percent(fraction)) in your range."
                )
            } else {
                message = language.string("Look ahead when you start.")
            }
        }
    }

    private mutating func unavailable(word: String, flag: String, limit: Double) {
        title = word
        titleSize = 64
        instrument = InstrumentModel(limit: limit, field: .off, flagText: flag, showsValue: false)
    }

    // MARK: - Session

    private mutating func describeSession(_ context: NowContext, _ language: LanguageStore) {
        var snapshot = context.snapshot
        // The ground only turns orange once an alert reached the user.
        if snapshot.phase == .alerted, context.alertChannels.isEmpty {
            snapshot.phase = .lookingDown
        }
        header = language.duration(snapshot.elapsed)
        instrument = InstrumentModel(
            snapshot: snapshot,
            flagText: snapshot.pauseReason.map { Self.flag(for: $0, language) }
        )

        switch snapshot.phase {
        case .centering:
            if let difference = snapshot.postureDifferenceToConfirm {
                title = language.string("Are you sitting the way you want to?")
                isStateWord = false
                titleSize = 44
                message = language.string("This pose is \(Int(difference.rounded()))° away from your measure.")
                actions = .confirmPosture
            } else {
                title = language.string("Look ahead")
                message = language.string("Centering.")
                actions = .centering(canCancel: snapshot.inRangeSeconds + snapshot.outSeconds == 0)
            }
        case .paused:
            title = language.string("Paused")
            message = Self.pauseSentence(snapshot.pauseReason ?? .noSignal, language)
            actions = .paused
        case .inRange, .lookingDown, .alerted:
            describeMeasuring(snapshot, context, language)
        case .ready, .ended:
            break
        }
    }

    private mutating func describeMeasuring(
        _ snapshot: EngineSnapshot, _ context: NowContext, _ language: LanguageStore
    ) {
        switch snapshot.phase {
        case .inRange:
            title = language.string("In your range")
            message = context.saysDuration
                ? language.string("\(header) in session.")
                : language.string("Nothing to do.")
        case .lookingDown:
            title = language.string("Looking down")
            titleSize = 68
            message = Self.countdownSentence(snapshot, context.settings, language)
        default:
            title = language.string("Lift your gaze")
            titleSize = 56
            message = Self.alertSentence(context.alertChannels, language)
        }

        actions = snapshot.phase == .alerted ? .alerted : .running(isSnoozed: snapshot.snooze != nil)

        if let snooze = snapshot.snooze {
            if let remaining = snooze.remaining {
                let minutes = max(1, Int((remaining / 60).rounded(.up)))
                message = language.string("Alerts snoozed. \(minutes) min left.")
            } else {
                message = language.string("Alerts snoozed until you end.")
            }
        } else if snapshot.isQuietHours {
            message = language.string("Quiet hours. I only keep the record.")
        } else if context.isFalseAlarmNoted, snapshot.isSilenced {
            message = language.string("Noted. I will stay quiet for a while.")
        }

        switch context.offer {
        case .pause:
            message = language.string("You have not looked up in a while. Snooze the alerts?")
            actions = .offerPause
        case .recalibration:
            message = language.string("Three false alarms. Measuring again may help.")
            actions = .offerRecalibration
        case nil:
            break
        }

        if context.saysDuration, message == language.string("\(header) in session.") {
            header = ""
        }
    }

    /// What will happen, by the channels that are on.
    private static func countdownSentence(
        _ snapshot: EngineSnapshot, _ settings: AppSettings, _ language: LanguageStore
    ) -> String {
        if snapshot.isHeadTurned {
            return language.string("Head turned. The countdown waits.")
        }
        guard settings.soundOn || settings.vibrationOn || settings.notificationOn else {
            return language.string("Alerts are off. I only keep the record.")
        }
        guard let seconds = snapshot.secondsToAlert else {
            return language.string("Quiet for a while.")
        }
        if settings.soundOn {
            return language.string("Sounds in \(seconds) seconds.")
        }
        if settings.vibrationOn {
            return seconds == 1
                ? language.string("Vibrates in 1 second.")
                : language.string("Vibrates in \(seconds) seconds.")
        }
        // The notification comes with the repeat.
        return language.string("I will notify you in \(seconds + Int(EngineTuning.repeatDelay)) seconds.")
    }

    /// Names only the channels that were really used.
    private static func alertSentence(_ channels: AlertChannels, _ language: LanguageStore) -> String {
        let sound = channels.contains(.sound)
        let vibration = channels.contains(.vibration)
        let notification = channels.contains(.notification)
        return switch (sound, vibration, notification) {
        case (true, false, false): language.string("It sounded in your AirPods.")
        case (false, true, false): language.string("Your iPhone vibrated.")
        case (false, false, true): language.string("I sent you a notification.")
        case (true, true, false): language.string("It sounded in your AirPods and your iPhone vibrated.")
        case (true, false, true): language.string("It sounded in your AirPods and I sent a notification.")
        case (false, true, true): language.string("Your iPhone vibrated and I sent a notification.")
        case (true, true, true): language.string("It sounded, vibrated and sent you a notification.")
        case (false, false, false): language.string("Alerts are off. I only keep the record.")
        }
    }

    private static func pauseSentence(_ reason: PauseReason, _ language: LanguageStore) -> String {
        switch reason {
        case .noSignal:
            language.string("I am not getting a signal. This time does not count.")
        case .airPodsRemoved:
            language.string("Put your AirPods in and I will continue. This time does not count.")
        case .walking:
            language.string("You are walking. This time does not count.")
        case .call:
            language.string("You are on a call. This time does not count.")
        case .interruption:
            language.string("Something interrupted the audio. This time does not count.")
        case .appInBackground:
            language.string("AirAlign was off screen. This time does not count.")
        }
    }

    /// The short words on the striped band.
    private static func flag(for reason: PauseReason, _ language: LanguageStore) -> String {
        switch reason {
        case .noSignal, .airPodsRemoved: language.string("No signal")
        case .walking: language.string("Walking")
        case .call: language.string("On a call")
        case .interruption: language.string("Interrupted")
        case .appInBackground: language.string("Off screen")
        }
    }
}
