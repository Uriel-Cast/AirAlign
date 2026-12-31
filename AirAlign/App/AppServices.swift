// The services every screen receives through the SwiftUI environment.

import Foundation
import Observation

@MainActor
@Observable
final class AppServices {
    typealias EngineFactory = @MainActor (EngineConfiguration) -> any PostureEngine
    typealias DemoMotionFactory = @MainActor () -> any DemoMotionSource

    let motion: any MotionSource
    let calibrator: any PostureCalibrating
    let alertPlayer: any AlertPlayer
    let haptics: any HapticsPlayer
    let notifier: any Notifier
    let store: any SessionStore
    let settingsStore: any SettingsStore
    let language: LanguageStore
    /// Non-nil only for the in-memory services used by previews and `-screen`.
    let previewScenario: PreviewScenario?
    /// Set while a calibration capture is on screen, so a running session does not
    /// measure the deliberate slump.
    var isCalibrating = false

    /// The running session. Created on first use, one per `AppServices`.
    @ObservationIgnored private(set) lazy var session = SessionController(services: self)

    @ObservationIgnored private let engineFactory: EngineFactory
    @ObservationIgnored private let demoMotionFactory: DemoMotionFactory

    init(
        motion: any MotionSource,
        makeDemoMotion: @escaping DemoMotionFactory,
        makeEngine: @escaping EngineFactory,
        calibrator: any PostureCalibrating,
        alertPlayer: any AlertPlayer,
        haptics: any HapticsPlayer,
        notifier: any Notifier,
        store: any SessionStore,
        settingsStore: any SettingsStore,
        language: LanguageStore,
        previewScenario: PreviewScenario? = nil
    ) {
        self.motion = motion
        self.demoMotionFactory = makeDemoMotion
        self.engineFactory = makeEngine
        self.calibrator = calibrator
        self.alertPlayer = alertPlayer
        self.haptics = haptics
        self.notifier = notifier
        self.store = store
        self.settingsStore = settingsStore
        self.language = language
        self.previewScenario = previewScenario
        haptics.isEnabled = settingsStore.settings.vibrationOn
    }

    func makeEngine(_ configuration: EngineConfiguration) -> any PostureEngine {
        engineFactory(configuration)
    }

    func makeDemoMotion() -> any DemoMotionSource {
        demoMotionFactory()
    }

    /// The current settings. Observable: views that read it update.
    var settings: AppSettings {
        var settings = settingsStore.settings
        settings.language = language.language
        return settings
    }

    /// The one way to change settings: persists, applies the language and
    /// turns haptics on or off.
    func updateSettings(_ change: (inout AppSettings) -> Void) {
        var updated = settings
        change(&updated)
        language.language = updated.language
        settingsStore.settings = updated
        haptics.isEnabled = updated.vibrationOn
    }
}
