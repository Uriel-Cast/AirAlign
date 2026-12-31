import Foundation
import Testing
@testable import AirAlign

@MainActor
struct SettingsSwitchTests {
    private func log(_ services: AppServices) throws -> [String] {
        try #require(services.haptics as? PreviewHapticsPlayer).log
    }

    @Test func turningVibrationOffIsStillFelt() throws {
        let services = AppServices.preview()

        services.flipSetting(\.vibrationOn, to: false)

        #expect(!services.settings.vibrationOn)
        #expect(!services.haptics.isEnabled)
        #expect(try log(services) == ["rockerOff"])
    }

    @Test func turningVibrationBackOnClicks() throws {
        let services = AppServices.preview()
        services.flipSetting(\.vibrationOn, to: false)

        services.flipSetting(\.vibrationOn, to: true)

        #expect(try log(services) == ["rockerOff", "rockerOn"])
    }

    @Test func settingTheSameValueDoesNothing() throws {
        let services = AppServices.preview()

        services.flipSetting(\.soundOn, to: true)

        #expect(try log(services).isEmpty)
    }

    @Test func withVibrationOffTheOtherSwitchesAreSilent() throws {
        let services = AppServices.preview()
        services.flipSetting(\.vibrationOn, to: false)

        services.flipSetting(\.soundOn, to: false)
        services.flipSetting(\.quietHours.isEnabled, to: true)

        #expect(!services.settings.soundOn)
        #expect(services.settings.quietHours.isEnabled)
        #expect(try log(services) == ["rockerOff"])
    }
}
