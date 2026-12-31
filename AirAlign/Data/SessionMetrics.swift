// Every figure the screens show, computed from segments. Nothing aggregated is stored.
// Totals are weighted by time and pauses never count.

import Foundation

nonisolated enum SessionMetrics {
    static let patternBandHours = 2

    /// Measured time that falls inside one wall-clock hour of one day.
    nonisolated struct Slice: Sendable, Equatable {
        /// Start of the day.
        var day: Date
        /// 0...23.
        var hour: Int
        var seconds: TimeInterval
        var isOut: Bool
    }

    // MARK: Windows

    static func dayInterval(of date: Date, calendar: Calendar) -> DateInterval {
        calendar.dateInterval(of: .day, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 24 * 60 * 60)
    }

    /// Start of each of the 7 days ending on the day of `date`, oldest first.
    static func weekDays(endingOn date: Date, calendar: Calendar) -> [Date] {
        // Stepping from noon stays on the right day where a clock change skips midnight.
        let day = calendar.startOfDay(for: date)
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        return (0..<WeekGrid.dayCount).reversed().map { daysAgo in
            calendar.startOfDay(for: calendar.date(byAdding: .day, value: -daysAgo, to: noon) ?? noon)
        }
    }

    static func weekInterval(endingOn date: Date, calendar: Calendar) -> DateInterval {
        let first = weekDays(endingOn: date, calendar: calendar).first ?? calendar.startOfDay(for: date)
        return DateInterval(start: first, end: dayInterval(of: date, calendar: calendar).end)
    }

    // MARK: Splitting

    /// The measured segments of `records`, clipped to `window` and cut at every hour,
    /// midnight and clock change.
    static func slices(of records: [SessionRecord], within window: DateInterval, calendar: Calendar) -> [Slice] {
        var slices: [Slice] = []
        for record in records {
            for segment in record.segments where segment.kind != .paused {
                var cursor = max(segment.start, window.start)
                let end = min(segment.end, window.end)
                while cursor < end {
                    let next = min(nextHourBoundary(after: cursor, timeZone: calendar.timeZone), end)
                    slices.append(Slice(
                        day: calendar.startOfDay(for: cursor),
                        hour: calendar.component(.hour, from: cursor),
                        seconds: next.timeIntervalSince(cursor),
                        isOut: segment.kind == .out
                    ))
                    cursor = next
                }
            }
        }
        return slices
    }

    /// The next moment the wall clock reaches a full hour or changes its offset.
    private static func nextHourBoundary(after date: Date, timeZone: TimeZone) -> Date {
        let offset = Double(timeZone.secondsFromGMT(for: date))
        let local = date.timeIntervalSinceReferenceDate + offset
        var boundary = Date(timeIntervalSinceReferenceDate: (local / 3600).rounded(.down) * 3600 + 3600 - offset)
        if boundary <= date {
            boundary = boundary.addingTimeInterval(3600)
        }
        if let change = timeZone.nextDaylightSavingTimeTransition(after: date), change > date, change < boundary {
            return change
        }
        return boundary
    }

    // MARK: Queries

    static func dayTotals(of records: [SessionRecord], on date: Date, calendar: Calendar) -> DayTotals {
        let window = dayInterval(of: date, calendar: calendar)
        let tally = Tally(slices(of: records, within: window, calendar: calendar))
        return DayTotals(measuredSeconds: tally.measured, inRangeSeconds: tally.measured - tally.out)
    }

    static func weekGrid(of records: [SessionRecord], endingOn date: Date, calendar: Calendar) -> WeekGrid {
        let window = weekInterval(endingOn: date, calendar: calendar)
        let byDay = Dictionary(grouping: slices(of: records, within: window, calendar: calendar), by: \.day)
        let days = weekDays(endingOn: date, calendar: calendar).map { day in
            let byHour = Dictionary(grouping: byDay[day] ?? [], by: \.hour)
            let cells = WeekGrid.hours.map { hour in
                let tally = Tally(byHour[hour] ?? [])
                return WeekGrid.Cell(hour: hour, measuredSeconds: tally.measured, outSeconds: tally.out)
            }
            return WeekGrid.Day(date: day, cells: cells)
        }
        return WeekGrid(days: days)
    }

    /// The two-hour band between 8 and 20 with the largest share out of range, if it is
    /// `PatternFinding.margin` or more above the average of all the time measured those days.
    /// A band needs `WeekGrid.minimumCellSeconds` of data, over the week to be picked and
    /// in one day for that day to be named.
    static func pattern(of records: [SessionRecord], endingOn date: Date, calendar: Calendar) -> PatternFinding {
        let window = weekInterval(endingOn: date, calendar: calendar)
        let all = slices(of: records, within: window, calendar: calendar)
        let byDay = Dictionary(grouping: all, by: \.day)

        let qualifyingDays = byDay.values.count { Tally($0).measured >= PatternFinding.minimumDaySeconds }
        guard qualifyingDays >= PatternFinding.minimumDays, let average = Tally(all).outFraction else {
            return .insufficientData(qualifyingDays: qualifyingDays)
        }

        var worst: (startHour: Int, key: (Double, TimeInterval, TimeInterval))?
        for startHour in WeekGrid.hours.lowerBound...(WeekGrid.hours.upperBound - patternBandHours) {
            let tally = Tally(all.filter { isInBand($0, startingAt: startHour) })
            guard tally.measured >= WeekGrid.minimumCellSeconds, let fraction = tally.outFraction else { continue }
            // Ties go to the band with more data, then to the one that already has data
            // in its first hour, so an empty hour is not named. Then to the earlier one.
            let firstHour = Tally(all.filter { $0.hour == startHour }).measured
            let key = (fraction, tally.measured, firstHour)
            if let best = worst, key <= best.key { continue }
            worst = (startHour, key)
        }

        // The tolerance keeps an exact 5 point difference from being lost to rounding.
        guard let worst, worst.key.0 - average >= PatternFinding.margin - 1e-9 else {
            return .noClearBand
        }

        let weekdays = byDay
            .compactMap { day, slices -> (weekday: Int, outFraction: Double)? in
                let tally = Tally(slices.filter { isInBand($0, startingAt: worst.startHour) })
                guard tally.measured >= WeekGrid.minimumCellSeconds,
                      let fraction = tally.outFraction, fraction > average + 1e-9
                else { return nil }
                return (calendar.component(.weekday, from: day), fraction)
            }
            .sorted { ($1.outFraction, $0.weekday) < ($0.outFraction, $1.weekday) }
            .map(\.weekday)

        return .pattern(PosturePattern(
            startHour: worst.startHour,
            endHour: worst.startHour + patternBandHours,
            weekdays: weekdays
        ))
    }

    private static func isInBand(_ slice: Slice, startingAt startHour: Int) -> Bool {
        slice.hour >= startHour && slice.hour < startHour + patternBandHours
    }

    private struct Tally {
        var measured: TimeInterval = 0
        var out: TimeInterval = 0

        init(_ slices: [Slice]) {
            for slice in slices {
                measured += slice.seconds
                if slice.isOut { out += slice.seconds }
            }
        }

        var outFraction: Double? { measured > 0 ? out / measured : nil }
    }
}
