import Foundation
import Testing
@testable import AirAlign

private struct SaveError: Error {}

private final class OnboardingFailingStore: SessionStore {
    func save(_ session: SessionRecord) async throws { throw SaveError() }
    func session(id: UUID) async throws -> SessionRecord? { nil }
    func deleteSession(id: UUID) async throws {}
    func sessionSummaries() async throws -> [SessionSummary] { [] }
    func dayTotals(on date: Date) async throws -> DayTotals { DayTotals() }
    func weekGrid(endingOn date: Date) async throws -> WeekGrid { throw SaveError() }
    func pattern(endingOn date: Date) async throws -> PatternFinding { .insufficientData(qualifyingDays: 0) }
    func save(_ calibration: CalibrationRecord) async throws { throw SaveError() }
    func latestCalibration() async throws -> CalibrationRecord? { nil }
    func exportData() async throws -> Data { Data() }
    func deleteAllData() async throws {}
    func closeOrphanedSessions() async throws -> Int { 0 }
}

struct OnboardingModelTests {
    private func count(_ name: String, in haptics: PreviewHapticsPlayer) -> Int {
        haptics.log.count { $0 == name }
    }

    @Test func calibratesByCapturingBothPoses() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .firstRun)

        harness.calibrate(model)

        #expect(model.step == .line)
        #expect(model.result?.neutralPitch == -5)
        #expect(model.result?.slumpedPitch == -27)
        #expect(model.result?.pitchSign == -1)
        #expect(model.threshold == 12)
        #expect(model.slumpMark.map { $0.rounded() } == 22)
        // Five seconds sitting, four slumping, one success each.
        #expect(count("calibrationPulse", in: harness.haptics) == 9)
        #expect(count("calibrationSucceeded", in: harness.haptics) == 2)
    }

    @Test func theCaptureWaitsWhileTheHeadMoves() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .recalibration)
        #expect(model.step == .neutral)

        for _ in 0..<80 {
            harness.feed(model, pitch: 0, seconds: 0.04)
            harness.feed(model, pitch: -12, seconds: 0.04)
        }

        #expect(model.step == .neutral)
        #expect(model.rejection == nil)
        #expect(!model.isSteady)
        #expect(model.capture.progress == 0)
        #expect(count("calibrationSucceeded", in: harness.haptics) == 0)

        harness.feed(model, pitch: -5, seconds: 6.5)

        #expect(model.step == .slump)
    }

    @Test func theSlumpWaitsUntilTheHeadDrops() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .recalibration)
        harness.feed(model, pitch: -5, seconds: 6.5)

        harness.feed(model, pitch: -6, seconds: 20)

        #expect(model.step == .slump)
        #expect(model.capture.progress == 0)
        harness.feed(model, pitch: -25, seconds: 6.5)
        #expect(model.step == .line)
    }

    @Test func noHeadphonesNeverCalibrates() {
        let harness = OnboardingHarness()
        harness.source.connectedDeviceName = nil
        let model = OnboardingModel(services: harness.services, kind: .firstRun)
        model.showConnect()

        #expect(model.sensorState == .waiting(hasDevice: false))
        model.startCalibration()

        #expect(model.step == .connect)
        #expect(model.result == nil)
    }

    @Test func silenceDropsTheCaptureAndSaysSo() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .recalibration)
        harness.feed(model, pitch: -5, seconds: 4)
        #expect(model.capture.isCounting)

        harness.source.currentTime += 2
        model.tick()

        #expect(model.sensorState == .waiting(hasDevice: true))
        #expect(!model.capture.isCounting)
        #expect(model.capture.samples.isEmpty)
        harness.feed(model, pitch: -5, seconds: 2)
        #expect(model.step == .neutral)
    }

    @Test func removingTheHeadphonesDropsTheCapture() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .recalibration)
        harness.feed(model, pitch: -5, seconds: 4)

        model.handle(.disconnected)

        #expect(model.sensorState != .ready)
        #expect(model.capture.samples.isEmpty)
    }

    @Test func skippingTheSlumpProposesTheDefaultLine() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .recalibration)
        harness.feed(model, pitch: -5, seconds: 6.5)

        model.skipSlump()

        #expect(model.step == .line)
        #expect(model.threshold == PostureRules.defaultThresholdDegrees)
        #expect(model.result?.slumpedPitch == nil)
        #expect(model.slumpMark == nil)
    }

    @Test func aSmallSlumpWarns() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .recalibration)
        harness.feed(model, pitch: -5, seconds: 6.5)

        // The capture starts once the head is still, a moment after it drops.
        harness.feed(model, pitch: -10, seconds: 8)

        #expect(model.result?.warnings == [.slumpTooSmall])
        #expect(model.threshold == 8)
    }

    @Test func theSlumpMarkKeepsTheLowestPoint() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .recalibration)
        harness.feed(model, pitch: 0, seconds: 6.5)

        harness.feed(model, pitch: -30, seconds: 3)
        harness.feed(model, pitch: -10, seconds: 0.5)

        #expect(model.step == .slump)
        #expect(model.tilt < 25)
        #expect(model.slumpMark.map { $0 > 29 } == true)
    }

    @Test func theTestAlertSoundsAfterThreeSecondsOut() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .firstRun)
        harness.calibrate(model)
        model.showAlertTest()

        harness.feed(model, pitch: -5, seconds: 2)
        #expect(model.playedChannels == nil)

        // The filter needs a moment to cross the line.
        harness.feed(model, pitch: -25, seconds: 2.5)
        #expect(model.playedChannels == nil)
        harness.feed(model, pitch: -25, seconds: 1.5)

        #expect(model.playedChannels == [.sound, .vibration])
        #expect(harness.alerts.log.count { $0 == "play" } == 1)
        #expect(count("postureAlert", in: harness.haptics) == 0)
    }

    @Test func theTestAlertRespectsTheSwitches() {
        let harness = OnboardingHarness(settings: AppSettings(soundOn: false, vibrationOn: false))
        let model = OnboardingModel(services: harness.services, kind: .firstRun)

        model.playAlertNow()

        #expect(model.playedChannels == [])
    }

    @Test func changingTheSoundCyclesAndReplays() {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .firstRun)

        model.changeSound()
        #expect(harness.settingsStore.settings.sound == .wood)
        model.changeSound()
        model.changeSound()

        #expect(harness.settingsStore.settings.sound == .drop)
        #expect(harness.alerts.log.count { $0 == "play" } == 3)
    }

    @Test func finishingSavesAndAsksForNotifications() async throws {
        let harness = OnboardingHarness()
        let date = Date(timeIntervalSince1970: 1_767_960_000)
        let model = OnboardingModel(services: harness.services, kind: .firstRun, now: { date })
        model.activate()
        harness.calibrate(model)
        model.threshold = 15

        #expect(await model.finish())
        #expect(await model.finish() == false)

        let saved = try #require(try await harness.store.latestCalibration())
        #expect(saved.date == date)
        #expect(saved.neutralPitch == -5)
        #expect(saved.thresholdDegrees == 12)
        #expect(harness.settingsStore.settings.thresholdDegrees == 15)
        #expect(harness.settingsStore.settings.hasCompletedOnboarding)
        #expect(await harness.notifier.authorization() == .authorized)
        #expect(!harness.source.isRunning)
        // The notification prompt brings the scene back to active.
        await model.refreshPermission()
        #expect(!harness.source.isRunning)
    }

    @Test func recalibratingLeavesOnboardingAndNotificationsAlone() async throws {
        let harness = OnboardingHarness()
        // A session already runs the source: the flow must not stop it.
        harness.source.start()
        let model = OnboardingModel(services: harness.services, kind: .recalibration)
        model.activate()
        harness.feed(model, pitch: -5, seconds: 6.5)
        harness.feed(model, pitch: -27, seconds: 6.5)

        #expect(await model.finish())

        #expect(!harness.settingsStore.settings.hasCompletedOnboarding)
        #expect(await harness.notifier.authorization() == .notDetermined)
        #expect(harness.source.stopCount == 0)
    }

    @Test func nothingIsSavedWithoutAResult() async throws {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .firstRun)

        #expect(await model.finish() == false)

        #expect(try await harness.store.latestCalibration() == nil)
        #expect(!harness.settingsStore.settings.hasCompletedOnboarding)
    }

    @Test func aFailedSaveKeepsTheFlowOpen() async {
        let harness = OnboardingHarness(store: OnboardingFailingStore())
        let model = OnboardingModel(services: harness.services, kind: .firstRun)
        harness.calibrate(model)

        #expect(await model.finish() == false)

        #expect(model.saveFailed)
        #expect(!model.isSaving)
        #expect(!harness.settingsStore.settings.hasCompletedOnboarding)
    }

    @Test func theSourceStartsOnlyWhenAllowed() async {
        let harness = OnboardingHarness()
        harness.source.authorization = .notDetermined
        let model = OnboardingModel(services: harness.services, kind: .firstRun)

        model.activate()
        #expect(harness.source.startCount == 0)
        #expect(model.sensorState == .needsPermission)

        await model.requestPermission()

        #expect(harness.source.promptCount == 1)
        #expect(harness.source.isRunning)
        model.shutdown()
        #expect(harness.source.stopCount == 1)
    }

    @Test func aDeniedPermissionIsSaid() async {
        let harness = OnboardingHarness()
        harness.source.authorization = .notDetermined
        harness.source.promptAnswer = .denied
        let model = OnboardingModel(services: harness.services, kind: .firstRun)

        await model.requestPermission()

        #expect(model.sensorState == .denied)
        #expect(!harness.source.isRunning)
    }

    @Test func followsTheSourceWhileRunning() async throws {
        let harness = OnboardingHarness()
        let model = OnboardingModel(services: harness.services, kind: .recalibration)
        let following = Task { await model.run() }
        // Only once the stream exists can events reach the model.
        while !harness.source.isRunning { await Task.yield() }

        harness.source.send(.sample(MotionSample(timestamp: 1_000, pitch: -5)))
        for _ in 0..<1_000 where !model.isReceiving { await Task.yield() }

        #expect(model.sensorState == .ready)
        following.cancel()
    }
}

