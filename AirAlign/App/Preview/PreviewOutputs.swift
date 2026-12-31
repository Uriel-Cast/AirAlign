// Silent outputs that remember what they were asked to do.

import Foundation

@MainActor
final class PreviewAlertPlayer: AlertPlayer {
    private(set) var log: [String] = []

    func play(rhythm: AlertRhythm, sound: AlertSound?, vibrate: Bool) -> AlertChannels {
        log.append("play")
        var channels: AlertChannels = []
        if sound != nil { channels.insert(.sound) }
        if vibrate { channels.insert(.vibration) }
        return channels
    }

    func playStrike(sound: AlertSound) { log.append("playStrike") }
    func stop() { log.append("stop") }
}

@MainActor
final class PreviewHapticsPlayer: HapticsPlayer {
    let isSupported = true
    var isEnabled = true
    private(set) var log: [String] = []

    private func record(_ name: String) {
        if isEnabled { log.append(name) }
    }

    func limitDegreeStep() { record("limitDegreeStep") }
    func limitProposalCrossed() { record("limitProposalCrossed") }
    func wheelNotch(seconds: Int) { record("wheelNotch \(seconds)") }
    func rockerOn() { record("rockerOn") }
    func rockerOff() { record("rockerOff") }
    func languageChanged() { record("languageChanged") }
    func calibrationPulse() { record("calibrationPulse") }
    func calibrationSucceeded() { record("calibrationSucceeded") }
    func postureAlert(rhythm: AlertRhythm) { record("postureAlert") }
    func returnedToRange() { record("returnedToRange") }
    func rhythmStrike() { log.append("rhythmStrike") }
}

@MainActor
final class PreviewNotifier: Notifier {
    private var permission: NotificationPermission
    private(set) var log: [String] = []
    private let broadcaster = EventBroadcaster<NotifierAction>()

    init(permission: NotificationPermission = .notDetermined) {
        self.permission = permission
    }

    func authorization() async -> NotificationPermission { permission }

    func requestAuthorization() async -> NotificationPermission {
        if permission == .notDetermined { permission = .authorized }
        return permission
    }

    func postPostureReminder() { log.append("postPostureReminder") }
    func postPausedInBackground() { log.append("postPausedInBackground") }
    func cancelAll() { log.append("cancelAll") }
    func actions() -> AsyncStream<NotifierAction> { broadcaster.stream() }
    func send(_ action: NotifierAction) { broadcaster.send(action) }
}
