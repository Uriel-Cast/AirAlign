import Foundation
import Testing
@testable import AirAlign

struct DataDayTotalsTests {
    private let clock = DataClock()

    private func totals(_ records: [SessionRecord], on date: Date, in clock: DataClock? = nil) -> DayTotals {
        SessionMetrics.dayTotals(of: records, on: date, calendar: (clock ?? self.clock).calendar)
    }

    @Test func fractionIsWeightedByDurationNotBySession() {
        // 100 % over 90 minutes and 0 % over 10: the mean of the two sessions would say 50 %.
        let records = [
            clock.session(june: 17, hour: 9, inRange: 90),
            clock.session(june: 17, hour: 12, inRange: 0, out: 10),
        ]

        let totals = totals(records, on: clock.date())

        #expect(totals.measuredSeconds == 100 * 60)
        #expect(totals.inRangeFraction == 0.9)
    }

    @Test func pausesDoNotCount() {
        let record = clock.session(start: clock.date(6, 17, 9), [(.inRange, 10), (.paused, 30), (.out, 10)])

        let totals = totals([record], on: clock.date())

        #expect(totals == DayTotals(measuredSeconds: 20 * 60, inRangeSeconds: 10 * 60))
    }

    @Test func aSessionAcrossMidnightIsSplitBetweenBothDays() {
        let record = clock.session(start: clock.date(6, 16, 23, 40), [(.inRange, 10), (.out, 30)])

        #expect(totals([record], on: clock.date(6, 16)) == DayTotals(measuredSeconds: 20 * 60, inRangeSeconds: 10 * 60))
        #expect(totals([record], on: clock.date(6, 17)) == DayTotals(measuredSeconds: 20 * 60, inRangeSeconds: 0))
    }

    @Test func nothingMeasuredHasNoFraction() {
        #expect(totals([], on: clock.date()).inRangeFraction == nil)
    }

    /// 2026-03-08 in New York has no 2:00. 1:30 to 3:30 is one real hour.
    @Test func springForwardCountsElapsedTime() {
        let record = clock.session(start: clock.date(3, 8, 1, 30), [(.inRange, 60)])
        #expect(record.end == clock.date(3, 8, 3, 30))

        #expect(totals([record], on: clock.date(3, 8)).measuredSeconds == 3600)
        let slices = SessionMetrics.slices(
            of: [record],
            within: SessionMetrics.dayInterval(of: clock.date(3, 8), calendar: clock.calendar),
            calendar: clock.calendar
        )
        #expect(slices.map(\.hour) == [1, 3])
        #expect(slices.map(\.seconds) == [1800, 1800])
    }

    /// 2026-11-01 in New York has 1:00 twice. 0:30 to 2:30 is three real hours.
    @Test func fallBackCountsTheRepeatedHourTwice() {
        let record = clock.session(start: clock.date(11, 1, 0, 30), [(.out, 180)])
        #expect(record.end == clock.date(11, 1, 2, 30))

        #expect(totals([record], on: clock.date(11, 1)).measuredSeconds == 3 * 3600)
        let slices = SessionMetrics.slices(
            of: [record],
            within: SessionMetrics.dayInterval(of: clock.date(11, 1), calendar: clock.calendar),
            calendar: clock.calendar
        )
        #expect(slices.map(\.hour) == [0, 1, 1, 2])
        #expect(slices.map(\.seconds) == [1800, 3600, 3600, 1800])
    }

    /// The day of a clock change is 25 hours long: its last hour still belongs to it.
    @Test func theLongDayKeepsItsLastHour() {
        let record = clock.session(start: clock.date(11, 1, 23, 30), [(.inRange, 60)])

        #expect(totals([record], on: clock.date(11, 1)).measuredSeconds == 1800)
        #expect(totals([record], on: clock.date(11, 2)).measuredSeconds == 1800)
    }