struct OnboardingDemoTests {
    private func feed(_ demo: OnboardingDemo, _ harness: OnboardingHarness, seconds: TimeInterval) {
        for _ in 0..<Int((seconds * 25).rounded()) {
            harness.source.currentTime += 0.04
            demo.handle(.sample(MotionSample(timestamp: harness.source.currentTime, pitch: -demo.tilt)))
        }
    }

    @Test func theSliderDrivesARealEngineAndSavesNothing() async throws {
        let harness = OnboardingHarness()
        let demo = OnboardingDemo(services: harness.services)

        demo.start()
        #expect(demo.snapshot.phase == .centering)
        feed(demo, harness, seconds: 3)
        #expect(demo.snapshot.phase == .inRange)

        demo.tilt = 22
        #expect(harness.source.demoTilt == 22)
        feed(demo, harness, seconds: 3)
        #expect(demo.snapshot.phase == .lookingDown)
        feed(demo, harness, seconds: TimeInterval(OnboardingDemo.waitSeconds))

        #expect(demo.snapshot.phase == .alerted)
        #expect(harness.alerts.log.count { $0 == "play" } == 1)

        demo.tilt = 0
        feed(demo, harness, seconds: 6)
        #expect(demo.snapshot.phase == .inRange)
        #expect(count("returnedToRange", in: harness.haptics) == 1)

        demo.stop()
        #expect(!harness.source.isRunning)
        #expect(try await harness.store.sessionSummaries().isEmpty)
        #expect(try await harness.store.latestCalibration() == nil)
        #expect(!harness.settingsStore.settings.hasCompletedOnboarding)
    }

    private func count(_ name: String, in haptics: PreviewHapticsPlayer) -> Int {
        haptics.log.count { $0 == name }
    }
}
