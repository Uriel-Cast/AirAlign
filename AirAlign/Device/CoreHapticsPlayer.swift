// Haptics with Core Haptics. Silent, never failing, where they are not possible.

import CoreHaptics
import Foundation
import UIKit

/// Where taps go. Replaced in tests.
@MainActor
protocol HapticOutput: AnyObject {
    var isSupported: Bool { get }
    /// `false` when the pattern could not be played.
    func play(_ taps: [HapticTap]) -> Bool
    func stop()
}

@MainActor
final class CoreHapticsPlayer: HapticsPlayer {
    var isEnabled = true
    var isSupported: Bool { output.isSupported }

    private let output: any HapticOutput

    init(output: (any HapticOutput)? = nil) {
        self.output = output ?? SystemHapticOutput()
    }

    func limitDegreeStep() { play(HapticVocabulary.limitDegreeStep) }
    func limitProposalCrossed() { play(HapticVocabulary.limitProposalCrossed) }
    func wheelNotch(seconds: Int) { play(HapticVocabulary.wheelNotch(seconds: seconds)) }
    func rockerOn() { play(HapticVocabulary.rockerOn) }
    func rockerOff() { play(HapticVocabulary.rockerOff) }
    func languageChanged() { play(HapticVocabulary.languageChanged) }
    func calibrationPulse() { play(HapticVocabulary.calibrationPulse) }
    func calibrationSucceeded() { play(HapticVocabulary.calibrationSucceeded) }
    func returnedToRange() { play(HapticVocabulary.returnedToRange) }
    func postureAlert(rhythm: AlertRhythm) { playPostureAlert(rhythm: rhythm) }

    /// Like `postureAlert`, and says whether the phone actually played it.
    @discardableResult
    func playPostureAlert(rhythm: AlertRhythm) -> Bool {
        play(HapticVocabulary.postureAlert(rhythm: rhythm))
    }

    func rhythmStrike() {
        guard isSupported else { return }
        _ = output.play(HapticVocabulary.rhythmStrike)
    }

    func stop() {
        output.stop()
    }

    @discardableResult
    private func play(_ taps: [HapticTap]) -> Bool {
        guard isEnabled, isSupported else { return false }
        return output.play(taps)
    }
}

/// The phone plays custom patterns only while the app is on screen. The system's
/// own vibration switches still apply.
final class SystemHapticOutput: HapticOutput {
    let isSupported = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    private var engine: CHHapticEngine?
    private var isStarted = false
    private var lastPlayer: (any CHHapticPatternPlayer)?

    func play(_ taps: [HapticTap]) -> Bool {
        guard isSupported, UIApplication.shared.applicationState != .background else { return false }
        do {
            let engine = try engine ?? makeEngine()
            if !isStarted {
                try engine.start()
                isStarted = true
            }
            let player = try engine.makePlayer(with: HapticVocabulary.pattern(for: taps))
            try player.start(atTime: CHHapticTimeImmediate)
            lastPlayer = player
            return true
        } catch {
            isStarted = false
            return false
        }
    }

    func stop() {
        try? lastPlayer?.stop(atTime: CHHapticTimeImmediate)
        lastPlayer = nil
    }

    private func makeEngine() throws -> CHHapticEngine {
        let engine = try CHHapticEngine()
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = true
        // Both handlers arrive on a Core Haptics queue.
        engine.stoppedHandler = { @Sendable [weak self] _ in
            Task { @MainActor [weak self] in self?.isStarted = false }
        }
        engine.resetHandler = { @Sendable [weak self] in
            Task { @MainActor [weak self] in
                self?.isStarted = false
                self?.lastPlayer = nil
            }
        }
        self.engine = engine
        return engine
    }
}
