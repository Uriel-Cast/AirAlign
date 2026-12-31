// Session lifecycle: centering, pauses, ending and the record.

import Foundation
import Testing
@testable import AirAlign

struct EngineSessionRuleTests {
    // MARK: Centering

    @Test func nothingHappensBeforeStart() {
        var driver = EngineDriver()

        driver.hold(22, for: 5)
        driver.send(.end(at: driver.time))
        driver.send(.snooze(.fiveMinutes, at: driver.time))

        #expect(driver.log.isEmpty)
        #expect(driver.engine.record == nil)
        #expect(driver.snapshot == EngineSnapshot(limit: 12))
    }

    @Test func startCentersForTwoSeconds() {
        var driver = EngineDriver()
        driver.start()
        #expect(driver.log.map(\.effect) == [.phaseChanged(from: .ready, to: .centering), .recordChanged])

        driver.hold(0, for: 1.9)
        #expect(driver.snapshot.phase == .centering)
        driver.hold(0, for: 0.2)

        #expect(driver.snapshot.phase == .inRange)
        #expect(driver.record.segments.allSatisfy { $0.start >= EngineDriver.startDate.addingTimeInterval(2) })
    }

    @Test func aMovingHeadDelaysCentering() {
        var driver = EngineDriver()
        driver.start()

        for _ in 0..<6 {
            driver.hold(-8, for: 0.4)
            driver.hold(8, for: 0.4)
        }
        #expect(driver.snapshot.phase == .centering)
        driver.hold(0, for: 2.1)

        #expect(driver.snapshot.phase == .inRange)
    }

    @Test func centeringRefreshesTheNeutralPose() {
        var driver = EngineDriver()
        driver.start()
        driver.hold(8, for: 2.04)
        #expect(driver.snapshot.phase == .inRange)

        driver.hold(8, for: 3)

        #expect(abs(driver.snapshot.tilt) < 0.1)
    }

    @Test func aVeryDifferentPoseAsksForConfirmation() {
        var driver = EngineDriver()
        driver.start()

        driver.hold(15, for: 5)

        #expect(driver.snapshot.phase == .centering)
        #expect(abs((driver.snapshot.postureDifferenceToConfirm ?? 0) - 15) < 0.1)
        let questions = driver.log.filter {
            if case .askPostureConfirmation = $0.effect { true } else { false }
        }
        #expect(questions.count == 1)

        driver.send(.confirmPosture(accepted: true, at: driver.time))

        #expect(driver.snapshot.phase == .inRange)
        #expect(driver.snapshot.postureDifferenceToConfirm == nil)
        driver.hold(15, for: 2)
        #expect(abs(driver.snapshot.tilt) < 0.1)
    }

    @Test func rejectingThePoseCentersAgain() {
        var driver = EngineDriver()
        driver.start()
        driver.hold(15, for: 3)

        driver.send(.confirmPosture(accepted: false, at: driver.time))

        #expect(driver.snapshot.phase == .centering)
        #expect(driver.snapshot.postureDifferenceToConfirm == nil)
        driver.hold(1, for: 3)
        #expect(driver.snapshot.phase == .inRange)
    }

    @Test func anAcceptedPoseIsNotQuestionedAfterAPause() {
        var driver = EngineDriver()
        driver.start()
        driver.hold(15, for: 3)
        driver.send(.confirmPosture(accepted: true, at: driver.time))
        driver.silence(for: 10)

        driver.hold(15, for: 2.1)

        #expect(driver.snapshot.phase == .inRange)
    }

    @Test func aSlumpedPoseAfterAPauseIsQuestioned() {
        var driver = EngineDriver.started()
        driver.send(.beginPause(.appInBackground, at: driver.time))
        driver.silence(for: 30)
        driver.send(.endPause(.appInBackground, at: driver.time))

        driver.hold(25, for: 3)

        #expect(driver.snapshot.phase == .centering)
        #expect(driver.snapshot.postureDifferenceToConfirm != nil)
    }

    // MARK: Pauses

    @Test(arguments: [PauseReason.call, .interruption, .airPodsRemoved, .appInBackground])
    func otherCausesPauseAtOnce(reason: PauseReason) {
        var driver = EngineDriver.started()

        driver.send(.beginPause(reason, at: driver.time))

        #expect(driver.snapshot.phase == .paused)
        #expect(driver.snapshot.pauseReason == reason)
        driver.hold(22, for: 40)
        #expect(driver.snapshot.phase == .paused)
        #expect(driver.alertTimes(level: 1).isEmpty)
        #expect(driver.snapshot.outSeconds == 0)

        driver.send(.endPause(reason, at: driver.time))
        #expect(driver.snapshot.phase == .centering)
        #expect(driver.snapshot.pauseReason == nil)
    }

