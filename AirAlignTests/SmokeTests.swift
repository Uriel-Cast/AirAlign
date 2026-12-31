import Foundation
import Testing
@testable import AirAlign

struct SmokeTests {
    @Test func previewServicesExposeTheScenario() async throws {
        let services = AppServices.preview(.alerted)

        #expect(services.previewScenario == .alerted)
        #expect(services.makeEngine(EngineConfiguration()).snapshot.phase == .alerted)
        #expect(try await services.store.session(id: PreviewData.summarySessionID) != nil)
    }

    @Test func updatingSettingsSyncsLanguageAndHaptics() {
        let services = AppServices.preview()

        services.updateSettings {
            $0.vibrationOn = false
            $0.language = .es
            $0.waitSeconds = 500
        }

        #expect(services.haptics.isEnabled == false)
        #expect(services.language.resolvedCode == "es")
        #expect(services.settings.waitSeconds == 90)
    }

    @Test func traceCodecKeepsGapsAndSigns() {
        let points: [Double?] = [12, -7, nil, 200]

        #expect(TraceCodec.decode(TraceCodec.encode(points)) == [12, -7, nil, 127])
    }
}
