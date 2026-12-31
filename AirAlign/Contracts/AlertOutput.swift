// Alert output: the user's rhythm, its sound, haptics and notifications.

import Foundation

/// Tap times of an alert, in seconds from the first tap.
nonisolated struct AlertRhythm: Sendable, Hashable, Codable {
    static let maximumTaps = 6
    static let maximumDuration: TimeInterval = 2.5
    /// While recording, a pause this long starts over.
    static let restartPause: TimeInterval = 1.2

    /// Ascending, starts at 0, 1...6 values, none past `maximumDuration`.
    private(set) var offsets: [TimeInterval]

    /// Sorts, shifts the first tap to 0 and drops what exceeds the limits.
    /// An empty list becomes a single tap.
    init(offsets: [TimeInterval]) {
        let sorted = offsets.sorted()
        let origin = sorted.first ?? 0
        let shifted = sorted.map { $0 - origin }.filter { $0 <= Self.maximumDuration }
        self.offsets = shifted.isEmpty ? [0] : Array(shifted.prefix(Self.maximumTaps))
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(offsets: try container.decode([TimeInterval].self))
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(offsets)
    }

    static let twoTaps = AlertRhythm(offsets: [0, 0.22])
    static let heartbeat = AlertRhythm(offsets: [0, 0.18, 0.9, 1.08])
    static let threeShort = AlertRhythm(offsets: [0, 0.15, 0.3])

    nonisolated enum Preset: String, Sendable, CaseIterable, Identifiable {
        case twoTaps
        case heartbeat
        case threeShort

        var id: String { rawValue }

        var rhythm: AlertRhythm {
            switch self {
            case .twoTaps: .twoTaps
            case .heartbeat: .heartbeat
            case .threeShort: .threeShort
            }
        }
    }

    /// The ready-made rhythm this one equals, if any.
    var preset: Preset? { Preset.allCases.first { $0.rhythm == self } }
}

/// Generated tones. "None" in the interface means turning the sound setting off.
nonisolated enum AlertSound: String, Sendable, Codable, CaseIterable, Identifiable {
    case drop
    case wood
    case bell

    var id: String { rawValue }
}

nonisolated struct AlertChannels: OptionSet, Sendable, Hashable {
    let rawValue: Int

    init(rawValue: Int) {
        self.rawValue = rawValue
    }

    static let sound = AlertChannels(rawValue: 1 << 0)
    static let vibration = AlertChannels(rawValue: 1 << 1)
    static let notification = AlertChannels(rawValue: 1 << 2)
}

@MainActor
protocol AlertPlayer: AnyObject {
    /// Plays the rhythm as tones and, if `vibrate`, as haptics. `sound == nil` is silent.
    /// Returns at once with the channels actually used (never `.notification`).
    @discardableResult
    func play(rhythm: AlertRhythm, sound: AlertSound?, vibrate: Bool) -> AlertChannels

    /// One tone, for each strike while recording a rhythm. No haptic.
    func playStrike(sound: AlertSound)

    func stop()
}

/// One method per row of the haptic vocabulary. Every method is silent while
/// `isEnabled` is `false`, except `rhythmStrike()`.
@MainActor
protocol HapticsPlayer: AnyObject {
    var isSupported: Bool { get }
    /// Mirrors the Vibration setting. `AppServices` keeps it in sync.
    var isEnabled: Bool { get set }

    /// Each degree while dragging the line.
    func limitDegreeStep()
    /// The drag passes through the proposed line.
    func limitProposalCrossed()
    /// Each notch of the wait wheel; stronger at 15, 30 and 60 seconds.
    func wheelNotch(seconds: Int)
    func rockerOn()
    func rockerOff()
    func languageChanged()
    /// Once per second while calibrating.
    func calibrationPulse()
    func calibrationSucceeded()
    /// The user's rhythm as a posture alert.
    func postureAlert(rhythm: AlertRhythm)
    /// Back in range after an alert.
    func returnedToRange()
    /// Each tap while recording a rhythm. Plays even when vibration is off.
    func rhythmStrike()
}

nonisolated enum NotificationPermission: String, Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
}

nonisolated enum NotifierAction: Sendable, Equatable {
    /// The "Snooze 15 min" button (`PostureRules.notificationSnooze`).
    case snoozeRequested
}

/// Local notifications. Implementations localize with the app's `LanguageStore`.
@MainActor
protocol Notifier: AnyObject {
    func authorization() async -> NotificationPermission
    @discardableResult
    func requestAuthorization() async -> NotificationPermission
    /// "You have been looking down for a while", with the snooze action.
    func postPostureReminder()
    /// Mode B: the app left the screen during a session. Posted once.
    func postPausedInBackground()
    func cancelAll()
    /// A new stream on every call.
    func actions() -> AsyncStream<NotifierAction>
}
