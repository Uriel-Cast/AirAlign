import Foundation

extension AppServices {
    /// In-memory services in the `inRange` scenario. A new instance on every access.
    static var preview: AppServices { preview() }

    /// In-memory services. Language choices go to a throwaway defaults suite.
    static func preview(_ scenario: PreviewScenario = .inRange, language: AppLanguage = .system) -> AppServices {
        let suite = "AirAlign.preview"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let languageStore = LanguageStore(defaults: defaults)
        languageStore.language = language

        let authorization: MotionAuthorization = switch scenario {
        case .permissionNeeded: .notDetermined
        case .permissionDenied: .denied
        default: .authorized
        }
        let isEmpty = scenario == .firstRun

        return AppServices(
            motion: PreviewMotionSource(
                authorization: authorization,
                connectedDeviceName: scenario == .noAirPods ? nil : "AirPods Pro"
            ),
            makeDemoMotion: { PreviewMotionSource() },
            makeEngine: { PreviewPostureEngine(scenario: scenario, configuration: $0) },
            calibrator: PreviewCalibrator(),
            alertPlayer: PreviewAlertPlayer(),
            haptics: PreviewHapticsPlayer(),
            notifier: PreviewNotifier(),
            store: PreviewSessionStore(
                sessions: isEmpty ? [] : PreviewData.sessions,
                calibration: isEmpty ? nil : PreviewData.calibration
            ),
            settingsStore: PreviewSettingsStore(settings: AppSettings(hasCompletedOnboarding: !isEmpty)),
            language: languageStore,
            previewScenario: scenario
        )
    }
}
