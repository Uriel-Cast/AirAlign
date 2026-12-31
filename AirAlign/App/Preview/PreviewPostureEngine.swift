import Foundation

/// A scripted stand-in, not the engine. It holds the scenario's snapshot from creation.
/// From a ready snapshot, `start` goes straight to in range and samples move the tilt.
/// `end`, `snooze` and `cancelSnooze` work; everything else is ignored.
nonisolated struct PreviewPostureEngine: PostureEngine {
    private(set) var snapshot: EngineSnapshot
    private(set) var record: SessionRecord?
    private var followsSamples = false
    private let configuration: EngineConfiguration

    init(scenario: PreviewScenario = .ready, configuration: EngineConfiguration = EngineConfiguration()) {
        self.configuration = configuration
        snapshot = scenario.snapshot
        snapshot.limit = configuration.thresholdDegrees
        if snapshot.phase.isSessionActive {
            record = PreviewData.summarySession
        }
    }

    mutating func handle(_ input: EngineInput) -> [EngineEffect] {
        let previous = snapshot.phase
        switch input {
        case .start(_, let date):
            guard !previous.isSessionActive else { return [] }
            snapshot = EngineSnapshot(phase: .inRange, limit: configuration.thresholdDegrees)
            record = SessionRecord(
                start: date,
                thresholdDegrees: configuration.thresholdDegrees,
                waitSeconds: configuration.waitSeconds
            )
            followsSamples = true
        case .sample(let sample) where followsSamples && previous.isSessionActive:
            snapshot.tilt = configuration.pitchSign * (sample.pitch - configuration.neutralPitch)
            snapshot.phase = snapshot.tilt > snapshot.limit ? .lookingDown : .inRange
        case .snooze(let duration, _):
            snapshot.snooze = SnoozeState(duration: duration, remaining: duration.seconds)
        case .cancelSnooze:
            snapshot.snooze = nil
        case .end:
            guard previous.isSessionActive, var finished = record else { return [] }
            snapshot.phase = .ended
            finished.end = finished.lastKnownDate
            finished.endReason = .user
            record = finished
            return [.phaseChanged(from: previous, to: .ended), .ended(finished, discard: false)]
        default:
            return []
        }
        return previous == snapshot.phase ? [] : [.phaseChanged(from: previous, to: snapshot.phase)]
    }
}

/// Accepts any non-empty capture and returns the design's example numbers.
nonisolated struct PreviewCalibrator: PostureCalibrating {
    func neutral(from samples: [MotionSample]) throws(CalibrationRejection) -> NeutralReading {
        guard !samples.isEmpty else { throw .notEnoughSamples }
        return NeutralReading(pitch: 0, roll: 0, yaw: 0, standardDeviation: 0.4)
    }

    func result(neutral: NeutralReading, slumped samples: [MotionSample]?) throws(CalibrationRejection) -> CalibrationResult {
        CalibrationResult(
            neutralPitch: neutral.pitch,
            slumpedPitch: samples == nil ? nil : neutral.pitch - 22,
            pitchSign: -1,
            thresholdDegrees: PostureRules.defaultThresholdDegrees
        )
    }
}
