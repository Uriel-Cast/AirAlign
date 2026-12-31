// Writes the session record: segments, alerts and the 5 second trace.
// Times are seconds since the session started.

import Foundation

nonisolated struct EngineJournal: Sendable {
    private struct Window: Sendable {
        var sum = 0.0
        var count = 0
    }

    private(set) var record: SessionRecord
    private var windows: [Int: Window] = [:]
    /// Tilts that only count if a walk turns out to be too short to pause.
    private var held: [(time: TimeInterval, tilt: Double)] = []
    private var isDirty = true

    init(record: SessionRecord) {
        self.record = record
    }

    func date(_ time: TimeInterval) -> Date {
        record.start.addingTimeInterval(time)
    }

    /// `true` once after each change worth saving.
    mutating func takeChanges() -> Bool {
        defer { isDirty = false }
        return isDirty
    }

    mutating func update(threshold: Double, wait: Int) {
        guard record.thresholdDegrees != threshold || record.waitSeconds != wait else { return }
        record.thresholdDegrees = threshold
        record.waitSeconds = wait
        isDirty = true
    }

    // MARK: Segments

    mutating func measure(_ kind: SegmentKind, from start: TimeInterval, to end: TimeInterval) {
        guard end > start else { return }
        if let last = record.segments.indices.last,
           record.segments[last].kind == kind,
           abs(record.segments[last].end.timeIntervalSince(date(start))) < 0.001 {
            record.segments[last].end = date(end)
        } else {
            record.segments.append(SegmentRecord(kind: kind, start: date(start), end: date(end)))
            isDirty = true
        }
    }

    mutating func openPause(_ reason: PauseReason, at time: TimeInterval) {
        record.segments.append(SegmentRecord(kind: .paused, reason: reason, start: date(time), end: date(time)))
        isDirty = true
    }

    mutating func extendPause(to time: TimeInterval) {
        guard let last = record.segments.indices.last, record.segments[last].kind == .paused else { return }
        record.segments[last].end = max(record.segments[last].end, date(time))
    }

    /// Splits the running pause when its reason changes.
    mutating func changePause(to reason: PauseReason, at time: TimeInterval) {
        extendPause(to: time)
        guard record.segments.last?.reason != reason else { return }
        openPause(reason, at: time)
    }

    // MARK: Alerts

    mutating func add(_ alert: AlertRecord) {
        record.alerts.append(alert)
        isDirty = true
    }

    func alert(_ id: UUID) -> AlertRecord? {
        record.alerts.last { $0.id == id }
    }

    mutating func updateAlert(_ id: UUID, _ change: (inout AlertRecord) -> Void) {
        guard let index = record.alerts.lastIndex(where: { $0.id == id }) else { return }
        change(&record.alerts[index])
        isDirty = true
    }

    /// Saved with the next trace point, so it does not ask for a write on its own.
    mutating func raisePeak(_ id: UUID, to degrees: Double) {
        guard let index = record.alerts.lastIndex(where: { $0.id == id }) else { return }
        record.alerts[index].peakDegrees = max(record.alerts[index].peakDegrees, degrees)
    }

    // MARK: Trace

    mutating func addTilt(_ tilt: Double, at time: TimeInterval) {
        let index = Int(time / TraceCodec.interval)
        guard index >= record.trace.count else { return }
        windows[index, default: Window()].sum += tilt
        windows[index, default: Window()].count += 1
    }

    mutating func holdTilt(_ tilt: Double, at time: TimeInterval) {
        held.append((time, tilt))
    }

    mutating func releaseHeldTilts() {
        for entry in held {
            addTilt(entry.tilt, at: entry.time)
        }
        held.removeAll()
    }

    mutating func discardHeldTilts() {
        held.removeAll()
    }

    /// Writes every window that ends at or before `time`.
    mutating func flushTrace(upTo time: TimeInterval) {
        while Double(record.trace.count + 1) * TraceCodec.interval <= time + EngineTuning.timeTolerance {
            appendTracePoint()
        }
    }

    mutating func close(at time: TimeInterval, reason: SessionEndReason) {
        flushTrace(upTo: time)
        if Double(record.trace.count) * TraceCodec.interval < time - EngineTuning.timeTolerance {
            appendTracePoint()
        }
        record.end = date(time)
        record.endReason = reason
        isDirty = true
    }

    private mutating func appendTracePoint() {
        let window = windows.removeValue(forKey: record.trace.count)
        TraceCodec.append(window.map { $0.sum / Double($0.count) }, to: &record.trace)
        isDirty = true
    }
}
