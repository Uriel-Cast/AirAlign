// The rules of recording a rhythm by striking it.

import Foundation

nonisolated struct SettingsTapRecorder: Sendable, Equatable {
    /// Seconds from the first tap of the rhythm on screen.
    private(set) var offsets: [TimeInterval]
    /// `nil` when the rhythm on screen was not struck just now.
    private var firstStrike: TimeInterval?
    private var lastStrike: TimeInterval?

    init(showing rhythm: AlertRhythm) {
        offsets = rhythm.offsets
    }

    var rhythm: AlertRhythm { AlertRhythm(offsets: offsets) }

    /// Replaces what is on screen, for a ready-made rhythm.
    mutating func load(_ rhythm: AlertRhythm) {
        self = SettingsTapRecorder(showing: rhythm)
    }

    /// Adds a tap struck at `time`, in seconds of any steady clock. A rhythm starts over
    /// after a pause, past the longest duration or past the most taps.
    mutating func strike(at time: TimeInterval) {
        // Clock values do not subtract exactly: a microsecond does not count.
        let slack = 1e-6
        if let first = firstStrike, let last = lastStrike,
           time >= last,
           time - last < AlertRhythm.restartPause - slack,
           time - first <= AlertRhythm.maximumDuration + slack,
           offsets.count < AlertRhythm.maximumTaps {
            offsets.append(min(time - first, AlertRhythm.maximumDuration))
        } else {
            firstStrike = time
            offsets = [0]
        }
        lastStrike = time
    }
}
