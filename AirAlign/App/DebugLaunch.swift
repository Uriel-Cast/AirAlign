// Launch arguments to open any screen with preview services, for screenshots.
//
//   -screen onboarding|recalibration|now|summary|record|settings|diagnostics
//   -scenario <PreviewScenario>   (default: inRange)
//   -language system|es|en        (default: system)
//   -offer pause|recalibration    (only with -screen now)

#if DEBUG
import SwiftUI

enum DebugScreen: String, CaseIterable {
    case onboarding
    case recalibration
    case now
    case summary
    case record
    case settings
    case diagnostics
}

enum DebugLaunch {
    static var screen: DebugScreen? { value(for: "screen").flatMap(DebugScreen.init(rawValue:)) }
    static var scenario: PreviewScenario { value(for: "scenario").flatMap(PreviewScenario.init(rawValue:)) ?? .inRange }
    static var language: AppLanguage { value(for: "language").flatMap(AppLanguage.init(rawValue:)) ?? .system }

    static var offer: SessionController.Offer? { value(for: "offer").flatMap(SessionController.Offer.init(rawValue:)) }

    /// Reads only the launch arguments, never stored defaults.
    private static func value(for name: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-\(name)"), arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }
}

struct DebugScreenHost: View {
    let screen: DebugScreen
    @State private var services = AppServices.preview(DebugLaunch.scenario, language: DebugLaunch.language)

    var body: some View {
        content.appServices(services)
    }

    @ViewBuilder private var content: some View {
        switch screen {
        case .onboarding: OnboardingFlow(onFinish: {})
        case .recalibration: RecalibrationFlow(onFinish: {})
        case .now:
            NowScreen()
                .task {
                    if let offer = DebugLaunch.offer { services.session.showOffer(offer) }
                }
        case .summary: NavigationStack { SummaryScreen(sessionID: PreviewData.summarySessionID, onDone: {}) }
        case .record: NavigationStack { RecordScreen() }
        case .settings: NavigationStack { SettingsScreen() }
        case .diagnostics: NavigationStack { DiagnosticsScreen() }
        }
    }
}
#endif
