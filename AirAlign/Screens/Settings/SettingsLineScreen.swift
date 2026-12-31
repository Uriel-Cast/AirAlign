// F6: the line, dragged on the instrument itself.

import SwiftUI

struct SettingsLineScreen: View {
    @Environment(AppServices.self) private var services
    @Environment(LanguageStore.self) private var language

    @State private var calibration: CalibrationRecord?
    @State private var isMeasuring = false

    private static let referenceFraction = 520.0 / 874

    private var settings: AppSettings { services.settings }

    var body: some View {
        InstrumentScreen(
            model: InstrumentModel(
                limit: Double(settings.thresholdDegrees),
                showsValue: false,
                slumpMark: calibration?.slumpDegrees,
                showsLimitHandle: true,
                referenceFraction: Self.referenceFraction
            ),
            limitAdjustment: LimitAdjustment(
                value: line,
                proposed: calibration?.thresholdDegrees,
                haptics: services.haptics
            )
        ) {
            BottomBlock(
                Text("Your line is at \(settings.thresholdDegrees)°"),
                message: Text(verbatim: message),
                titleSize: 46
            ) {
                AppButton("Measure again", kind: .secondary) { isMeasuring = true }
                    .accessibilityIdentifier("settings.line.measure")
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        // Reloads after measuring again.
        .task(id: isMeasuring) {
            calibration = try? await services.store.latestCalibration()
        }
        .fullScreenCover(isPresented: $isMeasuring) {
            RecalibrationFlow(onFinish: { isMeasuring = false })
                .appServices(services)
        }
    }

    private var line: Binding<Int> {
        Binding { settings.thresholdDegrees } set: { degrees in
            services.updateSettings { $0.thresholdDegrees = degrees }
        }
    }

    private var message: String {
        guard settings.vibrationOn else {
            return language.string("Drag it up or down. Vibration is off, so it moves without clicks.")
        }
        guard let proposed = calibration?.thresholdDegrees else {
            return language.string("Drag it. Each degree clicks under your finger.")
        }
        return language.string(
            "Drag it. Each degree clicks under your finger, and the \(proposed) I proposed hits a bit harder."
        )
    }
}

#Preview {
    NavigationStack { SettingsLineScreen() }.appServices(.preview)
}
