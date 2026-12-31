// What the record screen shows, read from the store.

import Foundation
import Observation

@MainActor
@Observable
final class RecordModel {
    private(set) var sessions: [SessionSummary] = []
    private(set) var grid: WeekGrid?
    private(set) var pattern: PatternFinding?
    /// `false` until the first read ends, so nothing flashes as empty.
    private(set) var isLoaded = false
    private(set) var hasFailed = false

    func load(from store: any SessionStore, now: Date = .now) async {
        do {
            let sessions = try await store.sessionSummaries()
            let grid = try await store.weekGrid(endingOn: now)
            let pattern = try await store.pattern(endingOn: now)
            self.sessions = sessions
            self.grid = grid
            self.pattern = pattern
            hasFailed = false
        } catch {
            hasFailed = true
        }
        isLoaded = true
    }

    func delete(_ id: UUID, from store: any SessionStore, now: Date = .now) async {
        do {
            try await store.deleteSession(id: id)
        } catch {
            hasFailed = true
            return
        }
        await load(from: store, now: now)
    }
}
