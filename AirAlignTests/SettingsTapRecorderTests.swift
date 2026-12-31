import Foundation
import Testing
@testable import AirAlign

struct SettingsTapRecorderTests {
    private func recorded(_ times: [TimeInterval]) -> [TimeInterval] {
        var recorder = SettingsTapRecorder(showing: .heartbeat)
        for time in times { recorder.strike(at: time) }
        return recorder.offsets.map { ($0 * 100).rounded() / 100 }
    }

    @Test func theFirstStrikeReplacesTheShownRhythm() {
        #expect(recorded([50]) == [0])
    }

    @Test func keepsOffsetsFromTheFirstStrike() {
        #expect(recorded([50, 50.2, 50.9]) == [0, 0.2, 0.9])
    }

    @Test func aPauseStartsOver() {
        #expect(recorded([50, 50.2, 51.4]) == [0])
        #expect(recorded([50, 50.2, 51.3]) == [0, 0.2, 1.3])
    }

    @Test func pastTheLongestDurationStartsOver() {
        #expect(recorded([50, 51, 52, 52.5]) == [0, 1, 2, 2.5])
        #expect(recorded([50, 51, 52, 52.6]) == [0])
    }

    @Test func theSeventhStrikeStartsOver() {
        let six = (0..<6).map { 10 + Double($0) * 0.1 }

        #expect(recorded(six).count == AlertRhythm.maximumTaps)
        #expect(recorded(six + [10.6]) == [0])
    }

    @Test func givesTheRhythmToSave() {
        var recorder = SettingsTapRecorder(showing: .twoTaps)
        #expect(recorder.rhythm == .twoTaps)

        recorder.strike(at: 1)
        recorder.strike(at: 1.5)
        #expect(recorder.rhythm == AlertRhythm(offsets: [0, 0.5]))
    }

    @Test func loadingAReadyMadeRhythmForgetsTheStrikes() {
        var recorder = SettingsTapRecorder(showing: .twoTaps)
        recorder.strike(at: 1)
        recorder.load(.threeShort)
        #expect(recorder.rhythm == .threeShort)

        recorder.strike(at: 1.1)
        #expect(recorder.offsets == [0])
    }
}
