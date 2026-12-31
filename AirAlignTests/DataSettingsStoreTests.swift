import Foundation
import Testing
@testable import AirAlign

struct DataSettingsStoreTests {
    private let defaults = UserDefaults(suiteName: "DataSettingsStoreTests.\(UUID().uuidString)")!
    private let key = DefaultsSettingsStore.defaultsKey

    private func store() -> DefaultsSettingsStore {
        DefaultsSettingsStore(defaults: defaults)
    }

    private func put(_ json: String) {
        defaults.set(Data(json.utf8), forKey: key)
    }

    @Test func missingDataGivesTheDefaults() {
        #expect(store().settings == AppSettings())
        #expect(defaults.object(forKey: key) == nil)
    }

    @Test func changesArePersistedImmediately() {
        let first = store()
        first.settings.soundOn = false
        first.settings.waitSeconds = 45
        first.settings.rhythm = .heartbeat
        first.settings.sound = .bell
        first.settings.quietHours = QuietHours(isEnabled: true, startMinute: 60, endMinute: 120)
        first.settings.hasCompletedOnboarding = true

        #expect(store().settings == first.settings)
    }

    @Test(arguments: ["", "not json", "[1,2]", "{\"waitSeconds\":"])
    func corruptDataGivesTheDefaults(text: String) {
        put(text)

        #expect(store().settings == AppSettings())
        // Left alone until the user changes something.
        #expect(defaults.data(forKey: key) == Data(text.utf8))
    }

    @Test func aValueThatIsNotDataGivesTheDefaults() {
        defaults.set("oops", forKey: key)

        #expect(store().settings == AppSettings())
    }

    @Test func missingFieldsTakeTheirDefault() {
        put(#"{"soundOn":false}"#)

        #expect(store().settings == AppSettings(soundOn: false))
    }

    /// One unreadable field must not throw away the others.
    @Test func aBadFieldOnlyResetsItself() {
        put(#"""
        {"sound":"gong","vibrationOn":"yes","waitSeconds":60,"thresholdDegrees":15,
         "hasCompletedOnboarding":true,"quietHours":{"isEnabled":true},"unknown":1}
        """#)

        #expect(store().settings == AppSettings(waitSeconds: 60, thresholdDegrees: 15, hasCompletedOnboarding: true))
    }

    @Test func outOfRangeNumbersAreClamped() {
        put(#"{"waitSeconds":500,"thresholdDegrees":1}"#)

        #expect(store().settings == AppSettings(waitSeconds: 90, thresholdDegrees: 8))
    }
}
