import Foundation

/// The example data of the design screens.
nonisolated enum PreviewData {
    static let summarySessionID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    /// Today 10:02 to 10:47: 42 measured minutes, about 5 out, three alerts, a 3 minute pause.
    static let summarySession: SessionRecord = {
        let start = today(hour: 10, minute: 2)
        func at(_ minute: Double) -> Date { start.addingTimeInterval(minute * 60) }

        // (minute of the peak, peak degrees, seconds to correct)
        let peaks: [(Double, Double, TimeInterval)] = [(12, 24, 5), (27, 21, 9), (40, 19, 4)]
        let points: [Double?] = (0..<Int(45 * 60 / TraceCodec.interval)).map { index in
            let minute = Double(index) * TraceCodec.interval / 60
            if minute >= 19, minute < 22 { return nil }
            var angle = 5 + 2.4 * sin(minute * 0.9) + 1.6 * sin(minute * 2.3 + 1)
            for (peakMinute, peak, _) in peaks {
                angle += (peak - 5) * exp(-pow((minute - peakMinute) / 1.1, 2))
            }
            return max(0, angle)
        }

        let spans: [(SegmentKind, Double, Double)] = [
            (.inRange, 0, 11), (.out, 11, 13), (.inRange, 13, 19), (.paused, 19, 22),
            (.inRange, 22, 26), (.out, 26, 28), (.inRange, 28, 39.5), (.out, 39.5, 40.5), (.inRange, 40.5, 45),
        ]
        return SessionRecord(
            id: summarySessionID,
            start: start,
            end: at(45),
            endReason: .user,
            thresholdDegrees: 12,
            waitSeconds: 30,
            trace: TraceCodec.encode(points),
            segments: spans.map { kind, from, to in
                SegmentRecord(kind: kind, reason: kind == .paused ? .airPodsRemoved : nil, start: at(from), end: at(to))
            },
            alerts: peaks.map { minute, peak, correction in
                AlertRecord(time: at(minute), peakDegrees: peak, correctedAfter: correction)
            }
        )
    }()

    static let sessions: [SessionRecord] = [
        summarySession,
        session(start: today(hour: 8, minute: 30), minutes: 58, outMinutes: 9),
        session(start: today(hour: 16, minute: 10, daysAgo: 1), minutes: 72, outMinutes: 15),
    ]

    static let calibration = CalibrationRecord(
        date: today(hour: 9, minute: 0),
        neutralPitch: 0,
        slumpedPitch: -22,
        pitchSign: -1,
        thresholdDegrees: 12
    )

    static func weekGrid(endingOn date: Date, isEmpty: Bool, calendar: Calendar = .current) -> WeekGrid {
        // One string per day, oldest first, one character per hour from 8 to 19.
        // "." is too little data, 0...3 the level from hardly to a lot.
        let rows = [".01..021 3.1.", "............", "............", "..00.00.3.11", ".1110.0033 0.", "..0.21 10.310", "2..1010033 0."]
        let outFractions: [Character: Double] = ["0": 0.02, "1": 0.10, "2": 0.22, "3": 0.42]
        let lastDay = calendar.startOfDay(for: date)
        let days = rows.enumerated().map { index, row in
            let levels = Array(row.filter { $0 != " " })
            let cells = WeekGrid.hours.enumerated().map { column, hour in
                guard !isEmpty, column < levels.count, let fraction = outFractions[levels[column]] else {
                    return WeekGrid.Cell(hour: hour)
                }
                return WeekGrid.Cell(hour: hour, measuredSeconds: 3000, outSeconds: 3000 * fraction)
            }
            let day = calendar.date(byAdding: .day, value: index - (rows.count - 1), to: lastDay) ?? lastDay
            return WeekGrid.Day(date: day, cells: cells)
        }
        return WeekGrid(days: days)
    }

    private static func session(start: Date, minutes: Double, outMinutes: Double) -> SessionRecord {
        let out = start.addingTimeInterval((minutes - outMinutes) * 60)
        let end = start.addingTimeInterval(minutes * 60)
        return SessionRecord(
            start: start,
            end: end,
            endReason: .user,
            thresholdDegrees: 12,
            waitSeconds: 30,
            trace: TraceCodec.encode((0..<Int(minutes * 12)).map { 6 + 3 * sin(Double($0) / 9) }),
            segments: [
                SegmentRecord(kind: .inRange, start: start, end: out),
                SegmentRecord(kind: .out, start: out, end: end),
            ]
        )
    }

    private static func today(hour: Int, minute: Int, daysAgo: Int = 0) -> Date {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }
}
