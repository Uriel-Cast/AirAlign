import CoreHaptics
import Foundation
import Testing
@testable import AirAlign

private final class FakeHapticOutput: HapticOutput {
    var isSupported = true
    var succeeds = true
    private(set) var played: [[HapticTap]] = []

    func play(_ taps: [HapticTap]) -> Bool {
        played.append(taps)
        return succeeds
    }

    func stop() {}
}

private func values(_ taps: [HapticTap]) -> [[Float]] {
    taps.map { [$0.intensity, $0.sharpness] }
}

struct DeviceHapticVocabularyTests {
    @Test func matchesTheDesignTable() {
        #expect(values(HapticVocabulary.limitDegreeStep) == [[0.4, 0.7]])
        #expect(values(HapticVocabulary.limitProposalCrossed) == [[1.0, 0.4]])
        #expect(HapticVocabulary.rockerOn.map(\.intensity) == [0.5, 0.9])
        #expect(HapticVocabulary.rockerOn.map(\.time) == [0, 0.06])
        #expect(values(HapticVocabulary.rockerOff) == [[0.8, 0.2]])
    }

    @Test(arguments: [(10, Float(0.5)), (15, 0.8), (20, 0.5), (30, 0.8), (45, 0.5), (60, 0.8), (90, 0.5)])
    func wheelNotchesAreDryAndMarkedOnes(seconds: Int, intensity: Float) {
        #expect(values(HapticVocabulary.wheelNotch(seconds: seconds)) == [[intensity, 0.9]])
    }

    @Test func alertFollowsTheUsersRhythm() {
        let taps = HapticVocabulary.postureAlert(rhythm: .heartbeat)

        #expect(taps.map(\.time) == AlertRhythm.heartbeat.offsets)
        #expect(taps.allSatisfy { $0.intensity == 0.9 && $0.sharpness == 0.5 })
    }

    @Test func buildsTransientCoreHapticsEvents() throws {
        let events = HapticVocabulary.events(for: HapticVocabulary.rockerOn)

        #expect(events.map(\.relativeTime) == [0, 0.06])
        #expect(events.allSatisfy { $0.type == .hapticTransient })
        let parameters = try #require(events.last).eventParameters
        #expect(parameters.first { $0.parameterID == .hapticIntensity }?.value == 0.9)
        #expect(parameters.first { $0.parameterID == .hapticSharpness }?.value == 0.6)
        _ = try HapticVocabulary.pattern(for: HapticVocabulary.postureAlert(rhythm: .threeShort))
    }
}

struct DeviceHapticPlayerTests {
    private func playEverything(_ player: CoreHapticsPlayer) {
        player.limitDegreeStep()
        player.limitProposalCrossed()
        player.wheelNotch(seconds: 30)
        player.rockerOn()
        player.rockerOff()
        player.languageChanged()
        player.calibrationPulse()
        player.calibrationSucceeded()
        player.postureAlert(rhythm: .twoTaps)
        player.returnedToRange()
    }

    @Test func playsEveryRowWhenEnabled() {
        let output = FakeHapticOutput()

        playEverything(CoreHapticsPlayer(output: output))

        #expect(output.played.count == 10)
    }

    @Test func disabledIsSilentExceptWhileRecordingARhythm() {
        let output = FakeHapticOutput()
        let player = CoreHapticsPlayer(output: output)
        player.isEnabled = false

        playEverything(player)
        #expect(output.played.isEmpty)
        #expect(!player.playPostureAlert(rhythm: .twoTaps))

        player.rhythmStrike()
        #expect(output.played == [HapticVocabulary.rhythmStrike])
    }

    @Test func unsupportedHardwareIsLeftAlone() {
        let output = FakeHapticOutput()
        output.isSupported = false
        let player = CoreHapticsPlayer(output: output)

        playEverything(player)
        player.rhythmStrike()

        #expect(!player.isSupported)
        #expect(output.played.isEmpty)
        #expect(!player.playPostureAlert(rhythm: .twoTaps))
    }

    @Test func saysWhetherTheAlertPlayed() {
        let output = FakeHapticOutput()
        let player = CoreHapticsPlayer(output: output)

        #expect(player.playPostureAlert(rhythm: .twoTaps))
        output.succeeds = false
        #expect(!player.playPostureAlert(rhythm: .twoTaps))
    }

    /// The simulator has no haptic engine; the real output must degrade quietly.
    @Test func theRealPlayerNeverFails() {
        let player = CoreHapticsPlayer()

        playEverything(player)
        player.rhythmStrike()
        player.stop()
    }
}
