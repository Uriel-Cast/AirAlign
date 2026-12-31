import Foundation
import Testing
@testable import AirAlign

@MainActor
struct RecordTextTests {
    private func english() -> LanguageStore {
        let defaults = UserDefaults(suiteName: "RecordTextTests.\(UUID().uuidString)")!
        let store = LanguageStore(defaults: defaults, preferredLanguages: ["en-GB"])
        store.language = .en
        return store
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    private func date(day: Int, hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
    }

    private func headline(_ pattern: PatternFinding, hasSessions: Bool = true) -> RecordHeadline {
        RecordText.headline(pattern: pattern, hasSessions: hasSessions, language: english(), calendar: calendar)
    }

    @Test func namesTheBandAndItsDays() throws {
        let language = english()
        let result = headline(.pattern(PosturePattern(startHour: 16, endHour: 18, weekdays: [3, 5])))

        let start = RecordText.hour(16, language: language, calendar: calendar)
        let end = RecordText.hour(18, language: language, calendar: calendar)
        #expect(result.title == "You drop from \(start) to \(end)")
        let message = try #require(result.message)
        #expect(message.hasPrefix("Mostly on Tuesday"))
        #expect(message.contains("Thursday"))
    }

    @Test func namesThreeDaysAtMost() throws {
        let result = headline(.pattern(PosturePattern(startHour: 9, endHour: 11, weekdays: [2, 3, 4, 5, 6])))

        let message = try #require(result.message)
        #expect(message.contains("Wednesday"))
        #expect(!message.contains("Thursday"))
    }

    @Test func aBandWithoutDaysNamesNone() {
        let result = headline(.pattern(PosturePattern(startHour: 9, endHour: 11, weekdays: [])))

        #expect(result.message == "Over the last 7 days.")
    }

    @Test func saysWhenThereIsNoPatternYet() {
        let result = headline(.insufficientData(qualifyingDays: 2))

        #expect(result.title == "No pattern yet")
        #expect(result.message == "It shows up after 5 days with at least 20 minutes.")
    }

    @Test func saysWhenNoTimeStandsOut() {
        #expect(headline(.noClearBand).title == "No clear time")
    }

    @Test func withoutSessionsItOnlyExplains() {
        let result = headline(.insufficientData(qualifyingDays: 0), hasSessions: false)

        #expect(result.message == "Your sessions show up here after the first one.")
    }

    @Test func sessionsAreNamedByHowLongAgo() {
        let language = english()
        let now = date(day: 10, hour: 18)
        func title(day: Int) -> String {
            RecordText.sessionTitle(start: date(day: day), now: now, language: language, calendar: calendar)
        }

        #expect(title(day: 10).hasPrefix("Today, "))
        #expect(title(day: 9).hasPrefix("Yesterday, "))
        #expect(!title(day: 7).hasPrefix("Today"))
        #expect(!title(day: 7).hasPrefix("Yesterday"))
    }

    @Test func sessionValueIsMeasuredTimeAndShareInRange() {
        let language = english()
        let session = SessionSummary(
            id: UUID(), start: date(day: 10), end: date(day: 10, hour: 12),
            measuredSeconds: 72 * 60, inRangeFraction: 0.79
        )
        let unmeasured = SessionSummary(
            id: UUID(), start: date(day: 10), end: date(day: 10, hour: 12),
            measuredSeconds: 0, inRangeFraction: nil
        )

        #expect(RecordText.sessionValue(session, language: language) == "1 h 12 min, \(language.percent(0.79))")
        #expect(RecordText.spokenSessionValue(session, language: language).hasSuffix("in your range"))
        #expect(RecordText.sessionValue(unmeasured, language: language) == "0 min")
    }

    @Test func aDayIsReadHourByHour() {
        let language = english()
        let day = WeekGrid.Day(date: date(day: 10), cells: [
            WeekGrid.Cell(hour: 8),
            WeekGrid.Cell(hour: 9, measuredSeconds: 1200, outSeconds: 0),
            WeekGrid.Cell(hour: 16, measuredSeconds: 1200, outSeconds: 600),
        ])

        let nine = RecordText.hour(9, language: language, calendar: calendar)
        let four = RecordText.hour(16, language: language, calendar: calendar)
        #expect(RecordText.daySummary(day, language: language, calendar: calendar)
            == "\(nine): hardly any, \(four): a lot")
    }

    @Test func aDayWithoutDataSaysSo() {
        let day = WeekGrid.Day(date: date(day: 10), cells: [WeekGrid.Cell(hour: 8)])

        #expect(RecordText.daySummary(day, language: english(), calendar: calendar) == "not enough data")
    }
}
