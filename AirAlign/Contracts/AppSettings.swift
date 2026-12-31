// User preferences.

import Foundation
import Observation

/// Hours in which the app measures but neither sounds nor vibrates.
nonisolated struct QuietHours: Sendable, Equatable, Codable {
    var isEnabled: Bool
    /// Minutes after midnight, 0..<1440.
    var startMinute: Int
    /// Minutes after midnight. Before `startMinute` means the next day.
    var endMinute: Int

    init(isEnabled: Bool = false, startMinute: Int = 22 * 60, endMinute: Int = 8 * 60) {
        self.isEnabled = isEnabled
        self.startMinute = startMinute
        self.endMinute = endMinute
    }

    func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard isEnabled, startMinute != endMinute else { return false }
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        if startMinute < endMinute {
            return minute >= startMinute && minute < endMinute
        }
        return minute >= startMinute || minute < endMinute
    }
}

nonisolated struct AppSettings: Sendable, Equatable, Codable {
    var soundOn: Bool
    var vibrationOn: Bool
    var notificationOn: Bool
    /// Clamped to `PostureRules.waitRange`.
    var waitSeconds: Int {
        didSet { waitSeconds = Self.clamp(waitSeconds, PostureRules.waitRange) }
    }
    var rhythm: AlertRhythm
    var sound: AlertSound
    /// The user's line, T. Clamped to `PostureRules.thresholdRange`.
    var thresholdDegrees: Int {
        didSet { thresholdDegrees = Self.clamp(thresholdDegrees, PostureRules.thresholdRange) }
    }
    /// Mirrors `LanguageStore.language`, which is the source of truth.
    var language: AppLanguage
    var quietHours: QuietHours
    var liveActivityEnabled: Bool
    var hasCompletedOnboarding: Bool

    init(
        soundOn: Bool = true,
        vibrationOn: Bool = true,
        notificationOn: Bool = true,
        waitSeconds: Int = PostureRules.defaultWaitSeconds,
        rhythm: AlertRhythm = .twoTaps,
        sound: AlertSound = .drop,
        thresholdDegrees: Int = PostureRules.defaultThresholdDegrees,
        language: AppLanguage = .system,
        quietHours: QuietHours = QuietHours(),
        liveActivityEnabled: Bool = false,
        hasCompletedOnboarding: Bool = false
    ) {
        self.soundOn = soundOn
        self.vibrationOn = vibrationOn
        self.notificationOn = notificationOn
        self.waitSeconds = Self.clamp(waitSeconds, PostureRules.waitRange)
        self.rhythm = rhythm
        self.sound = sound
        self.thresholdDegrees = Self.clamp(thresholdDegrees, PostureRules.thresholdRange)
        self.language = language
        self.quietHours = quietHours
        self.liveActivityEnabled = liveActivityEnabled
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }

    /// Missing keys take their default, so stored settings survive new fields.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        self.init(
            soundOn: try values.decodeIfPresent(Bool.self, forKey: .soundOn) ?? defaults.soundOn,
            vibrationOn: try values.decodeIfPresent(Bool.self, forKey: .vibrationOn) ?? defaults.vibrationOn,
            notificationOn: try values.decodeIfPresent(Bool.self, forKey: .notificationOn) ?? defaults.notificationOn,
            waitSeconds: try values.decodeIfPresent(Int.self, forKey: .waitSeconds) ?? defaults.waitSeconds,
            rhythm: try values.decodeIfPresent(AlertRhythm.self, forKey: .rhythm) ?? defaults.rhythm,
            sound: try values.decodeIfPresent(AlertSound.self, forKey: .sound) ?? defaults.sound,
            thresholdDegrees: try values.decodeIfPresent(Int.self, forKey: .thresholdDegrees) ?? defaults.thresholdDegrees,
            language: try values.decodeIfPresent(AppLanguage.self, forKey: .language) ?? defaults.language,
            quietHours: try values.decodeIfPresent(QuietHours.self, forKey: .quietHours) ?? defaults.quietHours,
            liveActivityEnabled: try values.decodeIfPresent(Bool.self, forKey: .liveActivityEnabled) ?? defaults.liveActivityEnabled,
            hasCompletedOnboarding: try values.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? defaults.hasCompletedOnboarding
        )
    }

    private static func clamp(_ value: Int, _ range: ClosedRange<Int>) -> Int {
        min(range.upperBound, max(range.lowerBound, value))
    }
}

/// Holds and persists `AppSettings`. Implementations are `@Observable`.
/// Screens change settings through `AppServices.updateSettings`.
@MainActor
protocol SettingsStore: AnyObject, Observable {
    /// Writing persists immediately.
    var settings: AppSettings { get set }
}
