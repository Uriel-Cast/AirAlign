import Foundation
import SwiftUI
import Testing
@testable import AirAlign

struct LocalizationTests {
    private func makeStore(_ language: AppLanguage, preferred: [String] = ["en-US"]) -> LanguageStore {
        let suite = "LocalizationTests.\(UUID().uuidString)"
        let store = LanguageStore(defaults: UserDefaults(suiteName: suite)!, preferredLanguages: preferred)
        store.language = language
        return store
    }

    @Test func keyResolvesAccordingToTheStore() {
        let store = makeStore(.es)
        #expect(store.string("Ready") == "Listo")

        store.language = .en
        #expect(store.string("Ready") == "Ready")

        store.language = .es
        #expect(store.string("Ready") == "Listo")
    }

    /// Guards the case "system is Spanish, the user picks English".
    @Test func englishWinsOverASpanishSystem() {
        let store = makeStore(.en, preferred: ["es-ES"])

        #expect(store.bundle.bundlePath.hasSuffix("en.lproj"))
        #expect(store.string("Ready") == "Ready")
    }

    @Test(arguments: [
        (["es-MX", "en-US"], "es"),
        (["fr-FR", "es-ES"], "es"),
        (["fr-FR"], "en"),
        (["en-GB", "es-ES"], "en"),
    ])
    func systemFollowsThePreferenceList(preferred: [String], expected: String) {
        #expect(makeStore(.system, preferred: preferred).resolvedCode == expected)
    }

    @Test func pluralsFollowTheChosenLanguage() {
        let store = makeStore(.es)
        #expect(store.string("Sounds in \(1) seconds.") == "Suena en 1 segundo.")
        #expect(store.string("Sounds in \(12) seconds.") == "Suena en 12 segundos.")

        store.language = .en
        #expect(store.string("Sounds in \(1) seconds.") == "Sounds in 1 second.")
    }

    @Test func choiceIsPersisted() {
        let defaults = UserDefaults(suiteName: "LocalizationTests.\(UUID().uuidString)")!
        LanguageStore(defaults: defaults).language = .es

        #expect(LanguageStore(defaults: defaults).language == .es)
    }

    /// Screens rely on plain `Text("key")` following the `\.locale` environment.
    @Test(arguments: [("es", "Listo"), ("en", "Ready")])
    func textFollowsTheLocaleEnvironment(code: String, expected: String) throws {
        let localized = try pixels(of: Text("Ready").environment(\.locale, Locale(identifier: code)))
        let reference = try pixels(of: Text(verbatim: expected).environment(\.locale, Locale(identifier: code)))

        #expect(localized == reference)

        let other = try pixels(of: Text(verbatim: code == "es" ? "Ready" : "Listo").environment(\.locale, Locale(identifier: code)))
        #expect(localized != other)
    }

    private func pixels(of view: some View) throws -> Data {
        let renderer = ImageRenderer(content: view.frame(width: 200, height: 40))
        return try #require(renderer.uiImage?.pngData())
    }
}
