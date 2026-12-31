// `SessionStore` backed by SwiftData, in a store file of its own.
// The 1.0 store (`default.store`) is never opened, migrated or deleted here.

import Foundation
import SwiftData

@MainActor
final class SwiftDataSessionStore: SessionStore {
    static var schema: Schema {
        Schema([StoredSession.self, StoredSegment.self, StoredAlert.self, StoredCalibration.self])
    }

    nonisolated static var defaultStoreURL: URL {
        URL.applicationSupportDirectory.appending(path: "AirAlign2.store")
    }

    private let container: ModelContainer
    private let context: ModelContext
    private let calendar: Calendar
    /// Only stamps the export.
    private let now: () -> Date

    init(
        container: ModelContainer,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = { Date() }
    ) {
        self.container = container
        context = ModelContext(container)
        context.autosaveEnabled = false
        self.calendar = calendar
        self.now = now
    }

    /// The store on disk.
    convenience init(url: URL = SwiftDataSessionStore.defaultStoreURL, calendar: Calendar = .autoupdatingCurrent) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let configuration = ModelConfiguration("AirAlign2", schema: Self.schema, url: url, cloudKitDatabase: .none)
        self.init(container: try ModelContainer(for: Self.schema, configurations: [configuration]), calendar: calendar)
    }

    /// Nothing is written to disk. For tests, and as a fallback if the file cannot be opened.
    static func inMemory(
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = { Date() }
    ) throws -> SwiftDataSessionStore {
        // A unique name keeps two in-memory stores apart.
        let configuration = ModelConfiguration(
            UUID().uuidString, schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: schema, configurations: [configuration])
        return SwiftDataSessionStore(container: container, calendar: calendar, now: now)
    }

    // MARK: Sessions

    /// A finished session with less measured time than `PostureRules.minimumSessionSeconds`
    /// is not kept, and what had been saved of it is removed.
    func save(_ session: SessionRecord) async throws {
        try commit {
            let stored = try storedSession(id: session.id)
            if Self.isTooShort(session) {
                if let stored { context.delete(stored) }
            } else if let stored {
                update(stored, with: session)
            } else {
                let stored = StoredSession(session)
                context.insert(stored)
                update(stored, with: session)
            }
        }
    }

    func session(id: UUID) async throws -> SessionRecord? {
        try storedSession(id: id)?.record
    }

    func deleteSession(id: UUID) async throws {
        try commit {
            if let stored = try storedSession(id: id) { context.delete(stored) }
        }
    }

    func sessionSummaries() async throws -> [SessionSummary] {
        let finished = FetchDescriptor<StoredSession>(
            predicate: #Predicate { $0.end != nil },
            sortBy: [SortDescriptor(\.start, order: .reverse)]
        )
        return try context.fetch(finished).map { SessionSummary($0.record) }
    }

    // MARK: Metrics

    func dayTotals(on date: Date) async throws -> DayTotals {
        let records = try records(overlapping: SessionMetrics.dayInterval(of: date, calendar: calendar))
        return SessionMetrics.dayTotals(of: records, on: date, calendar: calendar)
    }

    func weekGrid(endingOn date: Date) async throws -> WeekGrid {
        let records = try records(overlapping: SessionMetrics.weekInterval(endingOn: date, calendar: calendar))
        return SessionMetrics.weekGrid(of: records, endingOn: date, calendar: calendar)
    }

    func pattern(endingOn date: Date) async throws -> PatternFinding {
        let records = try records(overlapping: SessionMetrics.weekInterval(endingOn: date, calendar: calendar))
        return SessionMetrics.pattern(of: records, endingOn: date, calendar: calendar)
    }

    // MARK: Calibrations

    func save(_ calibration: CalibrationRecord) async throws {
        try commit {
            let id = calibration.id
            var descriptor = FetchDescriptor<StoredCalibration>(predicate: #Predicate { $0.id == id })
            descriptor.fetchLimit = 1
            // `id` is unique, so inserting replaces.
            if let existing = try context.fetch(descriptor).first { context.delete(existing) }
            context.insert(StoredCalibration(calibration))
        }
    }

    func latestCalibration() async throws -> CalibrationRecord? {
        var descriptor = FetchDescriptor<StoredCalibration>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first?.record
    }

    // MARK: All data

    func exportData() async throws -> Data {
        let sessions = try context.fetch(FetchDescriptor<StoredSession>(sortBy: [SortDescriptor(\.start)]))
        let calibrations = try context.fetch(FetchDescriptor<StoredCalibration>(sortBy: [SortDescriptor(\.date)]))
        return try ExportArchive(
            exportedAt: now(),
            sessions: sessions.map(\.record),
            calibrations: calibrations.map(\.record)
        ).encoded()
    }

    func deleteAllData() async throws {
        try commit {
            // One by one, so that the cascade to segments and alerts applies.
            for session in try context.fetch(FetchDescriptor<StoredSession>()) {
                context.delete(session)
            }
            for calibration in try context.fetch(FetchDescriptor<StoredCalibration>()) {
                context.delete(calibration)
            }
        }
    }

    @discardableResult
    func closeOrphanedSessions() async throws -> Int {
        var touched = 0
        try commit {
            let open = FetchDescriptor<StoredSession>(predicate: #Predicate { $0.end == nil })
            for stored in try context.fetch(open) {
                var record = stored.record
                record.end = record.lastKnownDate
                record.endReason = .appTerminated
                if Self.isTooShort(record) {
                    context.delete(stored)
                } else {
                    update(stored, with: record)
                }
                touched += 1
            }
        }
        return touched
    }

    // MARK: Helpers

    private static func isTooShort(_ session: SessionRecord) -> Bool {
        guard session.end != nil else { return false }
        // Paused time does not count, the same rule the engine applies.
        return session.measuredSeconds < PostureRules.minimumSessionSeconds
    }

    /// All or nothing.
    private func commit(_ changes: () throws -> Void) throws {
        do {
            try changes()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func storedSession(id: UUID) throws -> StoredSession? {
        var descriptor = FetchDescriptor<StoredSession>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func records(overlapping window: DateInterval) throws -> [SessionRecord] {
        let start = window.start
        let end = window.end
        let descriptor = FetchDescriptor<StoredSession>(
            predicate: #Predicate { $0.start < end && $0.lastKnownDate > start }
        )
        return try context.fetch(descriptor).map(\.record)
    }

    /// A running session is saved often, so only the rows that changed are rewritten.
    private func update(_ stored: StoredSession, with record: SessionRecord) {
        stored.start = record.start
        stored.end = record.end
        stored.lastKnownDate = record.lastKnownDate
        stored.endReason = record.endReason?.rawValue
        stored.thresholdDegrees = record.thresholdDegrees
        stored.waitSeconds = record.waitSeconds
        stored.trace = record.trace

        var oldSegments = Dictionary(stored.segments.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (position, segment) in record.segments.enumerated() {
            if let row = oldSegments.removeValue(forKey: segment.id) {
                guard row.position != position || row.record != segment else { continue }
                row.position = position
                row.kind = segment.kind.rawValue
                row.reason = segment.reason?.rawValue
                row.start = segment.start
                row.end = segment.end
            } else {
                let row = StoredSegment(segment, position: position)
                context.insert(row)
                row.session = stored
            }
        }
        oldSegments.values.forEach(context.delete)

        var oldAlerts = Dictionary(stored.alerts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (position, alert) in record.alerts.enumerated() {
            if let row = oldAlerts.removeValue(forKey: alert.id) {
                guard row.position != position || row.record != alert else { continue }
                row.position = position
                row.time = alert.time
                row.peakDegrees = alert.peakDegrees
                row.level = alert.level
                row.correctedAfter = alert.correctedAfter
                row.falseAlarm = alert.falseAlarm
            } else {
                let row = StoredAlert(alert, position: position)
                context.insert(row)
                row.session = stored
            }
        }
        oldAlerts.values.forEach(context.delete)
    }
}
