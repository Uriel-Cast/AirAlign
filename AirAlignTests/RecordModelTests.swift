import Foundation
import Testing
@testable import AirAlign

@MainActor
struct RecordModelTests {
    private func session(at start: Date, minutes: Double) -> SessionRecord {
        let end = start.addingTimeInterval(minutes * 60)
        return SessionRecord(
            start: start,
            end: end,
            endReason: .user,
            thresholdDegrees: 12,
            waitSeconds: 30,
            segments: [SegmentRecord(kind: .inRange, start: start, end: end)]
        )
    }

    @Test func readsSessionsGridAndPattern() async throws {
        let store = try SwiftDataSessionStore.inMemory()
        let now = Date()
        try await store.save(session(at: now.addingTimeInterval(-3600), minutes: 30))
        let model = RecordModel()
        #expect(!model.isLoaded)

        await model.load(from: store, now: now)

        #expect(model.isLoaded)
        #expect(!model.hasFailed)
        #expect(model.sessions.count == 1)
        #expect(model.grid?.days.count == WeekGrid.dayCount)
        #expect(model.pattern != nil)
    }

    @Test func deletingReadsAgain() async throws {
        let store = try SwiftDataSessionStore.inMemory()
        let now = Date()
        let old = session(at: now.addingTimeInterval(-7200), minutes: 20)
        let recent = session(at: now.addingTimeInterval(-3600), minutes: 20)
        try await store.save(old)
        try await store.save(recent)
        let model = RecordModel()
        await model.load(from: store, now: now)

        await model.delete(recent.id, from: store, now: now)

        #expect(model.sessions.map(\.id) == [old.id])
        #expect(try await store.session(id: recent.id) == nil)
    }
}
