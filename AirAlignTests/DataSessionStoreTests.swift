import Foundation
import SwiftData
import Testing
@testable import AirAlign

struct DataSessionStoreTests {
    private let clock = DataClock()

    private func makeStore() throws -> (SwiftDataSessionStore, ModelContainer) {
        let configuration = ModelConfiguration(
            UUID().uuidString, schema: SwiftDataSessionStore.schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: SwiftDataSessionStore.schema, configurations: [configuration])
        let exportedAt = clock.date(6, 18)
        return (SwiftDataSessionStore(container: container, calendar: clock.calendar, now: { exportedAt }), container)
    }

    private func count<Model: PersistentModel>(_ model: Model.Type, in container: ModelContainer) throws -> Int {
        try ModelContext(container).fetchCount(FetchDescriptor<Model>())
    }

    private func fullSession() -> SessionRecord {
        var record = clock.session(
            start: clock.date(6, 17, 10),
            [(.inRange, 10), (.out, 1), (.paused, 3), (.inRange, 5)],
            alerts: [
                AlertRecord(time: clock.date(6, 17, 10, 10), peakDegrees: 24, level: 2, correctedAfter: 5),
                AlertRecord(time: clock.date(6, 17, 10, 11), peakDegrees: 19, falseAlarm: true),
            ]
        )
        record.trace = TraceCodec.encode([4, nil, 12.4, -3])
        return record
    }

    /// The record as the engine saves it while the session runs.
    private func running(start: Date, minutes: Double) -> SessionRecord {
        var record = clock.session(start: start, [(.inRange, minutes)])
        record.end = nil
        record.endReason = nil
        return record
    }

    @Test func aSessionSurvivesTheRoundTrip() async throws {
        let (store, _) = try makeStore()
        let record = fullSession()

        try await store.save(record)

        #expect(try await store.session(id: record.id) == record)
        #expect(try await store.session(id: UUID()) == nil)
    }

    @Test func savingAgainReplacesById() async throws {
        let (store, container) = try makeStore()
        var record = fullSession()
        try await store.save(record)

        record.segments.remove(at: 1)
        record.segments[0].end = record.segments[0].end.addingTimeInterval(30)
        record.segments.append(SegmentRecord(kind: .out, start: record.end!, end: record.end!.addingTimeInterval(60)))
        record.end = record.segments.last?.end
        record.alerts.removeLast()
        record.alerts[0].correctedAfter = 9
        try await store.save(record)

        #expect(try await store.session(id: record.id) == record)
        #expect(try count(StoredSession.self, in: container) == 1)
        #expect(try count(StoredSegment.self, in: container) == 4)
        #expect(try count(StoredAlert.self, in: container) == 1)
    }

    @Test func deletingASessionRemovesItsRows() async throws {
        let (store, container) = try makeStore()
        let record = fullSession()
        try await store.save(record)

        try await store.deleteSession(id: record.id)

        #expect(try await store.session(id: record.id) == nil)
        #expect(try count(StoredSegment.self, in: container) == 0)
        #expect(try count(StoredAlert.self, in: container) == 0)
    }

    @Test func aFinishedSessionUnderSixtySecondsIsNotKept() async throws {
        let (store, container) = try makeStore()
        let start = clock.date(6, 17, 10)
        var record = running(start: start, minutes: 0.5)
        try await store.save(record)
        #expect(try await store.session(id: record.id) != nil)

        record.end = start.addingTimeInterval(59)
        try await store.save(record)

        #expect(try await store.session(id: record.id) == nil)
        #expect(try count(StoredSegment.self, in: container) == 0)

        let minute = clock.session(start: start, [(.inRange, 1)])
        try await store.save(minute)
        #expect(try await store.sessionSummaries().map(\.id) == [minute.id])
    }

    @Test func summariesListFinishedSessionsNewestFirst() async throws {
        let (store, _) = try makeStore()
        let older = clock.session(june: 16, hour: 9, inRange: 45, out: 15)
        let newer = clock.session(start: clock.date(6, 17, 9), [(.inRange, 30), (.paused, 10)])
        try await store.save(older)
        try await store.save(newer)
        try await store.save(running(start: clock.date(6, 17, 12), minutes: 5))

        let summaries = try await store.sessionSummaries()

        #expect(summaries == [SessionSummary(newer), SessionSummary(older)])
        #expect(summaries.last?.inRangeFraction == 0.75)
        #expect(summaries.first?.measuredSeconds == TimeInterval(30 * 60))
    }

    @Test func queriesUseTheCalendarTheStoreWasCreatedWith() async throws {
        let (store, _) = try makeStore()
        try await store.save(clock.session(start: clock.date(6, 10, 23), [(.inRange, 120)]))
        try await store.save(clock.session(june: 17, hour: 9, inRange: 30, out: 30))

        #expect(try await store.dayTotals(on: clock.date(6, 11, 12)).measuredSeconds == 3600)
        #expect(try await store.dayTotals(on: clock.date()) == DayTotals(measuredSeconds: 3600, inRangeSeconds: 1800))

        let grid = try await store.weekGrid(endingOn: clock.date())
        #expect(grid.days.count == 7)
        #expect(grid.days.last?.cells[1].level == .aLot)

        #expect(try await store.pattern(endingOn: clock.date()) == .insufficientData(qualifyingDays: 2))
    }

