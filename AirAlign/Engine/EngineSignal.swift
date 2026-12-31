// Angle math and the low-pass filter over raw head attitude.

import Foundation

nonisolated enum EngineAngle {
    /// The same angle in -180...180.
    static func wrapped(_ degrees: Double) -> Double {
        var value = degrees.truncatingRemainder(dividingBy: 360)
        if value > 180 { value -= 360 }
        if value < -180 { value += 360 }
        return value
    }

    static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return 0 }
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    /// Median of angles that may cross the ±180 seam.
    static func circularMedian(_ values: [Double]) -> Double {
        guard let reference = values.first else { return 0 }
        return wrapped(median(values.map { reference + wrapped($0 - reference) }))
    }

    static func standardDeviation(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)
        return variance.squareRoot()
    }
}

nonisolated struct EnginePose: Sendable, Equatable {
    var pitch: Double
    var roll: Double
    var yaw: Double
}

/// First order low-pass that works with any sample spacing.
nonisolated struct EngineSignalFilter: Sendable {
    /// `nil` until the first sample.
    private(set) var pose: EnginePose?
    private var lastTimestamp: TimeInterval = 0

    /// `false` when the sample is unusable: not finite, or not newer than the last one.
    mutating func add(_ sample: MotionSample) -> Bool {
        guard sample.timestamp.isFinite, sample.pitch.isFinite, sample.roll.isFinite, sample.yaw.isFinite else {
            return false
        }
        guard var current = pose else {
            pose = EnginePose(pitch: sample.pitch, roll: sample.roll, yaw: sample.yaw)
            lastTimestamp = sample.timestamp
            return true
        }
        let step = sample.timestamp - lastTimestamp
        guard step > 0 else { return false }
        let weight = 1 - exp(-step / EngineTuning.filterTimeConstant)
        current.pitch += weight * (sample.pitch - current.pitch)
        current.roll = EngineAngle.wrapped(current.roll + weight * EngineAngle.wrapped(sample.roll - current.roll))
        current.yaw = EngineAngle.wrapped(current.yaw + weight * EngineAngle.wrapped(sample.yaw - current.yaw))
        pose = current
        lastTimestamp = sample.timestamp
        return true
    }
}

/// Waits for two still seconds and returns the pose held during them.
nonisolated struct EngineCenteringWindow: Sendable {
    private static let maximumStep: TimeInterval = 1
    private static let minimumCount = 10

    private var entries: [(time: TimeInterval, sample: MotionSample)] = []

    mutating func reset() {
        entries.removeAll()
    }

    mutating func add(_ sample: MotionSample, at time: TimeInterval) -> EnginePose? {
        if let last = entries.last, time - last.time > Self.maximumStep {
            entries.removeAll()
        }
        entries.append((time, sample))
        let wanted = time - PostureRules.centeringSeconds + EngineTuning.timeTolerance
        while entries.count > 1, entries[1].time <= wanted {
            entries.removeFirst()
        }
        guard entries.count >= Self.minimumCount, let first = entries.first, first.time <= wanted else {
            return nil
        }
        let pitches = entries.map(\.sample.pitch)
        guard EngineAngle.standardDeviation(pitches) <= EngineTuning.stillDeviationDegrees else { return nil }
        return EnginePose(
            pitch: EngineAngle.median(pitches),
            roll: EngineAngle.circularMedian(entries.map(\.sample.roll)),
            yaw: EngineAngle.circularMedian(entries.map(\.sample.yaw))
        )
    }
}