    /// Santiago skips midnight itself on 2026-09-06.
    @Test func aDayWithoutMidnightIsSplitCorrectly() {
        let santiago = DataClock("America/Santiago")
        let start = santiago.date(9, 5, 23, 30)
        let record = santiago.session(start: start, [(.inRange, 60)])

        #expect(totals([record], on: santiago.date(9, 5, 12), in: santiago).measuredSeconds == 1800)
        #expect(totals([record], on: santiago.date(9, 6, 12), in: santiago).measuredSeconds == 1800)
        let days = SessionMetrics.weekDays(endingOn: santiago.date(9, 8, 12), calendar: santiago.calendar)
        #expect(days.count == 7)
        #expect(days.map { santiago.calendar.component(.day, from: $0) } == [2, 3, 4, 5, 6, 7, 8])
        #expect(days.allSatisfy { santiago.calendar.startOfDay(for: $0) == $0 })
    }

    /// Lord Howe moves its clock by half an hour.
    @Test func aHalfHourClockChangeKeepsEverySecond() {
        let island = DataClock("Australia/Lord_Howe")
        let record = island.session(start: island.date(4, 5, 0, 30), [(.inRange, 180)])

        let slices = SessionMetrics.slices(
            of: [record],
            within: SessionMetrics.dayInterval(of: island.date(4, 5, 12), calendar: island.calendar),
            calendar: island.calendar
        )

        #expect(slices.reduce(0) { $0 + $1.seconds } == 3 * 3600)
        #expect(slices.allSatisfy { $0.seconds <= 3600 })
    }
}

struct DataWeekGridTests {
    private let clock = DataClock()

    private func grid(_ records: [SessionRecord], endingOn date: Date) -> WeekGrid {
        SessionMetrics.weekGrid(of: records, endingOn: date, calendar: clock.calendar)
    }

    private func measured(_ grid: WeekGrid) -> TimeInterval {
        grid.days.flatMap(\.cells).reduce(0) { $0 + $1.measuredSeconds }
    }

    @Test func hasSevenDaysOldestFirstWithOneCellPerHour() {
        let grid = grid([], endingOn: clock.date(6, 17, 15))

        #expect(grid.days.map(\.date) == (11...17).map { clock.date(6, $0) })
        #expect(grid.days.allSatisfy { $0.cells.map(\.hour) == Array(8..<20) })
        #expect(measured(grid) == 0)
    }

    /// The 1.0 app added older days into "this week".
    @Test func onlyContainsTheLastSevenDays() {
        let records = [
            clock.session(june: 3, hour: 10, inRange: 30),
            clock.session(june: 10, hour: 10, inRange: 30),
            clock.session(june: 11, hour: 10, inRange: 20),
            clock.session(june: 17, hour: 10, inRange: 15),
            clock.session(june: 18, hour: 10, inRange: 30),
        ]

        let grid = grid(records, endingOn: clock.date(6, 17, 9))

        #expect(measured(grid) == 35 * 60)
        #expect(grid.days.first?.cells[2].measuredSeconds == TimeInterval(20 * 60))
        #expect(grid.days.last?.cells[2].measuredSeconds == TimeInterval(15 * 60))
    }

    @Test func aSessionIsCutAtTheStartOfTheWindow() {
        let record = clock.session(start: clock.date(6, 10, 23, 30), [(.inRange, 9 * 60)])

        // Thursday gets 0:00 to 8:30, of which the grid draws the half hour from 8.
        let grid = grid([record], endingOn: clock.date())

        #expect(grid.days.first?.cells.first?.measuredSeconds == TimeInterval(30 * 60))
        #expect(measured(grid) == 30 * 60)
    }

    @Test func aSessionIsSplitAcrossHours() {
        let record = clock.session(start: clock.date(6, 17, 9, 45), [(.inRange, 30), (.paused, 30), (.out, 60)])

        let cells = grid([record], endingOn: clock.date()).days.last!.cells

        #expect(cells[1] == WeekGrid.Cell(hour: 9, measuredSeconds: 15 * 60))
        #expect(cells[2] == WeekGrid.Cell(hour: 10, measuredSeconds: 30 * 60, outSeconds: 15 * 60))
        #expect(cells[3] == WeekGrid.Cell(hour: 11, measuredSeconds: 45 * 60, outSeconds: 45 * 60))
        #expect(cells[2].level == .aLot)
    }