    @Test func orphanedSessionsAreClosedAtTheLastSavedMoment() async throws {
        let (store, _) = try makeStore()
        let finished = clock.session(june: 16, hour: 9, inRange: 30)
        let orphan = running(start: clock.date(6, 17, 9), minutes: 5)
        // Its trace reaches further than its only segment: 24 points are two minutes.
        var traced = running(start: clock.date(6, 17, 11), minutes: 1)
        traced.trace = TraceCodec.encode(Array(repeating: 3, count: 24))
        for record in [finished, orphan, traced] {
            try await store.save(record)
        }

        #expect(try await store.closeOrphanedSessions() == 2)

        let closed = try await store.session(id: orphan.id)
        #expect(closed?.end == clock.date(6, 17, 9, 5))
        #expect(closed?.endReason == .appTerminated)
        #expect(try await store.session(id: traced.id)?.end == clock.date(6, 17, 11, 2))
        #expect(try await store.session(id: finished.id) == finished)
        #expect(try await store.closeOrphanedSessions() == 0)
    }

    @Test func shortOrphanedSessionsAreDeleted() async throws {
        let (store, container) = try makeStore()
        let orphan = running(start: clock.date(6, 17, 9), minutes: 0.5)
        try await store.save(orphan)

        #expect(try await store.closeOrphanedSessions() == 1)

        #expect(try await store.session(id: orphan.id) == nil)
        #expect(try count(StoredSegment.self, in: container) == 0)
    }

    @Test func orphansWithoutAMeasuredMinuteAreDeletedHoweverLongThePause() async throws {
        let (store, container) = try makeStore()
        var orphan = clock.session(start: clock.date(6, 17, 9), [(.inRange, 0.5), (.paused, 8)])
        orphan.end = nil
        orphan.endReason = nil
        try await store.save(orphan)

        #expect(try await store.closeOrphanedSessions() == 1)

        #expect(try count(StoredSession.self, in: container) == 0)
    }

    @Test func latestCalibrationIsTheNewestByDate() async throws {
        let (store, container) = try makeStore()
        #expect(try await store.latestCalibration() == nil)

        var newer = CalibrationRecord(
            date: clock.date(6, 17), neutralPitch: 2, slumpedPitch: -20, pitchSign: -1, thresholdDegrees: 12
        )
        let older = CalibrationRecord(
            date: clock.date(6, 10), neutralPitch: 1, slumpedPitch: nil, pitchSign: 1, thresholdDegrees: 14
        )
        try await store.save(newer)
        try await store.save(older)
        #expect(try await store.latestCalibration() == newer)

        newer.thresholdDegrees = 15
        try await store.save(newer)
        #expect(try await store.latestCalibration() == newer)
        #expect(try count(StoredCalibration.self, in: container) == 2)
    }

    @Test func exportContainsEverything() async throws {
        let (store, _) = try makeStore()
        let later = fullSession()
        let earlier = clock.session(june: 1, hour: 9, inRange: 30)
        let calibration = CalibrationRecord(
            date: clock.date(6, 1), neutralPitch: 0, slumpedPitch: -20, pitchSign: -1, thresholdDegrees: 11
        )
        try await store.save(later)
        try await store.save(earlier)
        try await store.save(calibration)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(ExportArchive.self, from: try await store.exportData())

        #expect(archive == ExportArchive(
            exportedAt: clock.date(6, 18), sessions: [earlier, later], calibrations: [calibration]
        ))
    }

    @Test func deleteAllLeavesNothing() async throws {
        let (store, container) = try makeStore()
        try await store.save(fullSession())
        try await store.save(running(start: clock.date(6, 17, 12), minutes: 5))
        try await store.save(CalibrationRecord.fallback)

        try await store.deleteAllData()

        #expect(try await store.sessionSummaries().isEmpty)
        #expect(try await store.latestCalibration() == nil)
        #expect(try count(StoredSession.self, in: container) == 0)
        #expect(try count(StoredSegment.self, in: container) == 0)
        #expect(try count(StoredAlert.self, in: container) == 0)
    }

    @Test func dataIsKeptOnDiskBesideTheOldStore() async throws {
        let folder = URL.temporaryDirectory.appending(path: "DataSessionStoreTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        // Stands for the 1.0 store, which must be left exactly as it was.
        let oldStore = folder.appending(path: "default.store")
        let oldBytes = Data("AirAlign 1.0 data".utf8)
        try oldBytes.write(to: oldStore)

        let url = folder.appending(path: SwiftDataSessionStore.defaultStoreURL.lastPathComponent)
        #expect(url.lastPathComponent != "default.store")
        let record = fullSession()
        try await SwiftDataSessionStore(url: url, calendar: clock.calendar).save(record)

        let reopened = try SwiftDataSessionStore(url: url, calendar: clock.calendar)
        #expect(try await reopened.session(id: record.id) == record)

        try await reopened.deleteAllData()
        #expect(try Data(contentsOf: oldStore) == oldBytes)
    }
}
