// What the switches promise, and the note quiet hours add to it.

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
}

enum SettingsSentence {
    /// The line under the switches when quiet hours change what they promise.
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
