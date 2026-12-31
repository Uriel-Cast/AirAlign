// Filter, hysteresis, alert policy, snooze and quiet hours.

import Foundation
import Testing
@testable import AirAlign

struct EngineAlertRuleTests {
    @Test func theLowPassFilterHasHalfASecondOfTimeConstant() {
        var driver = EngineDriver.started()

        driver.hold(20, for: 0.52)

        #expect(abs(driver.snapshot.tilt - 20 * (1 - exp(-0.52 / 0.5))) < 0.3)
    }

    @Test func irregularTimestampsKeepTheSameTimes() {
        var driver = EngineDriver.started()
        var generator = SeededGenerator(seed: 7)

        while driver.elapsedSinceMark < 60 {
            driver.jump(Double.random(in: 0.01...0.4, using: &generator))
            driver.send(.sample(driver.sample(tilt: 22)))
        }

        expectTimes(driver.alertTimes(level: 1), [30])
        expectTimes(driver.alertTimes(level: 2), [50])
    }

    @Test func staleAndBrokenSamplesAreIgnored() {
        var driver = EngineDriver.started()
        driver.hold(3, for: 2)
        let before = driver.snapshot

        driver.send(.sample(MotionSample(timestamp: driver.time - 1, pitch: -40)))
        driver.send(.sample(MotionSample(timestamp: driver.time + 0.04, pitch: .nan)))

        #expect(driver.snapshot.tilt == before.tilt)
    }

    @Test func insideTheHysteresisBandNothingChanges() {
        var inRange = EngineDriver.started()
        inRange.hold(11.5, for: 10)
        #expect(inRange.snapshot.phase == .inRange)

        var out = EngineDriver.started()
        out.hold(22, for: 5)
        out.hold(10, for: 10)
        #expect(out.snapshot.phase == .lookingDown)
        #expect(out.transitionTimes(to: .inRange).isEmpty)
    }

