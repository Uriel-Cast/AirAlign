// Turns the two calibration captures into a neutral pose, a sign and a line.

import Foundation

nonisolated struct MedianCalibrator: PostureCalibrating {
    /// Share of the capture time the samples have to span.
    private static let minimumSpanFraction = 0.9
    /// Samples per second below which a capture is too sparse.
    private static let minimumSampleRate = 10.0
    /// Below this drop the direction is noise, so the default sign is kept.
    private static let minimumSignDegrees = EngineTuning.stillDeviationDegrees
    private static let proposedShareOfSlump = 0.55
    private static let smallSlumpDegrees = 8.0

    func neutral(from samples: [MotionSample]) throws(CalibrationRejection) -> NeutralReading {
        let samples = try usable(samples, seconds: PostureRules.neutralCaptureSeconds)
        let pitches = samples.map(\.pitch)
        let deviation = EngineAngle.standardDeviation(pitches)
        guard deviation <= EngineTuning.stillDeviationDegrees else {
            throw .tooMuchMovement(standardDeviation: deviation)
        }
        return NeutralReading(
            pitch: EngineAngle.median(pitches),
            roll: EngineAngle.circularMedian(samples.map(\.roll)),
            yaw: EngineAngle.circularMedian(samples.map(\.yaw)),
            standardDeviation: deviation
        )
    }

    func result(neutral: NeutralReading, slumped samples: [MotionSample]?) throws(CalibrationRejection) -> CalibrationResult {
        let defaultSign = CalibrationRecord.fallback.pitchSign
        guard let samples else {
            return CalibrationResult(
                neutralPitch: neutral.pitch,
                slumpedPitch: nil,
                pitchSign: defaultSign,
                thresholdDegrees: PostureRules.defaultThresholdDegrees
            )
        }
        let slumped = EngineAngle.median(
            try usable(samples, seconds: PostureRules.slumpedCaptureSeconds).map(\.pitch)
        )
        let difference = slumped - neutral.pitch
        let slump = abs(difference)
        let sign = slump < Self.minimumSignDegrees ? defaultSign : (difference < 0 ? -1 : 1)
        let proposed = Int((Self.proposedShareOfSlump * slump).rounded())
        let range = PostureRules.thresholdRange
        return CalibrationResult(
            neutralPitch: neutral.pitch,
            slumpedPitch: slumped,
            pitchSign: sign,
            thresholdDegrees: min(range.upperBound, max(range.lowerBound, proposed)),
            warnings: slump < Self.smallSlumpDegrees ? [.slumpTooSmall] : []
        )
    }

    /// The finite samples, if there are enough of them for a capture of `seconds`.
    private func usable(_ samples: [MotionSample], seconds: TimeInterval) throws(CalibrationRejection) -> [MotionSample] {
        let finite = samples.filter {
            $0.timestamp.isFinite && $0.pitch.isFinite && $0.roll.isFinite && $0.yaw.isFinite
        }
        let times = finite.map(\.timestamp)
        guard let first = times.min(), let last = times.max(),
              last - first >= seconds * Self.minimumSpanFraction,
              Double(finite.count) >= seconds * Self.minimumSampleRate
        else {
            throw .notEnoughSamples
        }
        return finite
    }
}