    @Test func hoursOutsideTheGridAreLeftOut() {
        let records = [
            clock.session(start: clock.date(6, 17, 7, 30), [(.inRange, 60)]),
            clock.session(start: clock.date(6, 17, 19, 30), [(.inRange, 60)]),
        ]

        let grid = grid(records, endingOn: clock.date())

        #expect(grid.days.last?.cells.first?.measuredSeconds == TimeInterval(30 * 60))
        #expect(grid.days.last?.cells.last?.measuredSeconds == TimeInterval(30 * 60))
        #expect(measured(grid) == 60 * 60)
    }

    @Test func littleDataHasNoLevel() {
        let cells = grid([clock.session(june: 17, hour: 9, inRange: 0, out: 9)], endingOn: clock.date()).days.last!.cells

        #expect(cells[1].measuredSeconds == 9 * 60)
        #expect(cells[1].level == nil)
    }
}

struct DataPatternTests {
    private let clock = DataClock()

    private func pattern(_ records: [SessionRecord], endingOn day: Int = 17) -> PatternFinding {
        SessionMetrics.pattern(of: records, endingOn: clock.date(6, day, 21), calendar: clock.calendar)
    }

    /// June 11 to 17, Thursday to Wednesday: a good hour in the morning every day.
    private func mornings(_ days: [Int], minutes: Double = 60) -> [SessionRecord] {
        days.map { clock.session(june: $0, hour: 9, inRange: minutes) }
    }

    @Test func needsFiveDays() {
        #expect(pattern(mornings([11, 12, 13, 14])) == .insufficientData(qualifyingDays: 4))
    }

    @Test func aDayUnderTwentyMinutesDoesNotCount() {
        let records = mornings([11, 12, 13, 14]) + mornings([15], minutes: 19)

        #expect(pattern(records) == .insufficientData(qualifyingDays: 4))
        #expect(pattern(mornings([11, 12, 13, 14]) + mornings([15], minutes: 20)) == .noClearBand)
    }

    @Test func daysBeforeTheWeekDoNotCount() {
        let records = mornings([8, 9, 10, 11, 12, 13, 14])

        #expect(pattern(records) == .insufficientData(qualifyingDays: 4))
    }

    @Test func findsTheWorstBandAndNamesItsDaysWorstFirst() {
        // From 16 to 18: all out on Tuesday 16, half on Thursday 11, none on Friday 12.
        let records = mornings([11, 12, 13, 14, 15, 16, 17]) + [
            clock.session(start: clock.date(6, 16, 16), [(.out, 120)]),
            clock.session(start: clock.date(6, 11, 16), [(.inRange, 30), (.out, 30), (.inRange, 30), (.out, 30)]),
            clock.session(start: clock.date(6, 12, 16), [(.inRange, 120)]),
        ]

        #expect(pattern(records) == .pattern(PosturePattern(startHour: 16, endHour: 18, weekdays: [3, 5])))
    }

    @Test func evenTimeOutOfRangeHasNoBand() {
        let records = [11, 12, 13, 14, 15].map {
            clock.session(start: clock.date(6, $0, 9), [(.inRange, 54), (.out, 6), (.inRange, 54), (.out, 6)])
        }

        #expect(pattern(records) == .noClearBand)
    }

    /// Five days: 9 to 10 all in range, 14 to 15 with `out` minutes out.
    private func twoBands(out: Double) -> [SessionRecord] {
        mornings([11, 12, 13, 14, 15]) + [11, 12, 13, 14, 15].map {
            clock.session(june: $0, hour: 14, inRange: 60 - out, out: out)
        }
    }

    @Test func theBandMustBeFivePointsWorseThanTheAverage() {
        // 6 of 60 minutes is 10 % in the band against 5 % on average.
        #expect(pattern(twoBands(out: 6)) == .pattern(
            PosturePattern(startHour: 14, endHour: 16, weekdays: [1, 2, 5, 6, 7])
        ))
        // 9.6 % against 4.8 %.
        #expect(pattern(twoBands(out: 5.75)) == .noClearBand)
    }

    @Test func aFewBadMinutesDoNotMakeABand() {
        let records = mornings([11, 12, 13, 14, 15]) + [clock.session(june: 15, hour: 18, inRange: 0, out: 5)]

        #expect(pattern(records) == .noClearBand)
    }
}
