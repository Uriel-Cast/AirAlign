// Plain values that cross the persistence boundary.

import Foundation

nonisolated enum SegmentKind: String, Sendable, Equatable, Codable {
    case inRange
    case out
    case paused
}

nonisolated struct SegmentRecord: Identifiable, Sendable, Equatable, Codable {
    var id: UUID
    var kind: SegmentKind
    /// Only for `paused`.
    var reason: PauseReason?
    var start: Date
    var end: Date

    init(id: UUID = UUID(), kind: SegmentKind, reason: PauseReason? = nil, start: Date, end: Date) {
        self.id = id
        self.kind = kind
        self.reason = reason
        self.start = start
        self.end = end
    }

    var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
}

/// One alert cycle: the first sound and, if it came, its repeat.
nonisolated struct AlertRecord: Identifiable, Sendable, Equatable, Codable {
    var id: UUID
    /// When the first sound played.
    var time: Date
    var peakDegrees: Double
    /// 1, or 2 when it repeated.
    var level: Int
    /// Seconds from `time` to the correction; `nil` if the session ended first.
    /// Over 120 counts as not corrected.
    var correctedAfter: TimeInterval?
    var falseAlarm: Bool

    static let correctionLimit: TimeInterval = 120

    init(
        id: UUID = UUID(),
        time: Date,
        peakDegrees: Double,
        level: Int = 1,
        correctedAfter: TimeInterval? = nil,
        falseAlarm: Bool = false
    ) {
        self.id = id
        self.time = time
        self.peakDegrees = peakDegrees
        self.level = level
        self.correctedAfter = correctedAfter
        self.falseAlarm = falseAlarm
    }
}

/// The stored angle trace: one signed byte per 5 seconds, holding the mean tilt.
/// Byte `i` covers `[start + 5i, start + 5i + 5)`, pauses included, so it lines up
/// with the clock. Windows without measurement hold `noData`.
nonisolated enum TraceCodec {
    static let interval: TimeInterval = 5
    static let noData = Int8.min

    static func append(_ degrees: Double?, to data: inout Data) {
        let value: Int8 = degrees.map { Int8(max(-127, min(127, $0.rounded()))) } ?? noData
        data.append(UInt8(bitPattern: value))
    }

    static func encode(_ points: [Double?]) -> Data {
        var data = Data()
        for point in points {
            append(point, to: &data)
        }
        return data
    }

    static func decode(_ data: Data) -> [Double?] {
        data.map { byte in
            let value = Int8(bitPattern: byte)
            return value == noData ? nil : Double(value)
        }
    }
}

nonisolated struct SessionRecord: Identifiable, Sendable, Equatable, Codable {
    var id: UUID
    var start: Date
    /// `nil` while the session is running.
    var end: Date?
    var endReason: SessionEndReason?
    var thresholdDegrees: Double
    var waitSeconds: Int
    /// See `TraceCodec`.
    var trace: Data
    /// In time order. Centering leaves gaps.
    var segments: [SegmentRecord]
    var alerts: [AlertRecord]

    init(
        id: UUID = UUID(),
        start: Date,
        end: Date? = nil,
        endReason: SessionEndReason? = nil,
        thresholdDegrees: Double,
        waitSeconds: Int,
        trace: Data = Data(),
        segments: [SegmentRecord] = [],
        alerts: [AlertRecord] = []
    ) {
        self.id = id
        self.start = start
        self.end = end
        self.endReason = endReason
        self.thresholdDegrees = thresholdDegrees
        self.waitSeconds = waitSeconds
        self.trace = trace
        self.segments = segments
        self.alerts = alerts
    }

    func seconds(_ kind: SegmentKind) -> TimeInterval {
        segments.reduce(0) { $1.kind == kind ? $0 + $1.duration : $0 }
    }

    var inRangeSeconds: TimeInterval { seconds(.inRange) }
    var outSeconds: TimeInterval { seconds(.out) }
    var pausedSeconds: TimeInterval { seconds(.paused) }
    /// In range plus out. Pauses never count.
    var measuredSeconds: TimeInterval { inRangeSeconds + outSeconds }
    /// `nil` when nothing was measured.
    var inRangeFraction: Double? {
        measuredSeconds > 0 ? inRangeSeconds / measuredSeconds : nil
    }

    /// The end, or for a running session the last saved moment.
    var lastKnownDate: Date {
        end ?? max(
            segments.map(\.end).max() ?? start,
            start.addingTimeInterval(Double(trace.count) * TraceCodec.interval)
        )
    }
}

nonisolated struct CalibrationRecord: Identifiable, Sendable, Equatable, Codable {
    var id: UUID
    var date: Date
    var neutralPitch: Double
    var slumpedPitch: Double?
    var pitchSign: Double
    /// The line proposed by this calibration. The line in use is `AppSettings.thresholdDegrees`.
    var thresholdDegrees: Int

    init(
        id: UUID = UUID(),
        date: Date,
        neutralPitch: Double,
        slumpedPitch: Double?,
        pitchSign: Double,
        thresholdDegrees: Int
    ) {
        self.id = id
        self.date = date
        self.neutralPitch = neutralPitch
        self.slumpedPitch = slumpedPitch
        self.pitchSign = pitchSign
        self.thresholdDegrees = thresholdDegrees
    }

    init(result: CalibrationResult, date: Date) {
        self.init(
            date: date,
            neutralPitch: result.neutralPitch,
            slumpedPitch: result.slumpedPitch,
            pitchSign: result.pitchSign,
            thresholdDegrees: result.thresholdDegrees
        )
    }

    var slumpDegrees: Double? { slumpedPitch.map { abs($0 - neutralPitch) } }

    /// Used when nothing was calibrated (and by the demo).
    static let fallback = CalibrationRecord(
        date: .distantPast,
        neutralPitch: 0,
        slumpedPitch: nil,
        pitchSign: -1,
        thresholdDegrees: PostureRules.defaultThresholdDegrees
    )
}
