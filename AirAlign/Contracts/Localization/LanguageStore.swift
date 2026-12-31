// The in-app language. Changing it takes effect immediately, without restarting.

import Foundation
import Observation

/// Views: `Text("Ready")` follows the `\.locale` environment that `.appServices(_:)` sets.
/// Everything else (notifications, computed sentences, VoiceOver values, UIKit):
/// `language.string("Ready")`.
@MainActor
@Observable
final class LanguageStore {
    static let defaultsKey = "appLanguage"

    var language: AppLanguage {
        didSet {
            guard language != oldValue else { return }
            defaults.set(language.rawValue, forKey: Self.defaultsKey)
            apply()
        }
    }

    /// "es" or "en".
    private(set) var resolvedCode = "en"
    /// Chosen language with the user's region settings. Use it for dates and numbers.
    private(set) var locale = Locale(identifier: "en")
    /// The `.lproj` bundle of the chosen language.
    private(set) var bundle = Bundle.main

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let preferredLanguages: [String]
    @ObservationIgnored private let baseBundle: Bundle

    init(
        defaults: UserDefaults = .standard,
        preferredLanguages: [String] = Locale.preferredLanguages,
        baseBundle: Bundle = .main
    ) {
        self.defaults = defaults
        self.preferredLanguages = preferredLanguages
        self.baseBundle = baseBundle
        language = defaults.string(forKey: Self.defaultsKey).flatMap(AppLanguage.init(rawValue:)) ?? .system
        apply()
    }

    /// A localized string in the chosen language, plurals and interpolation included.
    func string(_ value: String.LocalizationValue) -> String {
        String(localized: value, bundle: bundle, locale: locale)
    }

    private func apply() {
        let code = language.resolvedCode(preferredLanguages: preferredLanguages)
        var components = Locale.Components(locale: .current)
        components.languageComponents = Locale.Language.Components(identifier: code)
        resolvedCode = code
        locale = Locale(components: components)
        bundle = baseBundle.url(forResource: code, withExtension: "lproj").flatMap(Bundle.init(url:)) ?? baseBundle
    }
}
