import CoreGraphics
import Foundation
import Testing
@testable import AirAlign

struct DesignTraceLayoutTests {
    private func model(_ samples: [Double?], limit: Double = 12) -> TraceModel {
        let start = Date(timeIntervalSince1970: 0)
        return TraceModel(
            start: start,
            end: start.addingTimeInterval(Double(samples.count) * 5),
            samples: samples,
            limit: limit
        )
    }

    @Test func gapsSplitTheTraceIntoRuns() {
        let runs = TraceLayout.runs(of: model([1, 2, nil, nil, 3, nil, 4]))

        #expect(runs.map { $0.map(\.degrees) } == [[1, 2], [3], [4]])
        #expect(runs[1][0].offset == 22.5)
    }

    @Test func angleAxisGrowsOnlyPastThirty() {
        #expect(TraceLayout.maximumDegrees(of: model([5, 24])) == 30)
        #expect(TraceLayout.maximumDegrees(of: model([5, 37])) == 37)
    }

    @Test func smoothingKeepsEndsAndSoftensSteps() {
        let run = [0.0, 0, 4, 0, 0].enumerated().map { TracePoint(offset: Double($0.offset), degrees: $0.element) }
        let smoothed = TraceLayout.smoothed(run)

        #expect(smoothed.first?.degrees == 0)
        #expect(smoothed.last?.degrees == 0)
        #expect(smoothed[2].degrees < 4)
        #expect(smoothed[2].degrees > smoothed[1].degrees)
    }

    @Test func exceedanceStartsAndEndsOnTheLine() {
        let run = [(0.0, 10.0), (5, 14), (10, 10)].map { TracePoint(offset: $0.0, degrees: $0.1) }
        let over = TraceLayout.exceedance(of: run, limit: 12)

        #expect(over.map(\.offset) == [0, 2.5, 5, 7.5, 10])
        #expect(over.map(\.degrees) == [12, 12, 14, 12, 12])
    }

    @Test func angleAtAMomentIsReadFromTheLine() {
        let runs = [[TracePoint(offset: 0, degrees: 10), TracePoint(offset: 10, degrees: 20)]]

        #expect(TraceLayout.degrees(at: 5, in: runs, tolerance: 5) == 15)
        #expect(TraceLayout.degrees(at: 12, in: runs, tolerance: 5) == 20)
        #expect(TraceLayout.degrees(at: 40, in: runs, tolerance: 5) == nil)
    }

    /// 10:02 to 10:47 is labelled 10:02, 10:15, 10:30, 10:47.
    @Test func timeTicksUseRoundClockTimes() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let start = Date(timeIntervalSince1970: 10 * 3600 + 2 * 60)
        let ticks = TraceLayout.timeTicks(start: start, duration: 45 * 60, calendar: calendar)

        let minutes: [TimeInterval] = [0, 13, 28, 45]
        #expect(ticks == minutes.map { $0 * 60 })
    }

    @Test func emptySessionHasOneTick() {
        #expect(TraceLayout.timeTicks(start: .now, duration: 0) == [0])
    }

    @Test func crowdedNotesDoNotOverlap() {
        let centers = TraceLayout.noteCenters(desired: [100, 110, 395], height: 40, bounds: 0...400)

        #expect(centers == [100, 140, 380])
    }

    @Test func notesThatDoNotFitAreDropped() {
        let centers = TraceLayout.noteCenters(desired: [10, 20, 30], height: 40, bounds: 0...90)

        #expect(centers == [20, 60, nil])
    }

    @Test func horizontalTraceEndsAtNow() {
        #expect(TraceLayout.x(offset: 900, duration: 900, window: 600, width: 300) == 300)
        #expect(TraceLayout.x(offset: 300, duration: 900, window: 600, width: 300) == 0)
    }
}
