import Foundation
import SwiftUI
import Testing
@testable import AirAlign

struct SessionControllerTests {
    // MARK: - A whole session

    @Test func sessionFromStartToSavedSummary() async throws {
        let harness = try await SessionHarness.measuring()
        let controller: SessionController = harness.controller
        #expect(harness.motion.isRunning)
        #expect(harness.keepsAwake == [true])

        harness.hold(2, for: 70)
        harness.hold(22, for: 32)
        #expect(controller.snapshot.phase == .alerted)
        #expect(harness.alerts.log.contains("play"))
        #expect(controller.alertChannels == [.sound, .vibration])

        harness.hold(2, for: 6)
        #expect(controller.snapshot.phase == .inRange)
        #expect(controller.alertChannels.isEmpty)
        #expect(harness.haptics.log == ["returnedToRange"])

        controller.end()
        await controller.waitForPersistence()

        let finished = try #require(controller.finishedSession)
        let saved = try #require(try await harness.store.session(id: finished.id))
        #expect(saved.endReason == .user)
        #expect(saved.end != nil)
        #expect(saved.alerts.count == 1)
        #expect(saved.alerts.first?.correctedAfter != nil)
        #expect(saved.measuredSeconds > 100)
        #expect(saved.outSeconds > 30)
        #expect(!saved.trace.isEmpty)
        #expect(!controller.isSessionActive)
        #expect(!harness.motion.isRunning)
        #expect(harness.keepsAwake.last == false)
        #expect(!controller.wasTooShort)

        let language = harness.services.language
        #expect(SummaryScreen.title(of: saved, language: language) == "Under a minute out of your range")

        await controller.refreshToday()
        #expect(controller.todayTotals.measuredSeconds == saved.measuredSeconds)
    }

    @Test func runningSessionIsSavedAsItGoes() async throws {
        let harness = try await SessionHarness.measuring()
        harness.hold(0, for: 70)
        await harness.controller.waitForPersistence()

        let record = try #require(harness.controller.record)
        let saved = try #require(try await harness.store.session(id: record.id))
        #expect(saved.end == nil)
        #expect(saved.measuredSeconds > 60)
    }

    // MARK: - Starting and ending

    @Test func startNeedsHeadphonesAndPermission() async throws {
        let harness = try SessionHarness()
        harness.motion.connectedDeviceName = nil
        #expect(await harness.controller.start() == false)

        harness.motion.connectedDeviceName = "AirPods Pro"
        harness.motion.authorization = .denied
        #expect(await harness.controller.start() == false)
        #expect(!harness.controller.isSessionActive)
        #expect(harness.keepsAwake.isEmpty)

        harness.motion.authorization = .authorized
        #expect(await harness.controller.start())
        #expect(harness.controller.snapshot.phase == .centering)
        // A second start leaves the running session alone.
        #expect(await harness.controller.start() == false)
    }

    @Test func sessionUsesTheStoredCalibrationAndTheLine() async throws {
        let store = try SwiftDataSessionStore.inMemory()
        try await store.save(CalibrationRecord(
            date: SessionHarness.startDate, neutralPitch: -6, slumpedPitch: -26, pitchSign: -1, thresholdDegrees: 11
        ))
        var settings = AppSettings(hasCompletedOnboarding: true)
        settings.thresholdDegrees = 15
        let harness = try SessionHarness(settings: settings, store: store)
        #expect(await harness.controller.start())

        #expect(harness.controller.snapshot.limit == 15)
        // Six degrees down is the neutral pose of this calibration.
        harness.hold(6, for: 2.2)
        #expect(harness.controller.snapshot.phase == .inRange)
        #expect(abs(harness.controller.snapshot.tilt) < 0.5)
    }

    @Test func shortSessionIsDiscardedAndSaysSo() async throws {
        let harness = try await SessionHarness.measuring()
        harness.hold(0, for: 20)
        harness.controller.end()

        #expect(try await harness.savedSessions().isEmpty)
        #expect(harness.controller.finishedSession == nil)
        #expect(harness.controller.wasTooShort)
        #expect(harness.keepsAwake.last == false)
    }

    @Test func cancellingWhileCenteringSaysNothing() async throws {
        let harness = try SessionHarness()
        #expect(await harness.controller.start())
        harness.controller.end()

        #expect(try await harness.savedSessions().isEmpty)
        #expect(!harness.controller.wasTooShort)
        #expect(!harness.controller.isSessionActive)
    }

    @Test func orphanedSessionIsClosedAtLaunch() async throws {
        let store = try SwiftDataSessionStore.inMemory()
        let start = SessionHarness.startDate.addingTimeInterval(-3_600)
        let orphan = SessionRecord(
            start: start, thresholdDegrees: 12, waitSeconds: 30,
            segments: [SegmentRecord(kind: .inRange, start: start, end: start.addingTimeInterval(600))]
        )
        try await store.save(orphan)

        let harness = try SessionHarness(store: store)
        await harness.controller.waitForPersistence()

        let closed = try #require(try await store.session(id: orphan.id))
        #expect(closed.endReason == .appTerminated)
        #expect(closed.end == start.addingTimeInterval(600))
    }

