import Foundation
import Testing
@testable import AirAlign

struct OnboardingCaptureTests {
    /// Signals of a capture fed at 25 Hz for `seconds`, starting at `origin`.
    private func feed(
        _ capture: inout OnboardingCapture, from origin: TimeInterval, seconds: TimeInterval
    ) -> [OnboardingCapture.Signal] {
        (0...Int((seconds * 25).rounded())).compactMap { index in
            let signal = capture.add(MotionSample(timestamp: origin + Double(index) / 25, pitch: -5))
            return signal == .none ? nil : signal
        }
    }

    @Test func pulsesOnceASecondAndThenFinishes() {
        var capture = OnboardingCapture(duration: 5, leadIn: 1)

        let signals = feed(&capture, from: 5_000, seconds: 7)

        #expect(signals == [.pulse, .pulse, .pulse, .pulse, .pulse, .finished])
        #expect(capture.isFinished)
        #expect(capture.secondsLeft == 0)
        let span = capture.samples.last!.timestamp - capture.samples.first!.timestamp
        #expect(abs(span - 5) < 0.001)
    }

    @Test func countsDownFromTheSampleTimestamps() {
        var capture = OnboardingCapture(duration: 5, leadIn: 1)
        #expect(capture.secondsLeft == 5)

        _ = feed(&capture, from: 10, seconds: 0.96)
        #expect(!capture.isCounting)
        #expect(capture.samples.isEmpty)

        _ = feed(&capture, from: 11, seconds: 1)
        #expect(capture.isCounting)
        #expect(capture.secondsLeft == 4)
    }

    @Test func aHoleInTheDataStartsOver() {
        var capture = OnboardingCapture(duration: 4, leadIn: 0)
        _ = feed(&capture, from: 0, seconds: 3)
        #expect(capture.secondsLeft == 1)

        _ = capture.add(MotionSample(timestamp: 4.5, pitch: -5))

        #expect(capture.samples.count == 1)
        #expect(capture.secondsLeft == 4)
    }

    @Test func oldAndBrokenSamplesAreIgnored() {
        var capture = OnboardingCapture(duration: 4, leadIn: 0)
        _ = capture.add(MotionSample(timestamp: 10, pitch: -5))

        let old = capture.add(MotionSample(timestamp: 9, pitch: -5))
        let broken = capture.add(MotionSample(timestamp: 10.1, pitch: .nan))
        #expect(old == .none)
        #expect(broken == .none)
        #expect(capture.samples.count == 1)
    }

    @Test func alertFiresAfterThreeSecondsPastTheLine() {
        var trigger = OnboardingAlertTrigger()
        var fired: [TimeInterval] = []
        for index in 0...250 {
            let time = Double(index) / 25
            if trigger.add(tilt: 18, limit: 12, at: time) { fired.append(time) }
        }

        #expect(fired.count == 1)
        #expect(abs(fired[0] - 3) < 0.001)
        #expect(trigger.progress == 1)
    }

    @Test func alertHoldsNearTheLineAndResetsWellBelowIt() {
        var trigger = OnboardingAlertTrigger()
        _ = trigger.add(tilt: 18, limit: 12, at: 0)
        _ = trigger.add(tilt: 11, limit: 12, at: 1)
        #expect(trigger.progress > 0)

        _ = trigger.add(tilt: 8, limit: 12, at: 1.5)
        #expect(trigger.progress == 0)
        let firedNearTheLine = trigger.add(tilt: 11, limit: 12, at: 2)
        #expect(!firedNearTheLine)
        #expect(trigger.progress == 0)
    }

    @Test func alertRearmsOnlyAfterComingBack() {
        var trigger = OnboardingAlertTrigger()
        var count = 0
        func run(_ tilt: Double, from: Int, to: Int) {
            for tick in from..<to where trigger.add(tilt: tilt, limit: 12, at: Double(tick) / 2) {
                count += 1
            }
        }

        run(18, from: 0, to: 30)
        #expect(count == 1)
        run(2, from: 30, to: 32)
        run(18, from: 32, to: 40)
        #expect(count == 2)
    }

    @Test func alertDoesNotCountAcrossSilence() {
        var trigger = OnboardingAlertTrigger()
        _ = trigger.add(tilt: 18, limit: 12, at: 0)
        _ = trigger.add(tilt: 18, limit: 12, at: 0.9)

        let firedAfterTheGap = trigger.add(tilt: 18, limit: 12, at: 10)
        #expect(!firedAfterTheGap)
        #expect(trigger.progress < 0.01)
    }
}