    @Test func leavingAgainAfterACorrectionCountsFromZero() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 20)
        driver.hold(0, for: 5)
        #expect(driver.snapshot.phase == .inRange)
        #expect(driver.snapshot.countdownProgress == nil)
        // Nothing sounded, so there is nothing to acknowledge.
        #expect(driver.corrections.isEmpty)
        driver.setMark()

        driver.hold(22, for: 35)

        expectTimes(driver.alertTimes(level: 1), [30])
    }

    @Test func theSnapshotCountsDownToEachAlert() {
        var driver = EngineDriver.started()

        driver.hold(22, for: 18.4)
        #expect(driver.snapshot.secondsToAlert == 12)
        #expect(abs((driver.snapshot.countdownProgress ?? 0) - 0.6) < 0.02)

        driver.hold(22, for: 17)
        #expect(driver.snapshot.phase == .alerted)
        #expect(driver.snapshot.countdownProgress == 1)
        #expect(driver.snapshot.secondsToAlert == 15)
        #expect(!driver.snapshot.isSilenced)

        driver.hold(22, for: 20)
        #expect(driver.snapshot.isSilenced)
        #expect(driver.snapshot.secondsToAlert == nil)
        #expect(driver.snapshot.countdownProgress == 1)

        // The silence ends at 230 and a new countdown fills from zero.
        driver.hold(22, for: 189.6)
        #expect(driver.snapshot.phase == .alerted)
        #expect(abs((driver.snapshot.countdownProgress ?? 0) - 0.5) < 0.05)
    }

    @Test func aCorrectionEndsTheSilenceAfterARepeat() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 52)
        driver.hold(0, for: 6)
        #expect(driver.snapshot.phase == .inRange)

        driver.hold(22, for: 205)

        // Corrected, so the new slump gets the usual wait from second 58.
        expectTimes(driver.alertTimes(level: 1).prefix(2).map { $0 }, [30, 88])
    }

    @Test func correctingResetsTheIgnoredCycles() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 282)
        driver.hold(0, for: 250)
        driver.setMark()

        driver.hold(22, for: 52)

        #expect(driver.alertTimes(level: 2).count == 1)
        #expect(driver.offerPauseTimes.isEmpty)
    }

    @Test func noMoreThanSixCyclesInARollingHour() {
        var driver = EngineDriver.started()
        for _ in 0..<6 {
            driver.hold(22, for: 32)
            driver.hold(0, for: 8)
        }
        #expect(driver.alertTimes(level: 1).count == 6)

        driver.hold(22, for: 100)
        #expect(driver.alertTimes(level: 1).count == 6)
        #expect(driver.snapshot.phase == .lookingDown)
        #expect(driver.snapshot.isSilenced)
        #expect(driver.snapshot.secondsToAlert == nil)
        #expect(driver.snapshot.countdownProgress == nil)

        // The first cycle leaves the window at 3630; the countdown starts there.
        driver.hold(22, for: 3_330)
        expectTimes(Array(driver.alertTimes(level: 1).dropFirst(6)), [3_660])
    }

    @Test func falseAlarmMarksTheAlertAndSilencesThreeMinutes() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 35)

        driver.send(.falseAlarm(at: driver.time))

        #expect(driver.record.alerts.map(\.falseAlarm) == [true])
        #expect(driver.snapshot.phase == .lookingDown)
        #expect(driver.snapshot.isSilenced)
        driver.hold(22, for: 215)
        #expect(driver.alertTimes(level: 2).isEmpty)
        expectTimes(driver.alertTimes(level: 1), [30, 245])
        #expect(driver.offerRecalibrationTimes.isEmpty)
    }

    @Test func aCorrectionAfterAFalseAlarmIsNotRecorded() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 35)
        driver.send(.falseAlarm(at: driver.time))

        driver.hold(0, for: 5)

        #expect(driver.record.alerts.first?.correctedAfter == nil)
        #expect(driver.corrections.isEmpty)
    }

    @Test func threeFalseAlarmsOfferRecalibrationOnce() {
        var driver = EngineDriver.started()
        for _ in 0..<4 {
            driver.hold(22, for: 215)
            driver.send(.falseAlarm(at: driver.time))
            // Pressing twice about the same alert counts once.
            driver.send(.falseAlarm(at: driver.time))
            driver.hold(0, for: 5)
        }

        #expect(driver.record.alerts.filter(\.falseAlarm).count == 4)
        #expect(driver.offerRecalibrationTimes.count == 1)
    }

    @Test func falseAlarmWithoutAnAlertDoesNothing() {
        var driver = EngineDriver.started()

        #expect(driver.send(.falseAlarm(at: driver.time)).isEmpty)
        #expect(!driver.snapshot.isSilenced)
    }

    @Test func snoozeMeasuresWithoutAlertingAndThenCountsFromZero() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 25)
        driver.send(.snooze(.fiveMinutes, at: driver.time))
        #expect(driver.snapshot.snooze?.remaining == 300)
        #expect(driver.snapshot.countdownProgress == nil)
        #expect(driver.snapshot.secondsToAlert == nil)

        // Snooze ends at 325 with the head still down.
        driver.hold(22, for: 340)

        #expect(driver.snapshot.snooze == nil)
        #expect(driver.transitionTimes(to: .alerted).count == 1)
        expectTimes(driver.alertTimes(level: 1), [355])
        #expect(abs(driver.snapshot.outSeconds - 364.6) <= 1)
    }

    @Test func snoozingAfterAnAlertDropsTheAlertButKeepsTheCorrection() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 35)

        driver.send(.snooze(.fifteenMinutes, at: driver.time))

        #expect(driver.snapshot.phase == .lookingDown)
        driver.hold(22, for: 30)
        #expect(driver.alertTimes(level: 2).isEmpty)
        driver.hold(0, for: 5)
        #expect(abs((driver.record.alerts.first?.correctedAfter ?? 0) - 35) <= 1)
        // No haptic while snoozed.
        #expect(driver.corrections.isEmpty)
    }

    @Test func cancellingASnoozeStartsTheCountdownOver() {
        var driver = EngineDriver.started()
        driver.send(.snooze(.thirtyMinutes, at: driver.time))
        driver.hold(22, for: 100)

        driver.send(.cancelSnooze(at: driver.time))
        driver.hold(22, for: 35)

        expectTimes(driver.alertTimes(level: 1), [130])
    }

    @Test func snoozeUntilTheSessionEndsNeverExpires() {
        var driver = EngineDriver.started()
        driver.send(.snooze(.untilSessionEnds, at: driver.time))

        driver.hold(22, for: 2_000)

        #expect(driver.snapshot.snooze == SnoozeState(duration: .untilSessionEnds, remaining: nil))
        #expect(driver.alertTimes(level: 1).isEmpty)
    }

    @Test func snoozeCanEndWhilePaused() {
        var driver = EngineDriver.started()
        driver.send(.snooze(.fiveMinutes, at: driver.time))
        driver.send(.beginPause(.call, at: driver.time))

        driver.silence(for: 400)

        #expect(driver.snapshot.phase == .paused)
        #expect(driver.snapshot.snooze == nil)
        driver.send(.endPause(.call, at: driver.time))
        driver.hold(0, for: 2.1)
        driver.setMark()
        driver.hold(22, for: 35)
        expectTimes(driver.alertTimes(level: 1), [30])
    }

    @Test func quietHoursMeasureWithoutAlerting() {
        // The session starts at 12:00 UTC and quiet hours end at 12:05.
        let quiet = QuietHours(isEnabled: true, startMinute: 11 * 60, endMinute: 12 * 60 + 5)
        var driver = EngineDriver.started(quietHours: quiet)

        driver.hold(22, for: 290)
        #expect(driver.snapshot.isQuietHours)
        #expect(driver.snapshot.phase == .lookingDown)
        #expect(driver.snapshot.secondsToAlert == nil)
        #expect(driver.alertTimes(level: 1).isEmpty)
        #expect(driver.snapshot.outSeconds > 285)

        driver.hold(22, for: 40)

        #expect(!driver.snapshot.isQuietHours)
        // Quiet until 298 seconds after the mark, then the usual wait.
        expectTimes(driver.alertTimes(level: 1), [328])
    }

    @Test func quietHoursStartingDropTheAlert() {
        let quiet = QuietHours(isEnabled: true, startMinute: 12 * 60 + 1, endMinute: 13 * 60)
        // The first alert lands before 12:01 and its repeat would land after.
        var driver = EngineDriver.started(wait: 45, quietHours: quiet)
        driver.hold(22, for: 50)
        #expect(driver.snapshot.phase == .alerted)

        driver.hold(22, for: 30)

        #expect(driver.snapshot.phase == .lookingDown)
        #expect(driver.alertTimes(level: 2).isEmpty)
        #expect(driver.notificationTimes.isEmpty)
    }

    @Test func turningTheHeadFreezesTheCountdown() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 15, yaw: 30)
        #expect(!driver.snapshot.isHeadTurned)

        driver.hold(22, for: 25, yaw: 70)
        #expect(driver.snapshot.isHeadTurned)
        #expect(driver.snapshot.phase == .lookingDown)
        #expect(driver.alertTimes(level: 1).isEmpty)
        #expect((driver.snapshot.countdownProgress ?? 0) < 0.55)

        driver.hold(22, for: 25, yaw: 70)

        // Frozen for 30 s, then that direction is the new front and counting goes on.
        #expect(!driver.snapshot.isHeadTurned)
        expectTimes(driver.alertTimes(level: 1), [60])
    }

    @Test func headTurnIsMeasuredFromCenterAcrossTheSeam() {
        var driver = EngineDriver()
        driver.start()
        driver.hold(0, for: 2.04, yaw: 170)

        driver.hold(0, for: 3, yaw: -170)
        #expect(!driver.snapshot.isHeadTurned)
        driver.hold(0, for: 3, yaw: -130)
        #expect(driver.snapshot.isHeadTurned)
    }

    @Test func rollIsRelativeToTheCenteredPose() {
        var driver = EngineDriver()
        driver.start()
        driver.hold(0, for: 2.04, roll: 4)

        driver.hold(0, for: 5, roll: 10)

        #expect(abs(driver.snapshot.roll - 6) < 0.1)
    }

    @Test func changingTheWaitStartsTheCountdownOver() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 25)

        driver.send(.updateConfiguration(
            EngineConfiguration(waitSeconds: 10, calendar: EngineDriver.utc), at: driver.time
        ))

        #expect(driver.alertTimes(level: 1).isEmpty)
        #expect(driver.record.waitSeconds == 10)
        driver.hold(22, for: 12)
        expectTimes(driver.alertTimes(level: 1), [35])
    }

    @Test func raisingTheLineAboveTheHeadClosesTheAlert() {
        var driver = EngineDriver.started()
        driver.hold(18, for: 35)

        driver.send(.updateConfiguration(
            EngineConfiguration(thresholdDegrees: 20, calendar: EngineDriver.utc), at: driver.time
        ))

        #expect(driver.snapshot.phase == .inRange)
        #expect(driver.snapshot.limit == 20)
        driver.hold(18, for: 60)
        #expect(driver.alertTimes(level: 2).isEmpty)
        #expect(driver.corrections.isEmpty)
        #expect(driver.record.alerts.first?.correctedAfter == nil)
    }

    @Test func recalibratingDuringASessionStartsOver() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 25)

        driver.send(.updateConfiguration(
            EngineConfiguration(neutralPitch: -22, calendar: EngineDriver.utc), at: driver.time
        ))
        driver.hold(22, for: 60)

        #expect(driver.snapshot.phase == .inRange)
        #expect(abs(driver.snapshot.tilt) < 0.1)
        #expect(driver.alertTimes(level: 1).isEmpty)
    }

    @Test func anAlertKeepsThePeakOfItsOwnCycle() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 235)
        driver.hold(30, for: 40)

        let peaks = driver.record.alerts.map(\.peakDegrees)

        #expect(peaks.count == 2)
        #expect(abs(peaks[0] - 22) < 0.1)
        #expect(abs(peaks[1] - 30) < 0.1)
    }
}

/// SplitMix64, so the jitter is the same on every run.
private struct SeededGenerator: RandomNumberGenerator {
    var seed: UInt64

    mutating func next() -> UInt64 {
        seed &+= 0x9E37_79B9_7F4A_7C15
        var value = seed
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
