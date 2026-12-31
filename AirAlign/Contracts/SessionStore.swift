// Persistence contract and the query results the Record screen and summary draw.

import Foundation

/// A row of the session list.
nonisolated struct SessionSummary: Identifiable, Sendable, Equatable {
    var id: UUID
    var start: Date
    var end: Date
    var measuredSeconds: TimeInterval
    var inRangeFraction: Double?

    var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }

    init(id: UUID, start: Date, end: Date, measuredSeconds: TimeInterval, inRangeFraction: Double?) {
        self.id = id
        self.start = start
        self.end = end
        self.measuredSeconds = measuredSeconds
        self.inRangeFraction = inRangeFraction
    }

    init(_ record: SessionRecord) {
        self.init(
            id: record.id,
            start: record.start,
            end: record.lastKnownDate,
            measuredSeconds: record.measuredSeconds,
            inRangeFraction: record.inRangeFraction
        )
    }
}

nonisolated struct DayTotals: Sendable, Equatable {
    var measuredSeconds: TimeInterval
    var inRangeSeconds: TimeInterval

    init(measuredSeconds: TimeInterval = 0, inRangeSeconds: TimeInterval = 0) {
        self.measuredSeconds = measuredSeconds
        self.inRangeSeconds = inRangeSeconds
    }

    var inRangeFraction: Double? {
        measuredSeconds > 0 ? inRangeSeconds / measuredSeconds : nil
    }
}

/// How much of an hour was out of range.
nonisolated enum OutLevel: Int, Sendable, Equatable, Comparable, CaseIterable {
    /// Under 5 %.
    case hardly
    /// 5 % to under 15 %.
    case some
    /// 15 % to 30 %.
    case quiteABit
    /// Over 30 %. Drawn with a stripe besides the color.
    case aLot

    init(outFraction: Double) {
        switch outFraction {
        case ..<0.05: self = .hardly
        case ..<0.15: self = .some
        case ...0.30: self = .quiteABit
        default: self = .aLot
        }
    }

    static func < (lhs: OutLevel, rhs: OutLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// The last 7 days by hour.
nonisolated struct WeekGrid: Sendable, Equatable {
    static let dayCount = 7
    /// Columns: the hour starting at 8 up to the hour starting at 19.
    static let hours = 8..<20
    /// Cells with less measured time show a dot.
    static let minimumCellSeconds: TimeInterval = 600

    nonisolated struct Cell: Sendable, Equatable {
        var hour: Int
        var measuredSeconds: TimeInterval
        var outSeconds: TimeInterval

        init(hour: Int, measuredSeconds: TimeInterval = 0, outSeconds: TimeInterval = 0) {
            self.hour = hour
            self.measuredSeconds = measuredSeconds
            self.outSeconds = outSeconds
        }

        /// `nil` under `WeekGrid.minimumCellSeconds`.
        var outFraction: Double? {
            measuredSeconds >= WeekGrid.minimumCellSeconds ? outSeconds / measuredSeconds : nil
        }

        var level: OutLevel? { outFraction.map(OutLevel.init(outFraction:)) }
    }

    nonisolated struct Day: Sendable, Equatable {
        /// Start of the day.
        var date: Date
        /// One per element of `WeekGrid.hours`, in order.
        var cells: [Cell]

        init(date: Date, cells: [Cell]) {
            self.date = date
            self.cells = cells
        }
    }

    /// `dayCount` days, oldest first; the last one is the requested date.
    var days: [Day]

    init(days: [Day]) {
        self.days = days
    }
}

/// "You drop from 16 to 18."
nonisolated struct PosturePattern: Sendable, Equatable {
    /// The two-hour band, `startHour` to `endHour`.
    var startHour: Int
    var endHour: Int
    /// `Calendar` weekday numbers (1 = Sunday) where the band is above average, worst first.
    var weekdays: [Int]

    init(startHour: Int, endHour: Int, weekdays: [Int]) {
        self.startHour = startHour
        self.endHour = endHour
        self.weekdays = weekdays
    }
}

/// The result of the pattern query over the last 7 days.
nonisolated enum PatternFinding: Sendable, Equatable {
    /// Fewer than `minimumDays` days with `minimumDaySeconds` measured.
    case insufficientData(qualifyingDays: Int)
    /// Enough data, but no band is `margin` or more below the average.
    case noClearBand
    case pattern(PosturePattern)

    static let minimumDays = 5
    static let minimumDaySeconds: TimeInterval = 20 * 60
    static let margin = 0.05
}

nonisolated struct ExportArchive: Sendable, Equatable, Codable {
    var version: Int
    var exportedAt: Date
    var sessions: [SessionRecord]
    var calibrations: [CalibrationRecord]

    init(version: Int = 1, exportedAt: Date, sessions: [SessionRecord], calibrations: [CalibrationRecord]) {
        self.version = version
        self.exportedAt = exportedAt
        self.sessions = sessions
        self.calibrations = calibrations
    }

    /// The export format: JSON with ISO 8601 dates.
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}

/// Stores sessions and calibrations. Settings live in `SettingsStore`.
/// Day boundaries and hours follow the calendar the implementation was created with.
@MainActor
protocol SessionStore: AnyObject {
    /// Inserts or replaces by `id`, segments and alerts included.
    func save(_ session: SessionRecord) async throws
    func session(id: UUID) async throws -> SessionRecord?
    func deleteSession(id: UUID) async throws
    /// Finished sessions, newest first.
    func sessionSummaries() async throws -> [SessionSummary]
    /// Totals of the day containing `date`, weighted by time.
    func dayTotals(on date: Date) async throws -> DayTotals
    /// The 7 days ending on the day of `date`.
    func weekGrid(endingOn date: Date) async throws -> WeekGrid
    /// The pattern over those same 7 days.
    func pattern(endingOn date: Date) async throws -> PatternFinding
    func save(_ calibration: CalibrationRecord) async throws
    func latestCalibration() async throws -> CalibrationRecord?
    /// `ExportArchive.encoded()` of everything.
    func exportData() async throws -> Data
    /// Deletes sessions and calibrations.
    func deleteAllData() async throws
    /// Call at launch. Closes sessions left without `end` at `lastKnownDate` with
    /// `.appTerminated`, and deletes those under 60 s. Returns how many it touched.
    @discardableResult
    func closeOrphanedSessions() async throws -> Int
}
