import SwiftUI
import UIKit

private enum NowRoute: Hashable {
    case record
    case settings
}

/// The root screen after the first run. Owns the `NavigationStack`.
struct NowScreen: View {
    @Environment(AppServices.self) private var services
    @Environment(LanguageStore.self) private var language
    @Environment(\.openURL) private var openURL
    @State private var isRecalibrating = false
    /// Single everywhere but on a roomy or folded screen (DESIGN section 9).
    @State private var arrangement = DuoArrangement.single

    private var session: SessionController { services.session }

    var body: some View {
        @Bindable var session = services.session
        let presentation = NowPresentation(
            NowContext(services: services, saysDuration: arrangement == .sideBySide), language: language
        )

        NavigationStack {
            DuoSplit(onChange: { arrangement = $0 }) {
                content(presentation)
            } primary: { arrangement in
                if arrangement == .stacked {
                    DuoTableInstrument(presentation: presentation)
                } else {
                    content(presentation)
                        .overlay(alignment: .top) {
                            if !presentation.header.isEmpty {
                                DuoPaneHeader(text: presentation.header)
                            }
                        }
                }
            } secondary: { arrangement in
                if arrangement == .stacked {
                    DuoTableBoard(presentation: presentation) {
                        actions(presentation.actions, on: .ground)
                    }
                } else {
                    DuoSessionPane()
                }
            }
                // The fold leaves a gap between the panes: on the table it belongs to the board.
                .background {
                    if arrangement == .stacked {
                        AppColor.ground.ignoresSafeArea()
                    }
                }
                .toolbar { toolbar(presentation) }
                // The screens pushed from here navigate by value, so they have to be
                // pushed by value too: mixing both kinds loses their destinations.
                .navigationDestination(for: NowRoute.self) { route in
                    switch route {
                    case .record: RecordScreen()
                    case .settings: SettingsScreen()
                    }
                }
                .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
                // The glass and the clock turn light over the warm field of an alert.
                .toolbarColorScheme(presentation.instrument.field == .alert ? .dark : nil, for: .navigationBar)
                .navigationBarTitleDisplayMode(.inline)
                .task { await services.session.screenAppeared() }
        }
        .fullScreenCover(item: $session.finishedSession) { finished in
            NavigationStack {
                SummaryScreen(sessionID: finished.id) { services.session.finishedSession = nil }
            }
        }
        .fullScreenCover(isPresented: $isRecalibrating, onDismiss: reloadCalibration) {
            RecalibrationFlow { isRecalibrating = false }
        }
    }

    private func content(_ presentation: NowPresentation) -> some View {
        let surface = presentation.instrument.field.surface
        return InstrumentScreen(model: presentation.instrument) {
            BottomBlock(
                Text(verbatim: presentation.title),
                message: Text(verbatim: presentation.message),
                footnote: presentation.footnote.map { Text(verbatim: $0) },
                titleStyle: presentation.isStateWord ? .stateWord : .title,
                titleSize: presentation.titleSize,
                on: surface
            ) {
                actions(presentation.actions, on: surface)
            }
        }
    }

