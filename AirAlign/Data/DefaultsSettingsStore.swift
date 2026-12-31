// `SettingsStore` that keeps `AppSettings` as JSON in `UserDefaults`.

import Foundation
import Observation

@MainActor
@Observable
final class DefaultsSettingsStore: SettingsStore {
    nonisolated static let defaultsKey = "appSettings"

    var settings: AppSettings {
        didSet { persist() }
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let key: String

    init(defaults: UserDefaults = .standard, key: String = DefaultsSettingsStore.defaultsKey) {
        self.defaults = defaults
        self.key = key
        settings = Self.decode(defaults.data(forKey: key))
    }

    private func persist() {
        // Encoding only fails on non-finite numbers; the last good value stays.
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: key)
    }

    /// Missing or unreadable data gives the defaults. One bad value only resets its own
    /// field, so it does not cost the user the rest of the settings.
    nonisolated static func decode(_ data: Data?) -> AppSettings {
        guard let data else { return AppSettings() }
        let decoder = JSONDecoder()
        if let settings = try? decoder.decode(AppSettings.self, from: data) { return settings }

        guard let stored = object(from: data),
              let defaultData = try? JSONEncoder().encode(AppSettings()),
              var merged = object(from: defaultData)
        else { return AppSettings() }

        var result = AppSettings()
        for (field, value) in stored {
            var candidate = merged
            candidate[field] = value
            guard let json = try? JSONSerialization.data(withJSONObject: candidate),
                  let settings = try? decoder.decode(AppSettings.self, from: json)
            else { continue }
            merged = candidate
            result = settings
        }
        return result
    }

    private nonisolated static func object(from data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }
}
