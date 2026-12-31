// Fixed calendar, dates and record builders for the persistence tests.

import Foundation
@testable import AirAlign

struct DataClock {
    let calendar: Calendar

    init(_ timeZone: String = "America/New_York") {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = TimeZone(identifier: timeZone)!
        self.calendar = calendar
    }

    /// A wall-clock time. The default day is Wednesday 2026-06-17.
    func date(_ month: Int = 6, _ day: Int = 17, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    /// A finished session whose segments follow each other from `start`, in minutes.
    func session(start: Date, _ spans: [(SegmentKind, Double)], alerts: [AlertRecord] = []) -> SessionRecord {
        var cursor = start
        let segments = spans.map { kind, minutes in
            let end = cursor.addingTimeInterval(minutes * 60)
            defer { cursor = end }
            return SegmentRecord(kind: kind, reason: kind == .paused ? .walking : nil, start: cursor, end: end)
        }
        return SessionRecord(
            start: start,
            end: cursor,
            endReason: .user,
            thresholdDegrees: 12,
            waitSeconds: 30,
            segments: segments,
            alerts: alerts
        )
    }

    /// `inRange` then `out` minutes, starting at `hour` on June `day`.
    func session(june day: Int, hour: Int, inRange: Double, out: Double = 0) -> SessionRecord {
        session(start: date(6, day, hour), [(.inRange, inRange), (.out, out)])
    }
}