    // MARK: - Alerts

    @Test func repeatPostsTheNotificationAndNamesIt() async throws {
        let harness = try await SessionHarness.measuring()
        harness.hold(22, for: 52)

        #expect(harness.notifier.log == ["postPostureReminder"])
        #expect(harness.controller.alertChannels == [.sound, .vibration, .notification])
    }

    @Test func switchedOffChannelsAreNotUsed() async throws {
        var settings = AppSettings(hasCompletedOnboarding: true)
        settings.soundOn = false
        settings.notificationOn = false
        let harness = try await SessionHarness.measuring(settings: settings)
        harness.hold(22, for: 52)

        #expect(harness.notifier.log.isEmpty)
        #expect(harness.controller.alertChannels == .vibration)
    }

    @Test func falseAlarmSilencesAndThreeOfThemOfferRecalibration() async throws {
        let harness = try await SessionHarness.measuring()
        let controller: SessionController = harness.controller

        harness.hold(22, for: 32)
        controller.reportFalseAlarm()
        #expect(controller.snapshot.phase == .lookingDown)
        #expect(controller.isFalseAlarmNoted)
        #expect(controller.alertChannels.isEmpty)
        #expect(harness.alerts.log.last == "stop")
        #expect(controller.offer == nil)

        for _ in 0..<2 {
            harness.hold(22, for: 215)
            #expect(controller.snapshot.phase == .alerted)
            controller.reportFalseAlarm()
        }
        #expect(controller.offer == .recalibration)
        controller.dismissOffer()
        #expect(controller.offer == nil)
    }

    @Test func threeIgnoredCyclesOfferASnooze() async throws {
        let harness = try await SessionHarness.measuring()
        harness.hold(22, for: 700)
        #expect(harness.controller.offer == .pause)

        harness.controller.snooze(.thirtyMinutes)
        #expect(harness.controller.offer == nil)
        #expect(harness.controller.snapshot.snooze?.duration == .thirtyMinutes)

        harness.controller.cancelSnooze()
        #expect(harness.controller.snapshot.snooze == nil)
    }

    @Test func notificationActionSnoozesFifteenMinutes() async throws {
        let harness = try await SessionHarness.measuring()

        harness.notifier.send(.snoozeRequested)

        #expect(await harness.eventually { harness.controller.snapshot.snooze?.duration == .fifteenMinutes })
    }

    @Test func notificationActionWithoutASessionDoesNothing() throws {
        let harness = try SessionHarness()
        harness.controller.receive(NotifierAction.snoozeRequested)
        #expect(!harness.controller.isSessionActive)
    }

    // MARK: - Pauses

    @Test func removingAirPodsPausesAndPuttingThemBackResumes() async throws {
        let harness = try await SessionHarness.measuring()

        harness.controller.receive(.disconnected)
        #expect(harness.controller.snapshot.phase == .paused)
        #expect(harness.controller.snapshot.pauseReason == .airPodsRemoved)

        harness.controller.receive(.connected(deviceName: "AirPods Pro"))
        #expect(harness.controller.snapshot.phase == .centering)
    }

    @Test func causeAlreadyThereIsSentAgainAtStart() async throws {
        let harness = try SessionHarness()
        harness.controller.receive(.call(true))

        #expect(await harness.controller.start())

        #expect(harness.controller.snapshot.phase == .paused)
        #expect(harness.controller.snapshot.pauseReason == .call)
    }

    @Test func eventsFromTheSourceReachTheSession() async throws {
        let harness = try await SessionHarness.measuring()

        harness.motion.send(.call(true))

        #expect(await harness.eventually { harness.controller.snapshot.pauseReason == .call })
    }

    @Test func walkingPausesAfterAWhile() async throws {
        let harness = try await SessionHarness.measuring()
        harness.controller.receive(.walking(true))
        harness.hold(0, for: 4)
        #expect(harness.controller.snapshot.pauseReason == .walking)

        harness.controller.receive(.walking(false))
        #expect(harness.controller.snapshot.phase == .centering)
    }

    @Test func tickRestartsAStoppedSource() async throws {
        let harness = try await SessionHarness.measuring()
        harness.motion.stop()

        harness.controller.tick()

        #expect(harness.motion.isRunning)
    }

    // MARK: - Background (mode B)

    @Test func leavingTheScreenPausesWithOneNotice() async throws {
        let harness = try await SessionHarness.measuring()
        harness.hold(0, for: 70)
        // The notification permission is read when the app is active.
        await harness.controller.sceneChanged(to: .active)

        await harness.controller.sceneChanged(to: .background)
        await harness.controller.sceneChanged(to: .background)

        #expect(harness.controller.snapshot.pauseReason == .appInBackground)
        #expect(harness.notifier.log == ["postPausedInBackground"])

        harness.sleep(120)
        await harness.controller.sceneChanged(to: .active)

        #expect(harness.controller.snapshot.phase == .centering)
        #expect(harness.notifier.log == ["postPausedInBackground", "cancelAll"])
        #expect(harness.keepsAwake.last == true)

        harness.hold(0, for: 2.2)
        harness.controller.end()
        await harness.controller.waitForPersistence()
        let finished = try #require(harness.controller.finishedSession)
        let saved = try #require(try await harness.store.session(id: finished.id))
        #expect(abs(saved.pausedSeconds - 120) < 2)
        #expect(saved.segments.contains { $0.reason == .appInBackground })
    }

