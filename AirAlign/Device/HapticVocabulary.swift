// The haptic vocabulary of the design, as plain values.

import CoreHaptics
import Foundation

nonisolated struct HapticTap: Sendable, Equatable {
    /// Seconds from the start of the pattern.
    var time: TimeInterval
    var intensity: Float
    var sharpness: Float

    init(time: TimeInterval = 0, intensity: Float, sharpness: Float) {
        self.time = time
        self.intensity = intensity
        self.sharpness = sharpness
    }
}

/// Values marked "chosen" are not fixed by the design.
nonisolated enum HapticVocabulary {
    static let limitDegreeStep = [HapticTap(intensity: 0.4, sharpness: 0.7)]
    static let limitProposalCrossed = [HapticTap(intensity: 1.0, sharpness: 0.4)]
    /// Notches that feel stronger.
    static let markedWheelSeconds: Set<Int> = [15, 30, 60]
    /// Sharpness chosen.
    static let rockerOn = [
        HapticTap(intensity: 0.5, sharpness: 0.6),
        HapticTap(time: 0.06, intensity: 0.9, sharpness: 0.6),
    ]
    static let rockerOff = [HapticTap(intensity: 0.8, sharpness: 0.2)]
    /// "A light click": values chosen.
    static let languageChanged = [HapticTap(intensity: 0.3, sharpness: 0.8)]
    /// Values chosen.
    static let calibrationPulse = [HapticTap(intensity: 0.5, sharpness: 0.5)]
    /// Values chosen.
    static let calibrationSucceeded = [
        HapticTap(intensity: 0.6, sharpness: 0.5),
        HapticTap(time: 0.12, intensity: 1.0, sharpness: 0.7),
    ]
    /// "A very soft tap": values chosen.
    static let returnedToRange = [HapticTap(intensity: 0.25, sharpness: 0.3)]
    /// A strike while recording feels like the alert it will become.
    static let rhythmStrike = [HapticTap(intensity: 0.9, sharpness: 0.5)]

    static func wheelNotch(seconds: Int) -> [HapticTap] {
        [HapticTap(intensity: markedWheelSeconds.contains(seconds) ? 0.8 : 0.5, sharpness: 0.9)]
    }

    static func postureAlert(rhythm: AlertRhythm) -> [HapticTap] {
        rhythm.offsets.map { HapticTap(time: $0, intensity: 0.9, sharpness: 0.5) }
    }

    static func events(for taps: [HapticTap]) -> [CHHapticEvent] {
        taps.map { tap in
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: tap.intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: tap.sharpness),
                ],
                relativeTime: tap.time
            )
        }
    }

    static func pattern(for taps: [HapticTap]) throws -> CHHapticPattern {
        try CHHapticPattern(events: events(for: taps), parameters: [])
    }
}
