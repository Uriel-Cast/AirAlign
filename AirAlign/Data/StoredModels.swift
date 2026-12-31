// SwiftData models of the 2.0 store and their mapping to the contract records.
// Enums are stored as their raw strings so that an unknown value never stops a fetch.

import Foundation
import SwiftData

@Model
final class StoredSession {
    @Attribute(.unique) var id: UUID
    var start: Date
    var end: Date?
    /// `SessionRecord.lastKnownDate`, kept so that date ranges can be queried.
    var lastKnownDate: Date
    var endReason: String?
    var thresholdDegrees: Double
    var waitSeconds: Int
    var trace: Data
    @Relationship(deleteRule: .cascade, inverse: \StoredSegment.session)
    var segments: [StoredSegment] = []
    @Relationship(deleteRule: .cascade, inverse: \StoredAlert.session)
    var alerts: [StoredAlert] = []

    init(_ record: SessionRecord) {
        id = record.id
        start = record.start
        end = record.end
        lastKnownDate = record.lastKnownDate
        endReason = record.endReason?.rawValue
        thresholdDegrees = record.thresholdDegrees
        waitSeconds = record.waitSeconds
        trace = record.trace
    }

    var record: SessionRecord {
        SessionRecord(
            id: id,
            start: start,
            end: end,
            endReason: endReason.flatMap(SessionEndReason.init(rawValue:)),
            thresholdDegrees: thresholdDegrees,
            waitSeconds: waitSeconds,
            trace: trace,
            // Relationships are unordered.
            segments: segments.sorted { $0.position < $1.position }.map(\.record),
            alerts: alerts.sorted { $0.position < $1.position }.map(\.record)
        )
    }
}

@Model
final class StoredSegment {
    var id: UUID
    /// Index in `SessionRecord.segments`.
    var position: Int
    var kind: String
    var reason: String?
    var start: Date
    var end: Date
    var session: StoredSession?

    init(_ record: SegmentRecord, position: Int) {
        id = record.id
        self.position = position
        kind = record.kind.rawValue
        reason = record.reason?.rawValue
        start = record.start
        end = record.end
    }

    var record: SegmentRecord {
        SegmentRecord(
            id: id,
            // An unreadable kind counts neither for nor against the user.
            kind: SegmentKind(rawValue: kind) ?? .paused,
            reason: reason.flatMap(PauseReason.init(rawValue:)),
            start: start,
            end: end
        )
    }
}

@Model
final class StoredAlert {
    var id: UUID
    /// Index in `SessionRecord.alerts`.
    var position: Int
    var time: Date
    var peakDegrees: Double
    var level: Int
    var correctedAfter: Double?
    var falseAlarm: Bool
    var session: StoredSession?

    init(_ record: AlertRecord, position: Int) {
        id = record.id
        self.position = position
        time = record.time
        peakDegrees = record.peakDegrees
        level = record.level
        correctedAfter = record.correctedAfter
        falseAlarm = record.falseAlarm
    }

    var record: AlertRecord {
        AlertRecord(
            id: id,
            time: time,
            peakDegrees: peakDegrees,
            level: level,
            correctedAfter: correctedAfter,
            falseAlarm: falseAlarm
        )
    }
}

@Model
final class StoredCalibration {
    @Attribute(.unique) var id: UUID
    var date: Date
    var neutralPitch: Double
    var slumpedPitch: Double?
    var pitchSign: Double
    var thresholdDegrees: Int

    init(_ record: CalibrationRecord) {
        id = record.id
        date = record.date
        neutralPitch = record.neutralPitch
        slumpedPitch = record.slumpedPitch
        pitchSign = record.pitchSign
        thresholdDegrees = record.thresholdDegrees
    }

    var record: CalibrationRecord {
        CalibrationRecord(
            id: id,
            date: date,
            neutralPitch: neutralPitch,
            slumpedPitch: slumpedPitch,
            pitchSign: pitchSign,
            thresholdDegrees: thresholdDegrees
        )
    }
}
