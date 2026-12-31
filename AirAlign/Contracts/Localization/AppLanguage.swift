import Foundation

nonisolated enum AppLanguage: String, Sendable, Codable, CaseIterable, Identifiable {
    case system
    case es
    case en

    var id: String { rawValue }

    static let supportedCodes = ["en", "es"]

    /// "es" or "en". `system` follows the preference list and falls back to English.
    func resolvedCode(preferredLanguages: [String]) -> String {
        switch self {
        case .es: "es"
        case .en: "en"
        case .system:
            Bundle.preferredLocalizations(from: Self.supportedCodes, forPreferences: preferredLanguages).first ?? "en"
        }
    }
}
