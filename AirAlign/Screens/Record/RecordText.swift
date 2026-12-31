// The sentences of the record: headline, rows and what VoiceOver says of the grid.

import Foundation

nonisolated struct RecordHeadline: Sendable, Equatable {
    var title: String
    var message: String?
}

extension OutLevel {
    var titleKey: String.LocalizationValue {
        switch self {
        case .hardly: "hardly any"
        case .some: "some"
        case .quiteABit: "quite a bit"
        case .aLot: "a lot"
        }
    }
}

enum RecordText {
    /// The most days the headline names.
    static let namedDays = 3

    static func headline(
        pattern: PatternFinding,
        hasSessions: Bool,
        language: LanguageStore,
        calendar: Calendar = .current
    ) -> RecordHeadline {
        guard hasSessions else {
            return RecordHeadline(
                title: language.string("Nothing yet"),
                message: language.string("Your sessions show up here after the first one.")
            )
        }
        switch pattern {
        case .insufficientData:
            return RecordHeadline(
                title: language.string("No pattern yet"),
                message: language.string("It shows up after 5 days with at least 20 minutes.")
            )
        case .noClearBand:
            return RecordHeadline(
                title: language.string("No clear time"),
                message: language.string("No two hours stand out over the last 7 days.")
            )
        case .pattern(let found):
            let start = hour(found.startHour, language: language, calendar: calendar)
            let end = hour(found.endHour, language: language, calendar: calendar)
            let days = found.weekdays.prefix(namedDays).map { weekdayName($0, language: language) }
            let message = days.isEmpty
                ? language.string("Over the last 7 days.")
                : language.string(
                    "Mostly on \(days.formatted(.list(type: .and).locale(language.locale))). Over the last 7 days."
                )
            return RecordHeadline(title: language.string("You drop from \(start) to \(end)"), message: message)
        }
    }

    /// "16", or "4 PM" where the clock has twelve hours.
    static func hour(_ hour: Int, language: LanguageStore, calendar: Calendar = .current) -> String {
        format(hour: hour, style: .dateTime.hour(), language: language, calendar: calendar)
    }

    /// The column number under the grid, without AM or PM.
    static func columnHour(_ hour: Int, language: LanguageStore, calendar: Calendar = .current) -> String {
        format(hour: hour, style: .dateTime.hour(.defaultDigits(amPM: .omitted)), language: language, calendar: calendar)
    }

    private static func format(
        hour: Int,
        style: Date.FormatStyle,
        language: LanguageStore,
        calendar: Calendar
    ) -> String {
        var style = style.locale(language.locale)
        style.timeZone = calendar.timeZone
        // A day without clock changes.
        let day = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        let date = calendar.date(bySettingHour: hour % 24, minute: 0, second: 0, of: day) ?? day
        return date.formatted(style)
    }

    /// `weekday` as `Calendar` numbers it, 1 is Sunday.
    static func weekdayName(_ weekday: Int, language: LanguageStore) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = language.locale
        let names = calendar.standaloneWeekdaySymbols
        return names[min(names.count - 1, max(0, weekday - 1))]
    }

    static func sessionTitle(
        start: Date,
        now: Date,
        language: LanguageStore,
        calendar: Calendar = .current
    ) -> String {
        let time = language.time(start)
        if calendar.isDate(start, inSameDayAs: now) {
            return language.string("Today, \(time)")
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(start, inSameDayAs: yesterday) {
            return language.string("Yesterday, \(time)")
        }
        let day = start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(language.locale))
        return "\(day), \(time)"
    }

    /// "42 min, 88 %": measured time and the share of it in range.
    static func sessionValue(_ session: SessionSummary, language: LanguageStore) -> String {
        let duration = language.duration(session.measuredSeconds)
        guard let fraction = session.inRangeFraction else { return duration }
        return "\(duration), \(language.percent(fraction))"
    }

    /// The share of the value that VoiceOver needs spelled out.
    static func spokenSessionValue(_ session: SessionSummary, language: LanguageStore) -> String {
        let duration = language.duration(session.measuredSeconds)
        guard let fraction = session.inRangeFraction else { return duration }
        return "\(duration), \(language.string("\(language.percent(fraction)) in your range"))"
    }

    /// The hours of one day of the grid, "9: hardly any, 16: a lot".
    static func daySummary(_ day: WeekGrid.Day, language: LanguageStore, calendar: Calendar = .current) -> String {
        let measured = day.cells.compactMap { cell -> String? in
            guard let level = cell.level else { return nil }
            return "\(hour(cell.hour, language: language, calendar: calendar)): \(language.string(level.titleKey))"
        }
        return measured.isEmpty ? language.string("not enough data") : measured.joined(separator: ", ")
    }
}
