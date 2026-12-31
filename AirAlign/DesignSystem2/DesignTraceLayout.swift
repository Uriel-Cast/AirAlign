// Pure layout of the black-box trace.

import Foundation
import CoreGraphics

/// A sample placed in time.
nonisolated struct TracePoint: Sendable, Equatable {
    /// Seconds from the start of the session.
    var offset: TimeInterval
    var degrees: Double
}

nonisolated enum TraceLayout {
    /// Not corrected, but there is still time to (`AlertRecord.correctionLimit`).
    static func isPending(_ alert: TraceModel.Alert, duration: TimeInterval) -> Bool {
        alert.correctedAfter == nil && duration - alert.offset <= AlertRecord.correctionLimit
    }

    /// The angle axis: 0 to at least 30 degrees, more if the session went further.
    static func maximumDegrees(of model: TraceModel) -> Double {
        let samples = model.samples.compactMap(\.self).max() ?? 0
        let peaks = model.alerts.map(\.peakDegrees).max() ?? 0
        return max(30, samples, peaks, model.limit)
    }

    /// Unbroken stretches of measurement. Each sample sits in the middle of its interval.
    static func runs(of model: TraceModel) -> [[TracePoint]] {
        var runs: [[TracePoint]] = []
        var current: [TracePoint] = []
        for (index, sample) in model.samples.enumerated() {
            if let sample {
                let middle = (Double(index) + 0.5) * model.sampleInterval
                current.append(TracePoint(offset: min(middle, max(model.duration, 0)), degrees: sample))
            } else if !current.isEmpty {
                runs.append(current)
                current = []
            }
        }
        if !current.isEmpty {
            runs.append(current)
        }
        return runs
    }

    /// Softens the steps of the whole-degree samples: two passes of a 1-2-1 average.
    /// Ends stay put.
    static func smoothed(_ run: [TracePoint]) -> [TracePoint] {
        var result = run
        for _ in 0..<2 where result.count > 2 {
            let input = result
            for index in 1..<(input.count - 1) {
                result[index].degrees = (input[index - 1].degrees + 2 * input[index].degrees + input[index + 1].degrees) / 4
            }
        }
        return result
    }

    /// The part of a run past the limit: the same times, never under the limit, with the
    /// crossing points added so the filled area follows the line exactly.
    static func exceedance(of run: [TracePoint], limit: Double) -> [TracePoint] {
        var result: [TracePoint] = []
        for (index, point) in run.enumerated() {
            if index > 0 {
                let previous = run[index - 1]
                if (previous.degrees - limit) * (point.degrees - limit) < 0 {
                    let fraction = (limit - previous.degrees) / (point.degrees - previous.degrees)
                    let offset = previous.offset + fraction * (point.offset - previous.offset)
                    result.append(TracePoint(offset: offset, degrees: limit))
                }
            }
            result.append(TracePoint(offset: point.offset, degrees: max(limit, point.degrees)))
        }
        return result
    }

    /// The angle of the drawn line at a moment: interpolated inside a run, or the end of
    /// a run that lies within `tolerance` seconds. `nil` if nothing was measured then.
    static func degrees(at offset: TimeInterval, in runs: [[TracePoint]], tolerance: TimeInterval) -> Double? {
        for run in runs {
            guard let first = run.first, let last = run.last,
                  offset >= first.offset - tolerance, offset <= last.offset + tolerance else { continue }
            guard let after = run.firstIndex(where: { $0.offset >= offset }) else { return last.degrees }
            guard after > 0 else { return first.degrees }
            let from = run[after - 1], to = run[after]
            let span = to.offset - from.offset
            return span > 0 ? from.degrees + (to.degrees - from.degrees) * (offset - from.offset) / span : to.degrees
        }
        return nil
    }

    /// Offsets to label: start, end and a few round clock times in between.
    static func timeTicks(start: Date, duration: TimeInterval, calendar: Calendar = .current) -> [TimeInterval] {
        guard duration > 0 else { return [0] }
        let steps: [TimeInterval] = [1, 2, 5, 10, 15, 30, 60, 120, 240, 480].map { $0 * 60 }
        let step = steps.first { duration / $0 <= 3.5 } ?? steps[steps.count - 1]
        let sinceMidnight = start.timeIntervalSince(calendar.startOfDay(for: start))
        let gap = duration * 0.08
        var ticks: [TimeInterval] = [0]
        var tick = (sinceMidnight / step).rounded(.up) * step - sinceMidnight
        while tick < duration - gap {
            if tick > gap {
                ticks.append(tick)
            }
            tick += step
        }
        ticks.append(duration)
        return ticks
    }

    /// Moves note centers so that none overlaps another and all stay in `bounds`.
    /// `desired` is ascending. Returns `nil` for notes that do not fit.
    static func noteCenters(desired: [CGFloat], height: CGFloat, bounds: ClosedRange<CGFloat>) -> [CGFloat?] {
        let half = height / 2
        let room = max(0, Int((bounds.upperBound - bounds.lowerBound) / max(height, 1)))
        let count = min(desired.count, room)
        var centers: [CGFloat] = []
        for index in 0..<count {
            let lowest = index == 0 ? bounds.lowerBound + half : centers[index - 1] + height
            centers.append(max(lowest, desired[index]))
        }
        for index in centers.indices.reversed() {
            let highest = index == count - 1 ? bounds.upperBound - half : centers[index + 1] - height
            centers[index] = min(centers[index], highest)
        }
        return centers.map { Optional($0) } + Array(repeating: nil, count: desired.count - count)
    }

    /// Horizontal trace: the right edge is now.
    static func x(offset: TimeInterval, duration: TimeInterval, window: TimeInterval, width: CGFloat) -> CGFloat {
        width - CGFloat((duration - offset) / window) * width
    }
}
