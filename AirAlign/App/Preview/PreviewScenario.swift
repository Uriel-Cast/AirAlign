/// The situation the in-memory services pretend to be in.
nonisolated enum PreviewScenario: String, Sendable, CaseIterable {
    case noAirPods
    case permissionNeeded
    case permissionDenied
    /// Ready, with history.
    case ready
    /// Ready, nothing recorded yet.
    case firstRun
    case centering
    /// Centering found a different pose and asks to confirm it.
    case confirmPosture
    case inRange
    case lookingDown
    case alerted
    case paused

    var snapshot: EngineSnapshot {
        var snapshot = EngineSnapshot(elapsed: 32 * 60, inRangeSeconds: 28 * 60, outSeconds: 4 * 60)
        switch self {
        case .noAirPods, .permissionNeeded, .permissionDenied, .ready, .firstRun:
            return EngineSnapshot()
        case .centering:
            return EngineSnapshot(phase: .centering)
        case .confirmPosture:
            return EngineSnapshot(phase: .centering, postureDifferenceToConfirm: 14)
        case .inRange:
            snapshot.phase = .inRange
            snapshot.tilt = 3
        case .lookingDown:
            snapshot.phase = .lookingDown
            snapshot.tilt = 18
            snapshot.countdownProgress = 0.6
            snapshot.secondsToAlert = 12
        case .alerted:
            snapshot.phase = .alerted
            snapshot.tilt = 19
            snapshot.countdownProgress = 1
            snapshot.isSilenced = true
        case .paused:
            snapshot.phase = .paused
            snapshot.pauseReason = .airPodsRemoved
        }
        return snapshot
    }
}
