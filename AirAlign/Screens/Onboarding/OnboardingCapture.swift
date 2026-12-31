// Timing of the first minute. Everything here is measured with sample timestamps,
// so it needs no clock and tests are deterministic.

import Foundation

/// One calibration capture: a short settle, then `duration` seconds of samples.
nonisolated struct OnboardingCapture: Sendable {
    nonisolated enum Signal: Sendable, Equatable {
        case none
        /// Another second of the capture begins.
        case pulse
        case finished
    }

    /// A hole in the data this long starts the capture over.
    static let maximumGap: TimeInterval = 1
    private static let tolerance: TimeInterval = 0.000_001

    let duration: TimeInterval
    /// Seconds to settle before samples count.
    let leadIn: TimeInterval

    private(set) var samples: [MotionSample] = []
    private(set) var secondsLeft: Int
    private(set) var isFinished = false
    /// How much of the capture is done, 0...1.
    private(set) var progress = 0.0
    private var firstTimestamp: TimeInterval?
    private var captureStart: TimeInterval?
    private var lastTimestamp: TimeInterval = 0
    private var pulses = 0

    init(duration: TimeInterval, leadIn: TimeInterval) {
        self.duration = duration
        self.leadIn = leadIn
        secondsLeft = Int(duration.rounded(.up))
    }

    /// `true` once samples are being kept, until the capture finishes.
    var isCounting: Bool { captureStart != nil && !isFinished }

    mutating func reset() {
        self = OnboardingCapture(duration: duration, leadIn: leadIn)
    }

    mutating func add(_ sample: MotionSample) -> Signal {
        guard !isFinished, sample.timestamp.isFinite, sample.pitch.isFinite else { return .none }
        if firstTimestamp != nil {
            guard sample.timestamp > lastTimestamp else { return .none }
            if sample.timestamp - lastTimestamp > Self.maximumGap { reset() }
        }
        let first = firstTimestamp ?? sample.timestamp
        firstTimestamp = first
        lastTimestamp = sample.timestamp

        if captureStart == nil {
            guard sample.timestamp - first >= leadIn - Self.tolerance else { return .none }
            captureStart = sample.timestamp
        }
        samples.append(sample)

        let elapsed = sample.timestamp - (captureStart ?? sample.timestamp) + Self.tolerance
        progress = min(1, elapsed / duration)
        guard elapsed < duration else {
            isFinished = true
            secondsLeft = 0
            return .finished
        }
        secondsLeft = Int((duration - elapsed).rounded(.up))
        guard Int(elapsed) >= pulses else { return .none }
        pulses = Int(elapsed) + 1
        return .pulse
    }
}

/// The test alert of O6: it fires after 3 seconds past the line, and again only
/// after the head came back.
nonisolated struct OnboardingAlertTrigger: Sendable {
    static let seconds: TimeInterval = 3
    private static let tolerance: TimeInterval = 0.000_001

    /// Fill of the line, 0...1. Stays at 1 after firing until the head comes back.
    private(set) var progress = 0.0
    private var since: TimeInterval?
    private var lastTimestamp: TimeInterval?
    private var isArmed = true

    /// `true` exactly when the alert has to sound.
    mutating func add(tilt: Double, limit: Double, at timestamp: TimeInterval) -> Bool {
        if let lastTimestamp, timestamp - lastTimestamp > OnboardingCapture.maximumGap {
            interrupt()
        }
        lastTimestamp = timestamp
        let isBack = tilt <= limit - EngineTuning.hysteresisDegrees

        guard isArmed else {
            if isBack {
                isArmed = true
                progress = 0
            }
            return false
        }
        if isBack {
            interrupt()
            return false
        }
        guard let start = since ?? (tilt > limit ? timestamp : nil) else { return false }
        since = start
        let elapsed = timestamp - start + Self.tolerance
        progress = min(1, elapsed / Self.seconds)
        guard elapsed >= Self.seconds else { return false }
        markFired()
        return true
    }

    /// The data stopped: a half filled countdown starts over.
    mutating func interrupt() {
        since = nil
        if isArmed { progress = 0 }
    }

    mutating func markFired() {
        since = nil
        isArmed = false
        progress = 1
    }
}
