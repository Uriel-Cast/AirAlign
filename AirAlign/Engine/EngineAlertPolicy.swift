// The alert cycle: countdown, repeat, silences, caps and false alarms.
// Times are seconds since the session started.

import Foundation

nonisolated struct EngineAlertPolicy: Sendable {
    /// Seconds counted out of range toward the next alert.
    var countdown: TimeInterval = 0
    /// The first alert of a cycle sounded and the repeat has not.
    private(set) var isAwaitingRepeat = false
    /// Alerts since the last time the user was back in range.
    private(set) var episode: [UUID] = []
    private var silentUntil: TimeInterval = 0
    /// The silence asked for with a false alarm, which a correction does not lift.
    private var falseAlarmSilentUntil: TimeInterval = 0
    private var cycleStarts: [TimeInterval] = []
    private var ignoredCycles = 0
    private var lastIgnoredAlert: UUID?
    private var falseAlarms = 0

    /// Until when a new cycle may not start. A pending repeat is never held back.
    var holdEnd: TimeInterval {
        guard !isAwaitingRepeat else { return 0 }
        let limit = EngineTuning.cyclesPerHour
        let capEnd = cycleStarts.count >= limit ? cycleStarts[cycleStarts.count - limit] + 3600 : 0
        return max(silentUntil, capEnd)
    }

    func isHolding(at time: TimeInterval) -> Bool {
        holdEnd > time + EngineTuning.timeTolerance
    }

    mutating func startCycle(_ alert: UUID, at time: TimeInterval) {
        cycleStarts.append(time)
        episode.append(alert)
        isAwaitingRepeat = true
    }

    /// The repeat sounded and nothing changed. Returns `true` when it is time to offer a pause.
    mutating func finishIgnoredCycle(at time: TimeInterval) -> Bool {
        ignoredCycles += 1
        lastIgnoredAlert = episode.last
        let silence = ignoredCycles >= EngineTuning.ignoredCycleLimit
            ? EngineTuning.silenceAfterIgnoredCycles
            : EngineTuning.silenceAfterRepeat
        silentUntil = time + silence
        isAwaitingRepeat = false
        countdown = 0
        return ignoredCycles == EngineTuning.ignoredCycleLimit
    }

    /// The user is back in range: the next slump deserves a normal wait.
    mutating func correct() {
        ignoredCycles = 0
        silentUntil = falseAlarmSilentUntil
        interrupt()
    }

    /// Measuring stopped: what happens next is unrelated to the open cycle.
    mutating func interrupt() {
        cancelRepeat()
        episode.removeAll()
    }

    /// Drops the pending repeat and starts the countdown over.
    mutating func cancelRepeat() {
        isAwaitingRepeat = false
        countdown = 0
    }

    /// The user answered with a snooze, so nothing was ignored.
    mutating func snooze() {
        silentUntil = 0
        falseAlarmSilentUntil = 0
        ignoredCycles = 0
        cancelRepeat()
    }

    /// Returns `true` when it is time to offer a new calibration.
    mutating func markFalseAlarm(_ alert: UUID, at time: TimeInterval) -> Bool {
        falseAlarmSilentUntil = time + EngineTuning.silenceAfterFalseAlarm
        silentUntil = max(silentUntil, falseAlarmSilentUntil)
        cancelRepeat()
        episode.removeAll { $0 == alert }
        if lastIgnoredAlert == alert {
            lastIgnoredAlert = nil
            ignoredCycles = max(0, ignoredCycles - 1)
        }
        falseAlarms += 1
        return falseAlarms == EngineTuning.falseAlarmLimit
    }
}
