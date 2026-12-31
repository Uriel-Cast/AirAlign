// The sentence that heads the panel: what will happen when the user looks down.

import Foundation

/// Which alert channels will really reach the user.
nonisolated struct SettingsAlertPlan: Sendable, Equatable {
    var sound: Bool
    var vibration: Bool
    var notification: Bool

    init(sound: Bool, vibration: Bool, notification: Bool) {
        self.sound = sound
        self.vibration = vibration
        self.notification = notification
    }

    /// A notification the system blocks is not promised.
    init(settings: AppSettings, permission: NotificationPermission?) {
        self.init(
            sound: settings.soundOn,
            vibration: settings.vibrationOn,
            notification: settings.notificationOn && permission != .denied
        )
    }

    var isSilent: Bool { !sound && !vibration && !notification }

    /// Whole sentences, so every language keeps its own grammar.
    var sentenceKey: String.LocalizationValue {
        switch (sound, vibration, notification) {
        case (true, true, true): "I alert you with sound in your AirPods, vibration and a notification."
        case (true, true, false): "I alert you with sound in your AirPods and vibration."
        case (true, false, true): "I alert you with sound in your AirPods and a notification."
        case (true, false, false): "I alert you with sound in your AirPods."
        case (false, true, true): "I alert you with vibration and a notification."
        case (false, true, false): "I only vibrate, and only while AirAlign is on screen."
        case (false, false, true): "I alert you with a notification."
        case (false, false, false): "I won't alert you. I only keep the record."
        }
    }
}

enum SettingsSentence {
    /// The line under the sentence when quiet hours change what it promises.
    /// `nil` when quiet hours are off or there is nothing to silence.
    static func quietNote(
        plan: SettingsAlertPlan,
        quietHours: QuietHours,
        now: Date,
        calendar: Calendar = .current,
        language: LanguageStore
    ) -> String? {
        guard !plan.isSilent, quietHours.isEnabled, quietHours.startMinute != quietHours.endMinute else {
            return nil
        }
        let start = language.time(SettingsClock.date(minute: quietHours.startMinute, on: now, calendar: calendar))
        let end = language.time(SettingsClock.date(minute: quietHours.endMinute, on: now, calendar: calendar))
        if quietHours.contains(now, calendar: calendar) {
            return language.string("Quiet hours now: I only keep the record until \(end).")
        }
        return language.string("Silent from \(start) to \(end).")
    }
}

/// Minutes after midnight to dates and back, for the quiet hours pickers.
nonisolated enum SettingsClock {
    static func date(minute: Int, on day: Date, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day) ?? day
    }

    static func minute(of date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}
