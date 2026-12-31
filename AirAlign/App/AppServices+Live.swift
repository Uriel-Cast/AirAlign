import Foundation

extension AppServices {
    /// The services of the running app. Created once, at launch.
    static let live: AppServices = makeLive()

    private static func makeLive() -> AppServices {
        let language = LanguageStore()
        let haptics = CoreHapticsPlayer()
        let services = AppServices(
            motion: HeadphoneMotionSource(language: language),
            makeDemoMotion: { SliderMotionSource(language: language) },
            makeEngine: { SessionPostureEngine(configuration: $0) },
            calibrator: MedianCalibrator(),
            alertPlayer: ToneAlertPlayer(haptics: haptics),
            haptics: haptics,
            notifier: UserNotifier(language: language),
            store: makeStore(),
            settingsStore: DefaultsSettingsStore(),
            language: language
        )
        // Closes orphaned sessions and listens for notification actions from the start.
        _ = services.session
        return services
    }

    /// The store on disk. If the file cannot be opened the app still works, and
    /// what it records lasts until it quits.
    private static func makeStore() -> SwiftDataSessionStore {
        do {
            return try SwiftDataSessionStore()
        } catch {
            do {
                return try SwiftDataSessionStore.inMemory()
            } catch {
                fatalError("Failed to create any session store: \(error)")
            }
        }
    }
}
