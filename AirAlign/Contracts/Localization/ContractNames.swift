// Names of contract values, so packages that show them use the same keys.
// Use with `language.string(value.titleKey)`.

import Foundation

extension PosturePhase {
    /// The status word. `nil` for `ended`, which shows the summary instead.
    var titleKey: String.LocalizationValue? {
        switch self {
        case .ready: "Ready"
        case .centering: "Look ahead"
        case .inRange: "In your range"
        case .lookingDown: "Looking down"
        case .alerted: "Lift your gaze"
        case .paused: "Paused"
        case .ended: nil
        }
    }
}

extension AlertSound {
    var titleKey: String.LocalizationValue {
        switch self {
        case .drop: "Drop"
        case .wood: "Wood"
        case .bell: "Bell"
        }
    }

    /// The entry that turns the sound setting off.
    static var offTitleKey: String.LocalizationValue { "None" }
}

extension AlertRhythm.Preset {
    var titleKey: String.LocalizationValue {
        switch self {
        case .twoTaps: "Two taps"
        case .heartbeat: "Heartbeat"
        case .threeShort: "Three short"
        }
    }
}

extension LanguageStore {
    /// Label for the language control. Language names stay in their own language.
    func title(of language: AppLanguage) -> String {
        switch language {
        case .system: string("System")
        case .es: "Español"
        case .en: "English"
        }
    }
}
