import Foundation
import Observation

/// Sessions are real values in memory. The week grid and the pattern are canned
/// (computing them is the persistence package's job).
@MainActor
final class PreviewSessionStore: SessionStore {
    private var sessions: [UUID: SessionRecord]
    private var calibration: CalibrationRecord?

    init(sessions: [SessionRecord] = PreviewData.sessions, calibration: CalibrationRecord? = PreviewData.calibration) {
        self.sessions = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) })
        self.calibration = calibration
    }

    func save(_ session: SessionRecord) async throws { sessions[session.id] = session }
    func session(id: UUID) async throws -> SessionRecord? { sessions[id] }
    func deleteSession(id: UUID) async throws { sessions[id] = nil }

    func sessionSummaries() async throws -> [SessionSummary] {
        sessions.values.filter { $0.end != nil }.sorted { $0.start > $1.start }.map(SessionSummary.init)
    }

    func dayTotals(on date: Date) async throws -> DayTotals {
        sessions.isEmpty ? DayTotals() : DayTotals(measuredSeconds: 100 * 60, inRangeSeconds: 86 * 60)
    }

    func weekGrid(endingOn date: Date) async throws -> WeekGrid {
        PreviewData.weekGrid(endingOn: date, isEmpty: sessions.isEmpty)
    }

    func pattern(endingOn date: Date) async throws -> PatternFinding {
        guard !sessions.isEmpty else { return .insufficientData(qualifyingDays: 0) }
        // Tuesday and Thursday.
        return .pattern(PosturePattern(startHour: 16, endHour: 18, weekdays: [3, 5]))
    }

    func save(_ calibration: CalibrationRecord) async throws { self.calibration = calibration }
    func latestCalibration() async throws -> CalibrationRecord? { calibration }

    func exportData() async throws -> Data {
        try ExportArchive(
            exportedAt: Date(),
            sessions: sessions.values.sorted { $0.start < $1.start },
            calibrations: calibration.map { [$0] } ?? []
        ).encoded()
    }

    func deleteAllData() async throws {
        sessions = [:]
        calibration = nil
    }

    func closeOrphanedSessions() async throws -> Int { 0 }
}

@MainActor
@Observable
final class PreviewSettingsStore: SettingsStore {
    var settings: AppSettings

    init(settings: AppSettings = AppSettings(hasCompletedOnboarding: true)) {
        self.settings = settings
    }
}
