import AVFAudio
import Foundation
import Testing
@testable import AirAlign

private final class FakeToneOutput: ToneOutput {
    var succeeds = true
    private(set) var played: [Data] = []
    private(set) var stops = 0
    private(set) var releases = 0

    func play(_ wav: Data) -> Bool {
        played.append(wav)
        return succeeds
    }

    func stop() { stops += 1 }
    func release() { releases += 1 }
}

struct DeviceToneSynthesisTests {
    private let rate = ToneSynthesizer.sampleRate

    @Test(arguments: AlertSound.allCases)
    func toneIsAudibleBoundedAndClickFree(sound: AlertSound) {
        let tone = ToneSynthesizer.tone(sound)

        #expect(tone.count == Int((ToneSynthesizer.duration(of: sound) * rate).rounded()))
        #expect(abs((tone.map(abs).max() ?? 0) - ToneSynthesizer.peak) < 0.001)
        #expect(tone.first == 0)
        #expect(tone.last == 0)
    }

    @Test func soundsDiffer() {
        let tones = AlertSound.allCases.map { ToneSynthesizer.tone($0) }

        #expect(Set(tones).count == AlertSound.allCases.count)
    }

    @Test(arguments: AlertRhythm.Preset.allCases)
    func everyTapStartsOnTime(preset: AlertRhythm.Preset) {
        let rhythm = preset.rhythm
        let buffer = ToneSynthesizer.render(.wood, rhythm: rhythm)
        let toneLength = ToneSynthesizer.tone(.wood).count

        let last = Int((rhythm.offsets.last! * rate).rounded())
        #expect(buffer.count == last + toneLength)
        for offset in rhythm.offsets {
            let start = Int((offset * rate).rounded())
            // Wood taps in the presets do not overlap: silence, then sound.
            if start > 0 { #expect(buffer[start - 1] == 0) }
            #expect(buffer[start..<start + 200].contains { abs($0) > 0.3 })
        }
    }

    @Test func overlappingTonesStayInRange() {
        let rhythm = AlertRhythm(offsets: [0, 0.01, 0.02, 0.03, 0.04, 0.05])

        #expect(AlertSound.allCases.allSatisfy { sound in
            ToneSynthesizer.render(sound, rhythm: rhythm).allSatisfy { abs($0) <= 1 }
        })
    }

    @Test func durationCoversTheLastTail() {
        let length = ToneSynthesizer.duration(of: .bell, rhythm: .heartbeat)

        #expect(abs(length - (1.08 + ToneSynthesizer.duration(of: .bell))) < 0.000_1)
    }

    @Test func wavIsReadableByTheSystem() throws {
        let samples = ToneSynthesizer.render(.drop, rhythm: .twoTaps)
        let data = ToneSynthesizer.wav(samples)

        #expect(data.count == 44 + samples.count * 2)
        #expect(data.prefix(4) == Data("RIFF".utf8))
        let player = try AVAudioPlayer(data: data)
        #expect(abs(player.duration - Double(samples.count) / rate) < 0.001)
        #expect(player.numberOfChannels == 1)
    }
}

struct DeviceAlertPlayerTests {
    private final class Vibrator {
        var works = true
        private(set) var rhythms: [AlertRhythm] = []
        private(set) var stops = 0

        func play(_ rhythm: AlertRhythm) -> Bool {
            rhythms.append(rhythm)
            return works
        }

        func stop() { stops += 1 }
    }

    private func makePlayer(_ output: FakeToneOutput, _ vibrator: Vibrator) -> ToneAlertPlayer {
        ToneAlertPlayer(vibrate: vibrator.play, stopVibration: vibrator.stop, output: output)
    }

    @Test func reportsBothChannels() {
        let output = FakeToneOutput()
        let vibrator = Vibrator()

        let channels = makePlayer(output, vibrator).play(rhythm: .heartbeat, sound: .bell, vibrate: true)

        #expect(channels == [.sound, .vibration])
        #expect(output.played == [ToneSynthesizer.wav(ToneSynthesizer.render(.bell, rhythm: .heartbeat))])
        #expect(vibrator.rhythms == [.heartbeat])
    }

    @Test func noSoundMeansNoOutput() {
        let output = FakeToneOutput()
        let vibrator = Vibrator()

        let channels = makePlayer(output, vibrator).play(rhythm: .twoTaps, sound: nil, vibrate: true)

        #expect(channels == .vibration)
        #expect(output.played.isEmpty)
    }

    @Test func vibratesOnlyWhenAsked() {
        let vibrator = Vibrator()

        let channels = makePlayer(FakeToneOutput(), vibrator).play(rhythm: .twoTaps, sound: .drop, vibrate: false)

        #expect(channels == .sound)
        #expect(vibrator.rhythms.isEmpty)
    }

    @Test func doesNotClaimWhatFailed() {
        let output = FakeToneOutput()
        output.succeeds = false
        let vibrator = Vibrator()
        vibrator.works = false

        let channels = makePlayer(output, vibrator).play(rhythm: .twoTaps, sound: .drop, vibrate: true)

        #expect(channels.isEmpty)
        #expect(output.releases == 1)
    }

    @Test func aStrikeIsOneToneWithoutHaptics() {
        let output = FakeToneOutput()
        let vibrator = Vibrator()

        makePlayer(output, vibrator).playStrike(sound: .wood)

        #expect(output.played == [ToneSynthesizer.wav(ToneSynthesizer.tone(.wood))])
        #expect(vibrator.rhythms.isEmpty)
    }

    @Test func givesOtherAudioItsVolumeBack() async throws {
        let output = FakeToneOutput()
        let player = makePlayer(output, Vibrator())

        player.play(rhythm: AlertRhythm(offsets: [0]), sound: .wood, vibrate: false)
        #expect(output.releases == 0)
        // A fixed pause is not enough when the whole suite shares the main actor.
        for _ in 0..<250 where output.releases == 0 {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(output.releases == 1)
    }

    @Test func stoppingSilencesBothChannels() {
        let output = FakeToneOutput()
        let vibrator = Vibrator()

        makePlayer(output, vibrator).stop()

        #expect(output.stops == 1)
        #expect(vibrator.stops == 1)
    }
}
