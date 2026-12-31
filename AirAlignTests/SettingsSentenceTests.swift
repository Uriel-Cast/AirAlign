import Foundation
import Testing
@testable import AirAlign

@MainActor
struct SettingsSentenceTests {
    private func english() -> LanguageStore {
        let defaults = UserDefaults(suiteName: "SettingsSentenceTests.\(UUID().uuidString)")!
        let store = LanguageStore(defaults: defaults, preferredLanguages: ["en-GB"])
        store.language = .en
        return store
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    private func date(hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: hour))!
    }

    @Test(arguments: [
        (true, true, true, "I alert you with sound in your AirPods, vibration and a notification."),
        (true, true, false, "I alert you with sound in your AirPods and vibration."),
        (true, false, true, "I alert you with sound in your AirPods and a notification."),
        (true, false, false, "I alert you with sound in your AirPods."),
        (false, true, true, "I alert you with vibration and a notification."),
        (false, true, false, "I only vibrate, and only while AirAlign is on screen."),
        (false, false, true, "I alert you with a notification."),
        (false, false, false, "I won't alert you. I only keep the record."),
    ])
    func sentenceFollowsTheChannels(sound: Bool, vibration: Bool, notification: Bool, expected: String) {
        let plan = SettingsAlertPlan(sound: sound, vibration: vibration, notification: notification)

        #expect(english().string(plan.sentenceKey) == expected)
    }

    @Test func aBlockedNotificationIsNotPromised() {
        let settings = AppSettings(soundOn: false, vibrationOn: false, notificationOn: true)

        #expect(SettingsAlertPlan(settings: settings, permission: .denied).isSilent)
        #expect(SettingsAlertPlan(settings: settings, permission: .authorized).notification)
        #expect(SettingsAlertPlan(settings: settings, permission: nil).notification)
    }

    @Test func quietNoteSaysWhenItWillBeSilent() throws {
        let plan = SettingsAlertPlan(sound: true, vibration: true, notification: true)
        let quiet = QuietHours(isEnabled: true, startMinute: 22 * 60, endMinute: 8 * 60)
        let language = english()

        let day = try #require(SettingsSentence.quietNote(
            plan: plan, quietHours: quiet, now: date(hour: 12), calendar: calendar, language: language
        ))
        let night = try #require(SettingsSentence.quietNote(
            plan: plan, quietHours: quiet, now: date(hour: 23), calendar: calendar, language: language
        ))

        #expect(day.hasPrefix("Silent from "))
        #expect(night.hasPrefix("Quiet hours now"))
    }

    @Test func noQuietNoteWhenItChangesNothing() {
        let loud = SettingsAlertPlan(sound: true, vibration: false, notification: false)
        let silent = SettingsAlertPlan(sound: false, vibration: false, notification: false)
        let enabled = QuietHours(isEnabled: true)
        let language = english()

        #expect(SettingsSentence.quietNote(
            plan: silent, quietHours: enabled, now: date(hour: 12), calendar: calendar, language: language
        ) == nil)
        #expect(SettingsSentence.quietNote(
            plan: loud, quietHours: QuietHours(), now: date(hour: 12), calendar: calendar, language: language
        ) == nil)
        #expect(SettingsSentence.quietNote(
            plan: loud,
            quietHours: QuietHours(isEnabled: true, startMinute: 600, endMinute: 600),
            now: date(hour: 12), calendar: calendar, language: language
        ) == nil)
    }

    @Test(arguments: [0, 8 * 60 + 5, 22 * 60, 23 * 60 + 59])
    func clockRoundTrips(minute: Int) {
        let date = SettingsClock.date(minute: minute, on: date(hour: 12), calendar: calendar)

        #expect(SettingsClock.minute(of: date, calendar: calendar) == minute)
    }
}