    @ToolbarContentBuilder private func toolbar(_ presentation: NowPresentation) -> some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            NavigationLink(value: NowRoute.record) {
                Image(systemName: "waveform.path.ecg")
            }
            .accessibilityLabel(Text("Record"))
            .accessibilityIdentifier("now.record")
        }
        // A centered title would sit on the fold, so two panes draw it in their own.
        if arrangement == .single {
            ToolbarItem(placement: .principal) {
                Text(verbatim: presentation.header)
                    .appFont(.label, size: 17)
                    .foregroundStyle(presentation.instrument.field.surface.foreground)
                    .lineLimit(1)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .accessibilityIdentifier("now.header")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            NavigationLink(value: NowRoute.settings) {
                Image(systemName: "slider.horizontal.3")
            }
            .accessibilityLabel(Text("Settings"))
            .accessibilityIdentifier("now.settings")
        }
    }

    // MARK: - Buttons

    @ViewBuilder private func actions(_ actions: NowPresentation.Actions, on surface: AppSurface) -> some View {
        switch actions {
        case .start(let isEnabled):
            AppButton("Start session", on: surface) { Task { await session.start() } }
                .disabled(!isEnabled)
                .accessibilityIdentifier("now.start")
        case .allowMotion:
            AppButton("Allow motion", on: surface) { Task { await session.requestMotionAccess() } }
                .accessibilityIdentifier("now.allowMotion")
        case .openSettings:
            AppButton("Open Settings", on: surface) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .accessibilityIdentifier("now.openSettings")
        case .centering(let canCancel):
            if canCancel {
                AppButton("Cancel", kind: .secondary, on: surface) { session.end() }
                    .accessibilityIdentifier("now.cancel")
            } else {
                endButton("End session", on: surface)
            }
        case .confirmPosture:
            AppButton("Use this one", on: surface) { session.confirmPosture(accepted: true) }
                .accessibilityIdentifier("now.usePosture")
            AppButton("Try again", kind: .plain, on: surface) { session.confirmPosture(accepted: false) }
                .accessibilityIdentifier("now.retryPosture")
        case .running(let isSnoozed):
            ButtonRow {
                snoozeMenu(isSnoozed: isSnoozed, on: surface)
                endButton("End", on: surface)
            }
        case .alerted:
            ButtonRow {
                snoozeMenu(isSnoozed: false, on: surface)
                AppButton("False alarm", kind: .secondary, on: surface) { session.reportFalseAlarm() }
                    .accessibilityIdentifier("now.falseAlarm")
            }
        case .offerPause:
            ButtonRow {
                snoozeMenu(isSnoozed: false, on: surface)
                AppButton("Keep going", kind: .secondary, on: surface) { session.dismissOffer() }
                    .accessibilityIdentifier("now.keepGoing")
            }
        case .offerRecalibration:
            ButtonRow {
                AppButton("Measure again", on: surface) {
                    session.dismissOffer()
                    isRecalibrating = true
                }
                .accessibilityIdentifier("now.recalibrate")
                AppButton("Not now", kind: .secondary, on: surface) { session.dismissOffer() }
                    .accessibilityIdentifier("now.notNow")
            }
        case .paused:
            endButton("End session", on: surface)
        }
    }

    private func endButton(_ title: LocalizedStringKey, on surface: AppSurface) -> some View {
        AppButton(title, kind: .secondary, on: surface) { session.end() }
            .accessibilityIdentifier("now.end")
    }

    private func snoozeMenu(isSnoozed: Bool, on surface: AppSurface) -> some View {
        Menu {
            Section {
                ForEach(SnoozeDuration.allCases, id: \.self) { duration in
                    Button { session.snooze(duration) } label: { Text(verbatim: title(of: duration)) }
                        .accessibilityIdentifier("now.snooze.\(duration.rawValue)")
                }
                if isSnoozed {
                    Button("Resume alerts") { session.cancelSnooze() }
                        .accessibilityIdentifier("now.resumeAlerts")
                }
            } header: {
                Text("Snooze alerts")
            }
        } label: {
            AppButtonLabel("Snooze")
        }
        .menuOrder(.fixed)
        .appButtonStyle(.secondary, on: surface)
        .accessibilityIdentifier("now.snooze")
    }

    private func title(of duration: SnoozeDuration) -> String {
        switch duration {
        case .fiveMinutes: language.string("5 minutes")
        case .fifteenMinutes: language.string("15 minutes")
        case .thirtyMinutes: language.string("30 minutes")
        case .untilSessionEnds: language.string("Until I end")
        }
    }

    private func reloadCalibration() {
        Task { await services.session.reloadCalibration() }
    }
}

#Preview {
    NowScreen().appServices(.preview)
}
