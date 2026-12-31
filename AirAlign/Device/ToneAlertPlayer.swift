// Plays the user's rhythm as tones, and as haptics when asked and possible.

import AVFAudio
import Foundation

/// Where tones go. Replaced in tests.
@MainActor
protocol ToneOutput: AnyObject {
    /// Lowers other audio and plays. `false` when nothing will be heard from this app.
    func play(_ wav: Data) -> Bool
    func stop()
    /// Gives other audio its volume back, unless a tone is still playing.
    func release()
}

@MainActor
final class ToneAlertPlayer: AlertPlayer {
    /// Kept after a strike so that recording does not lower and raise other audio
    /// between taps.
    private static let strikeHold = AlertRhythm.restartPause + 0.3
    private static let alertHold = 0.3

    private let output: any ToneOutput
    private let vibrate: (AlertRhythm) -> Bool
    private let stopVibration: () -> Void
    private var release: Task<Void, Never>?
    /// Strikes come in quick succession, so each tone is encoded once.
    private var strikes: [AlertSound: Data] = [:]

    /// - Parameters:
    ///   - vibrate: plays the rhythm as haptics and says whether it did.
    ///   - output: replaced in tests.
    init(
        vibrate: @escaping (AlertRhythm) -> Bool,
        stopVibration: @escaping () -> Void = {},
        output: (any ToneOutput)? = nil
    ) {
        self.vibrate = vibrate
        self.stopVibration = stopVibration
        self.output = output ?? SystemToneOutput()
    }

    /// Vibrates through the shared haptics player, which honors the Vibration setting.
    convenience init(haptics: CoreHapticsPlayer) {
        self.init(
            vibrate: { haptics.playPostureAlert(rhythm: $0) },
            stopVibration: { haptics.stop() }
        )
    }

    @discardableResult
    func play(rhythm: AlertRhythm, sound: AlertSound?, vibrate shouldVibrate: Bool) -> AlertChannels {
        stop()
        var channels: AlertChannels = []
        if let sound {
            if output.play(ToneSynthesizer.wav(ToneSynthesizer.render(sound, rhythm: rhythm))) {
                channels.insert(.sound)
                scheduleRelease(after: ToneSynthesizer.duration(of: sound, rhythm: rhythm) + Self.alertHold)
            } else {
                output.release()
            }
        }
        if shouldVibrate, vibrate(rhythm) {
            channels.insert(.vibration)
        }
        return channels
    }

    func playStrike(sound: AlertSound) {
        release?.cancel()
        let strike = strikes[sound] ?? ToneSynthesizer.wav(ToneSynthesizer.tone(sound))
        strikes[sound] = strike
        if output.play(strike) {
            scheduleRelease(after: ToneSynthesizer.duration(of: sound) + Self.strikeHold)
        } else {
            output.release()
        }
    }

    func stop() {
        release?.cancel()
        release = nil
        output.stop()
        stopVibration()
    }

    private func scheduleRelease(after seconds: TimeInterval) {
        release?.cancel()
        release = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.output.release()
        }
    }
}

/// `.playback` mixed with other apps and ducking them. Whether this category and
/// the silent switch behave as wanted has to be checked on a device.
final class SystemToneOutput: ToneOutput {
    private var players: [AVAudioPlayer] = []
    private var isActive = false

    func play(_ wav: Data) -> Bool {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers, .duckOthers])
            try session.setActive(true)
            isActive = true
            let player = try AVAudioPlayer(data: wav)
            players.removeAll { !$0.isPlaying }
            players.append(player)
            return player.play()
        } catch {
            return false
        }
    }

    func stop() {
        for player in players { player.stop() }
        players.removeAll()
        deactivate()
    }

    func release() {
        guard !players.contains(where: \.isPlaying) else { return }
        players.removeAll()
        deactivate()
    }

    private func deactivate() {
        guard isActive else { return }
        isActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
