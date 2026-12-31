// The acceptance table of design section 12, with S = 30 and T = 12.

import Foundation
import Testing
@testable import AirAlign

struct EngineAcceptanceTests {
    @Test func sustainedSlumpFollowsTheAlertCycle() {
        var driver = EngineDriver.started()

        driver.hold(22, for: 265)

        expectTimes(driver.alertTimes(level: 1), [30, 260])
        expectTimes(driver.alertTimes(level: 2), [50])
        expectTimes(driver.notificationTimes, [50])
        #expect(driver.snapshot.phase == .alerted)
    }

    @Test func thirdIgnoredCycleSilencesTenMinutesAndOffersAPause() {
        var driver = EngineDriver.started()

        driver.hold(22, for: 1_150)

        expectTimes(driver.alertTimes(level: 1), [30, 260, 490, 1_140])
        expectTimes(driver.alertTimes(level: 2), [50, 280, 510])
        expectTimes(driver.offerPauseTimes, [510])
    }

    @Test func correctingAfterOneAlertReturnsInThreeSeconds() {
        var driver = EngineDriver.started()

        driver.hold(22, for: 32)
        driver.hold(2, for: 40)

        expectTimes(driver.alertTimes(level: 1), [30])
        #expect(driver.alertTimes(level: 2).isEmpty)
        expectTimes(driver.transitionTimes(to: .inRange), [35])
        #expect(driver.corrections.count == 1)
        #expect(abs((driver.corrections.first ?? 0) - 2) <= 1)
        #expect(driver.record.alerts.first?.correctedAfter == driver.corrections.first)
    }

    @Test func oscillationAroundTheLineDoesNotRestartTheCountdown() {
        var driver = EngineDriver.started()
        driver.hold(14, for: 2)
        #expect(driver.snapshot.phase == .lookingDown)

        var progress: [Double] = []
        for _ in 0..<13 {
            driver.hold(11, for: 1)
            progress.append(driver.snapshot.countdownProgress ?? -1)
            driver.hold(13, for: 1)
            progress.append(driver.snapshot.countdownProgress ?? -1)
        }
        driver.hold(11, for: 4)

        #expect(driver.transitionTimes(to: .lookingDown).count == 1)
        #expect(driver.transitionTimes(to: .inRange).isEmpty)
        #expect(zip(progress, progress.dropFirst()).allSatisfy { $0 < $1 })
        expectTimes(driver.alertTimes(level: 1), [30])
    }

    @Test func aShortDipFreezesTheCountdownAndThenContinues() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 15)

        driver.hold(2, for: 1)
        let during = driver.snapshot.countdownProgress ?? 0
        driver.hold(22, for: 20)

        #expect(during >= 0.48 && during <= 0.55)
        #expect(driver.transitionTimes(to: .inRange).isEmpty)
        expectTimes(driver.alertTimes(level: 1), [30.7], tolerance: 0.5)
    }

    @Test func walkingPausesAndRestartsTheCountdown() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 15)

        driver.send(.beginPause(.walking, at: driver.time))
        driver.hold(22, for: 25)

        expectTimes(driver.transitionTimes(to: .paused), [18])
        #expect(driver.snapshot.pauseReason == .walking)
        #expect(driver.snapshot.countdownProgress == nil)
        #expect(driver.alertTimes(level: 1).isEmpty)
        // Walking time counts neither way, the three seconds of delay included.
        #expect(abs(driver.snapshot.outSeconds - 14.6) <= 0.5)
        #expect(abs(driver.record.pausedSeconds - 25) <= 0.5)

        driver.send(.endPause(.walking, at: driver.time))
        #expect(driver.snapshot.phase == .centering)
        driver.hold(0, for: 2.1)
        driver.setMark()
        driver.hold(22, for: 35)

        expectTimes(driver.alertTimes(level: 1), [30])
    }

    @Test func threeSecondsWithoutSamplesPausesAndNeverCountsInRange() {
        var driver = EngineDriver.started()
        driver.hold(0, for: 10)
        let measured = driver.snapshot.inRangeSeconds

        driver.silence(for: 2)
        #expect(driver.snapshot.phase == .inRange)
        driver.silence(for: 60)

        expectTimes(driver.transitionTimes(to: .paused), [13])
        #expect(driver.snapshot.pauseReason == .noSignal)
        #expect(driver.snapshot.inRangeSeconds == measured)
        #expect(abs(driver.record.pausedSeconds - 62) <= 0.5)
    }
}
