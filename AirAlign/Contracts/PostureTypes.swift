// Small vocabulary shared by the engine, the store and the screens.

import Foundation

/// Where a session is. (The 1.0 app already owns the name `PostureState`.)
nonisolated enum PosturePhase: String, Sendable, Equatable, Codable, CaseIterable {
    /// No session.
    case ready
    /// First two seconds: the neutral pose is being refreshed.
    case centering
    case inRange
    /// Past the limit, no alert has sounded yet.
    case lookingDown
    /// Past the limit and an alert has sounded. The only phase with an orange ground.
    case alerted
    case paused
    case ended

    /// `true` while a session is running, pauses included.
    var isSessionActive: Bool {
        switch self {
        case .ready, .ended: false
        case .centering, .inRange, .lookingDown, .alerted, .paused: true
        }
    }
}

nonisolated enum PauseReason: String, Sendable, Equatable, Codable, CaseIterable {
    /// No samples for 3 seconds.
    case noSignal
    case airPodsRemoved
    case walking
    case call
    case interruption
    /// The app left the screen and motion does not arrive in the background (mode B).
    case appInBackground
}

nonisolated enum SnoozeDuration: String, Sendable, Equatable, Codable, CaseIterable {
    case fiveMinutes
    case fifteenMinutes
    case thirtyMinutes
    case untilSessionEnds

    /// `nil` means until the session ends.
    var seconds: TimeInterval? {
        switch self {
        case .fiveMinutes: 5 * 60
        case .fifteenMinutes: 15 * 60
        case .thirtyMinutes: 30 * 60
        case .untilSessionEnds: nil
        }
    }
}

nonisolated enum SessionEndReason: String, Sendable, Equatable, Codable {
    case user
    /// Paused for 10 minutes in a row.
    case pausedTooLong
    /// The app died and the session was closed on the next launch.
    case appTerminated
}

/// Numbers from the design that more than one package needs. Initial values, to be tuned on device.
nonisolated enum PostureRules {
    static let defaultThresholdDegrees = 12
    static let thresholdRange = 8...20
    static let defaultWaitSeconds = 30
    static let waitRange = 10...90
    static let waitStep = 5
    static let centeringSeconds: TimeInterval = 2
    static let neutralCaptureSeconds: TimeInterval = 5
    static let slumpedCaptureSeconds: TimeInterval = 4
    /// Shorter sessions are discarded.
    static let minimumSessionSeconds: TimeInterval = 60
    /// A pause this long ends the session.
    static let maximumPauseSeconds: TimeInterval = 600
    /// Snooze offered by the posture notification.
    static let notificationSnooze = SnoozeDuration.fifteenMinutes
}
