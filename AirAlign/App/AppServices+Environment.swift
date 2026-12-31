import SwiftUI

extension View {
    /// Injects `AppServices`, its `LanguageStore` and the matching `\.locale`,
    /// so the whole hierarchy changes language without restarting.
    /// Read them with `@Environment(AppServices.self)` and `@Environment(LanguageStore.self)`.
    func appServices(_ services: AppServices) -> some View {
        modifier(AppServicesModifier(services: services))
    }
}

private struct AppServicesModifier: ViewModifier {
    let services: AppServices

    func body(content: Content) -> some View {
        content
            .environment(services)
            .environment(services.language)
            .environment(\.locale, services.language.locale)
    }
}
