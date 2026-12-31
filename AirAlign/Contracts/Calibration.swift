// Calibration: the screen captures samples, the calibrator turns them into numbers.

import Foundation

nonisolated struct NeutralReading: Sendable, Equatable {
    /// Median raw pitch of the capture, degrees.
    var pitch: Double
    var roll: Double
    var yaw: Double
    var standardDeviation: Double

    init(pitch: Double, roll: Double, yaw: Double, standardDeviation: Double) {
        self.pitch = pitch
        self.roll = roll
        self.yaw = yaw
        self.standardDeviation = standardDeviation
    }
}

nonisolated enum CalibrationRejection: Error, Sendable, Equatable {
    /// Standard deviation above 3 degrees: capture again.
    case tooMuchMovement(standardDeviation: Double)
    case notEnoughSamples
}

nonisolated enum CalibrationWarning: String, Sendable, Equatable, Codable {
    /// Slump under 8 degrees: it may not be noticed well.
    case slumpTooSmall
}

nonisolated struct CalibrationResult: Sendable, Equatable {
    var neutralPitch: Double
    /// `nil` when the slump step was skipped.
    var slumpedPitch: Double?
    /// +1 or -1. -1 when the slump step was skipped.
    var pitchSign: Double
    /// The proposed line, T.
    var thresholdDegrees: Int
    var warnings: [CalibrationWarning]

    init(
        neutralPitch: Double,
        slumpedPitch: Double?,
        pitchSign: Double,
        thresholdDegrees: Int,
        warnings: [CalibrationWarning] = []
    ) {
        self.neutralPitch = neutralPitch
        self.slumpedPitch = slumpedPitch
        self.pitchSign = pitchSign
        self.thresholdDegrees = thresholdDegrees
        self.warnings = warnings
    }

    /// How far the user drops, in degrees. `nil` when skipped.
    var slumpDegrees: Double? { slumpedPitch.map { abs($0 - neutralPitch) } }
}

/// Pure functions over captured samples. Captures last `PostureRules.neutralCaptureSeconds`
/// and `PostureRules.slumpedCaptureSeconds`, measured with sample timestamps.
nonisolated protocol PostureCalibrating: Sendable {
    func neutral(from samples: [MotionSample]) throws(CalibrationRejection) -> NeutralReading
    /// Pass `nil` when the user skips the slump step.
    func result(neutral: NeutralReading, slumped samples: [MotionSample]?) throws(CalibrationRejection) -> CalibrationResult
}