    @Test func aShortWalkDoesNotPauseAndOnlyDelaysTheCountdown() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 15)
        driver.send(.beginPause(.walking, at: driver.time))
        driver.hold(22, for: 2)

        driver.send(.endPause(.walking, at: driver.time))
        driver.hold(22, for: 20)

        #expect(driver.transitionTimes(to: .paused).isEmpty)
        expectTimes(driver.alertTimes(level: 1), [32])
        // Those two seconds were still measured, in one piece.
        #expect(driver.record.segments.filter { $0.kind == .out }.count == 1)
        #expect(abs(driver.snapshot.outSeconds - 36.6) <= 0.5)
    }

    @Test func thePauseLastsUntilEveryCauseIsGone() {
        var driver = EngineDriver.started()
        driver.send(.beginPause(.call, at: driver.time))
        driver.silence(for: 5)
        driver.send(.beginPause(.airPodsRemoved, at: driver.time))
        driver.silence(for: 5)

        driver.send(.endPause(.call, at: driver.time))

        #expect(driver.snapshot.phase == .paused)
        #expect(driver.snapshot.pauseReason == .airPodsRemoved)
        driver.silence(for: 5)
        driver.send(.endPause(.airPodsRemoved, at: driver.time))
        #expect(driver.snapshot.phase == .centering)
        #expect(driver.record.segments.filter { $0.kind == .paused }.map(\.reason) == [.call, .airPodsRemoved])
        #expect(abs(driver.record.pausedSeconds - 15) < 0.1)
    }

    @Test func aCauseExplainsALostSignal() {
        var driver = EngineDriver.started()
        driver.silence(for: 4)
        #expect(driver.snapshot.pauseReason == .noSignal)

        driver.send(.beginPause(.airPodsRemoved, at: driver.time))

        #expect(driver.snapshot.pauseReason == .airPodsRemoved)
    }

    @Test func noSignalIsOnlyDetectedByTheEngine() {
        var driver = EngineDriver.started()

        driver.send(.beginPause(.noSignal, at: driver.time))

        #expect(driver.snapshot.phase == .inRange)
    }

    @Test func aLongGapBetweenSamplesIsAPauseEvenWithoutTicks() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 20)
        let out = driver.snapshot.outSeconds

        driver.jump(45)
        driver.send(.sample(driver.sample(tilt: 22)))

        #expect(driver.snapshot.phase == .centering)
        #expect(driver.snapshot.outSeconds == out)
        #expect(abs(driver.record.pausedSeconds - 45) < 0.1)
        #expect(driver.record.segments.last?.reason == .noSignal)
        #expect(driver.alertTimes(level: 1).isEmpty)
    }

    @Test func thePauseKeepsNoCorrectionForAnOpenAlert() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 35)

        driver.silence(for: 20)
        driver.hold(0, for: 10)

        #expect(driver.record.alerts.first?.correctedAfter == nil)
        #expect(driver.corrections.isEmpty)
    }

    @Test func aSessionWithoutAMeasuredMinuteIsDiscarded() {
        var driver = EngineDriver.started()
        driver.hold(0, for: 20)

        driver.silence(for: 700)

        #expect(driver.snapshot.phase == .ended)
        #expect(driver.endedEffects.first?.discard == true)
    }

    @Test func tenMinutesPausedEndsTheSession() {
        var driver = EngineDriver.started()
        driver.hold(0, for: 90)

        driver.silence(for: 700)

        #expect(driver.snapshot.phase == .ended)
        expectTimes(driver.transitionTimes(to: .ended), [690])
        #expect(driver.record.endReason == .pausedTooLong)
        let pauseStart = driver.record.segments.last!.start
        #expect(abs(driver.record.end!.timeIntervalSince(pauseStart) - 600) < 0.001)
        #expect(driver.endedEffects.count == 1)
        #expect(driver.endedEffects.first?.discard == false)
    }

    @Test func syncingTheClockAfterSleepEndsALongPause() {
        var driver = EngineDriver.started()
        driver.hold(0, for: 90)
        driver.send(.beginPause(.appInBackground, at: driver.time))

        // The input clock stood still while the wall clock moved two hours.
        driver.send(.syncClock(date: EngineDriver.startDate.addingTimeInterval(7_200), at: driver.time + 1))

        #expect(driver.snapshot.phase == .ended)
        #expect(driver.record.endReason == .pausedTooLong)
        #expect(abs(driver.record.end!.timeIntervalSince(EngineDriver.startDate) - 692) < 1)
    }

    @Test func syncingTheClockReanchorsDates() {
        var driver = EngineDriver.started()
        driver.send(.beginPause(.appInBackground, at: driver.time))

        driver.send(.syncClock(date: EngineDriver.startDate.addingTimeInterval(300), at: driver.time))
        driver.send(.endPause(.appInBackground, at: driver.time))

        #expect(driver.snapshot.phase == .centering)
        #expect(abs(driver.snapshot.elapsed - 300) < 0.001)
        #expect(abs(driver.record.pausedSeconds - 298) < 0.1)
    }

    // MARK: End

    // The argument is measured time: the two centering seconds do not count.
    @Test(arguments: [(58.0, true), (62.0, false)])
    func shortSessionsAreDiscarded(measured: Double, discard: Bool) {
        var driver = EngineDriver.started()
        driver.hold(0, for: measured)

        driver.send(.end(at: driver.time))

        #expect(driver.endedEffects.map(\.discard) == [discard])
    }

    @Test func endingClosesTheRecord() {
        var driver = EngineDriver.started()
        driver.hold(0, for: 63)

        let effects = driver.send(.end(at: driver.time))

        #expect(effects.first == .phaseChanged(from: .inRange, to: .ended))
        #expect(effects.count == 2)
        let record = driver.record
        #expect(record.endReason == .user)
        #expect(abs(record.end!.timeIntervalSince(record.start) - 65.04) < 0.01)
        #expect(TraceCodec.decode(record.trace).count == 14)
        #expect(driver.send(.tick(at: driver.time + 1)).isEmpty)
        #expect(driver.snapshot.phase == .ended)
    }

    @Test func endingWhilePausedKeepsThePause() {
        var driver = EngineDriver.started()
        driver.hold(0, for: 60)
        driver.send(.beginPause(.call, at: driver.time))
        driver.silence(for: 30)

        driver.send(.end(at: driver.time))

        #expect(driver.snapshot.phase == .ended)
        #expect(driver.record.endReason == .user)
        #expect(abs(driver.record.pausedSeconds - 30) < 0.1)
        #expect(abs(driver.record.measuredSeconds - 60) < 0.1)
        #expect(driver.record.lastKnownDate == driver.record.end)
    }

    @Test func aNewSessionStartsClean() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 70)
        driver.send(.end(at: driver.time))
        let first = driver.record.id

        driver.start()

        #expect(driver.snapshot.phase == .centering)
        #expect(driver.record.id != first)
        #expect(driver.record.alerts.isEmpty)
        #expect(!driver.snapshot.isSilenced)
        #expect(driver.snapshot.outSeconds == 0)
    }

    @Test func startingTwiceChangesNothing() {
        var driver = EngineDriver.started()
        let id = driver.record.id

        #expect(driver.send(.start(at: driver.time, date: .now)).isEmpty)
        #expect(driver.record.id == id)
    }

    // MARK: Record

    @Test func theRecordIsUpToDateWhileRunning() {
        var driver = EngineDriver.started()
        driver.hold(0, for: 30)
        driver.hold(22, for: 30)
        let record = driver.record

        #expect(record.end == nil)
        #expect(record.segments.map(\.kind) == [.inRange, .out])
        #expect(abs(record.lastKnownDate.timeIntervalSince(record.start) - 62.04) < 0.1)
        #expect(record.thresholdDegrees == 12)
        #expect(record.waitSeconds == 30)
        let saves = driver.log.filter { $0.effect == .recordChanged }.count
        // At least one write per trace point, far fewer than one per sample.
        #expect(saves >= 12 && saves < 25)
    }

    @Test func theTraceHoldsFiveSecondMeansAndGaps() {
        var driver = EngineDriver.started()
        driver.hold(10, for: 18)
        driver.silence(for: 20)
        driver.send(.end(at: driver.time))

        let trace = TraceCodec.decode(driver.record.trace)

        #expect(trace.count == 9)
        // Window 0 is centering plus the first moments of measuring.
        #expect(trace[2] == 10)
        #expect(trace[3] == 10)
        #expect(trace[5] == nil)
        #expect(trace[7] == nil)
    }

    @Test func alertsAreRecordedWithTimePeakAndLevel() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 40)
        driver.hold(27, for: 15)

        let alert = driver.record.alerts.first!

        #expect(driver.record.alerts.count == 1)
        #expect(alert.level == 2)
        #expect(abs(alert.peakDegrees - 27) < 0.1)
        #expect(abs(alert.time.timeIntervalSince(driver.record.start) - 32.4) < 1)
        #expect(alert.correctedAfter == nil)
    }

    @Test func aCorrectionCoversEveryAlertOfTheEpisode() {
        var driver = EngineDriver.started()
        driver.hold(22, for: 265)

        driver.hold(0, for: 5)

        let after = driver.record.alerts.compactMap(\.correctedAfter)
        #expect(after.count == 2)
        #expect(after[0] > AlertRecord.correctionLimit)
        #expect(after[1] < 10)
        #expect(driver.corrections == [after[0]])
    }
}