    @Test func longAbsenceEndsTheSession() async throws {
        let harness = try await SessionHarness.measuring()
        harness.hold(0, for: 70)
        await harness.controller.sceneChanged(to: .background)
        harness.sleep(3_600)

        await harness.controller.sceneChanged(to: .active)
        await harness.controller.waitForPersistence()

        #expect(!harness.controller.isSessionActive)
        #expect(harness.keepsAwake.last == false)
        let finished = try #require(harness.controller.finishedSession)
        let saved = try #require(try await harness.store.session(id: finished.id))
        #expect(saved.endReason == .pausedTooLong)
    }

    @Test func noPausedNoticeWithNotificationsOff() async throws {
        var settings = AppSettings(hasCompletedOnboarding: true)
        settings.notificationOn = false
        let harness = try await SessionHarness.measuring(settings: settings)

        await harness.controller.sceneChanged(to: .background)

        #expect(harness.controller.snapshot.phase == .paused)
        #expect(harness.notifier.log.isEmpty)
    }

    @Test func noPausedNoticeInQuietHours() async throws {
        var settings = AppSettings(hasCompletedOnboarding: true)
        settings.quietHours = QuietHours(isEnabled: true, startMinute: 0, endMinute: 24 * 60 - 1)
        let harness = try await SessionHarness.measuring(settings: settings)

        await harness.controller.sceneChanged(to: .background)

        #expect(harness.notifier.log.isEmpty)
    }

    @Test func leavingWithoutASessionDoesNothing() async throws {
        let harness = try SessionHarness()
        harness.motion.start()

        await harness.controller.sceneChanged(to: .background)

        #expect(harness.motion.isRunning)
        #expect(harness.notifier.log.isEmpty)
        await harness.controller.sceneChanged(to: .active)
        #expect(await harness.controller.start())
        #expect(harness.controller.snapshot.phase == .centering)
    }

    @Test func homeScreenSearchesForHeadphones() async throws {
        let harness = try SessionHarness()
        harness.motion.connectedDeviceName = nil

        await harness.controller.screenAppeared()

        #expect(harness.motion.isRunning)
    }

    // MARK: - Calibration and settings

    @Test func calibrationPausesAndItsResultIsUsed() async throws {
        let harness = try await SessionHarness.measuring()
        let controller: SessionController = harness.controller

        harness.services.isCalibrating = true
        await controller.calibrationChanged()
        #expect(controller.snapshot.phase == .paused)
        #expect(controller.snapshot.pauseReason == .interruption)

        try await harness.store.save(CalibrationRecord(
            date: harness.now, neutralPitch: -5, slumpedPitch: -30, pitchSign: -1, thresholdDegrees: 14
        ))
        harness.services.updateSettings { $0.thresholdDegrees = 14 }
        harness.motion.stop()
        harness.services.isCalibrating = false
        await controller.calibrationChanged()

        #expect(controller.snapshot.phase == .centering)
        #expect(controller.snapshot.limit == 14)
        #expect(harness.motion.isRunning)
        harness.hold(5, for: 2.2)
        #expect(controller.snapshot.phase == .inRange)
        #expect(abs(controller.snapshot.tilt) < 0.5)
    }

    @Test func realInterruptionOutlastsTheCalibration() async throws {
        let harness = try await SessionHarness.measuring()

        harness.services.isCalibrating = true
        await harness.controller.calibrationChanged()
        harness.controller.receive(.interruption(true))
        harness.services.isCalibrating = false
        await harness.controller.calibrationChanged()
        #expect(harness.controller.snapshot.pauseReason == .interruption)

        harness.controller.receive(.interruption(false))
        #expect(harness.controller.snapshot.phase == .centering)
    }

    @Test func calibrationFlagIsObserved() async throws {
        let harness = try await SessionHarness.measuring()

        harness.services.isCalibrating = true
        #expect(await harness.eventually { harness.controller.snapshot.phase == .paused })

        harness.services.isCalibrating = false
        #expect(await harness.eventually { harness.controller.snapshot.phase == .centering })
    }

    @Test func settingsChangeReachesTheRunningSession() async throws {
        let harness = try await SessionHarness.measuring()

        harness.services.updateSettings {
            $0.thresholdDegrees = 18
            $0.waitSeconds = 60
        }

        #expect(await harness.eventually { harness.controller.snapshot.limit == 18 })
        #expect(harness.controller.record?.waitSeconds == 60)
    }
}
