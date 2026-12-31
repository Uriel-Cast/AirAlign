import Foundation
import Testing
@testable import AirAlign

struct CalibrationTests {
    private let calibrator = MedianCalibrator()

    private func capture(
        seconds: Double,
        pitch: (Int) -> Double,
        roll: (Int) -> Double = { _ in 0 },
        yaw: (Int) -> Double = { _ in 0 }
    ) -> [MotionSample] {
        (0..<Int(seconds * 25)).map {
            MotionSample(timestamp: 100 + Double($0) * 0.04, pitch: pitch($0), roll: roll($0), yaw: yaw($0))
        }
    }

    private func neutral(_ pitch: Double = 0) -> NeutralReading {
        NeutralReading(pitch: pitch, roll: 0, yaw: 0, standardDeviation: 0)
    }

    private func result(slumpedAt pitch: Double) throws -> CalibrationResult {
        try calibrator.result(neutral: neutral(), slumped: capture(seconds: 4) { _ in pitch })
    }

    @Test func neutralIsTheMedian() throws {
        // A few stray readings do not move the median.
        let samples = capture(seconds: 5) { $0 % 25 == 0 ? 10 : 4 }

        let reading = try calibrator.neutral(from: samples)

        #expect(reading.pitch == 4)
        #expect(reading.standardDeviation > 0 && reading.standardDeviation < 3)
    }

    @Test func yawAcrossTheSeamHasASensibleMedian() throws {
        let samples = capture(seconds: 5, pitch: { _ in 0 }, yaw: { $0.isMultiple(of: 2) ? 179 : -179 })

        let reading = try calibrator.neutral(from: samples)

        #expect(abs(abs(reading.yaw) - 180) < 1.001)
    }

    @Test func movingTooMuchIsRejected() {
        let samples = capture(seconds: 5) { $0.isMultiple(of: 2) ? -4 : 4 }

        let error = #expect(throws: CalibrationRejection.self) {
            try calibrator.neutral(from: samples)
        }
        guard case .tooMuchMovement(let deviation) = error else {
            Issue.record("got \(String(describing: error))")
            return
        }
        #expect(abs(deviation - 4) < 0.01)
    }

    @Test func shortOrSparseCapturesAreRejected() {
        #expect(throws: CalibrationRejection.notEnoughSamples) {
            try calibrator.neutral(from: [])
        }
        #expect(throws: CalibrationRejection.notEnoughSamples) {
            try calibrator.neutral(from: capture(seconds: 3) { _ in 0 })
        }
        #expect(throws: CalibrationRejection.notEnoughSamples) {
            try calibrator.neutral(from: [MotionSample(timestamp: 0, pitch: 0), MotionSample(timestamp: 5, pitch: 0)])
        }
        #expect(throws: CalibrationRejection.notEnoughSamples) {
            try calibrator.result(neutral: neutral(), slumped: capture(seconds: 1) { _ in -20 })
        }
    }

    @Test(arguments: [(-22.0, 12), (-40, 20), (-18, 10), (-10, 8), (-8, 8)])
    func theLineIsAShareOfTheSlumpWithinItsRange(slumped: Double, expected: Int) throws {
        let result = try result(slumpedAt: slumped)

        #expect(result.thresholdDegrees == expected)
        #expect(result.warnings.isEmpty)
        #expect(result.slumpedPitch == slumped)
    }

    @Test func aSmallSlumpWarns() throws {
        let result = try result(slumpedAt: -6)

        #expect(result.thresholdDegrees == 8)
        #expect(result.warnings == [.slumpTooSmall])
        #expect(result.pitchSign == -1)
    }

    @Test(arguments: [(-20.0, -1.0), (20, 1)])
    func theSlumpDefinesForward(slumped: Double, sign: Double) throws {
        #expect(try result(slumpedAt: slumped).pitchSign == sign)
    }

    @Test func aDifferenceThatIsOnlyNoiseKeepsTheDefaultSign() throws {
        #expect(try result(slumpedAt: 1).pitchSign == -1)
    }

    @Test func skippingTheSlumpUsesTheDefaults() throws {
        let result = try calibrator.result(neutral: neutral(7), slumped: nil)

        #expect(result.neutralPitch == 7)
        #expect(result.slumpedPitch == nil)
        #expect(result.pitchSign == -1)
        #expect(result.thresholdDegrees == 12)
        #expect(result.warnings.isEmpty)
    }
}
