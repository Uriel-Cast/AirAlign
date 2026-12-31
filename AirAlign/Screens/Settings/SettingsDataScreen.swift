// Quiet hours, the user's data and what the app can and cannot know.

import SwiftUI

struct SettingsDataScreen: View {
    private enum Outcome {
        case deleted
        case failed
    }

    @Environment(AppServices.self) private var services
    @Environment(LanguageStore.self) private var language

    @State private var isConfirmingDelete = false
    @State private var outcome: Outcome?

    private var quietHours: QuietHours { services.settings.quietHours }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("Quiet hours and your data")
                    .appFont(.title, size: 40)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                quietSection
                dataSection
                measureSection
                diagnosticsRow
            }
            .padding(.horizontal, AppMetrics.margin)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .duoReadableColumn()
        }
        .settingsChrome(title: "")
        .alert(language.string("Delete all data?"), isPresented: $isConfirmingDelete) {
            Button(language.string("Delete all"), role: .destructive, action: deleteAll)
            Button(language.string("Cancel"), role: .cancel) {}
        } message: {
            Text(verbatim: language.string(
                "This deletes the sessions and calibrations of this version of AirAlign. Your settings stay. You can't undo it."
            ))
        }
    }

    // MARK: Quiet hours

    private var quietSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SettingsRocker(
                title: Text("Quiet hours"),
                isOn: quietEnabled,
                layout: .row,
                identifier: "settings.data.quiet"
            )
            if quietHours.isEnabled {
                VStack(spacing: 4) {
                    picker("From", minute: \.startMinute, identifier: "settings.data.quietStart")
                    picker("To", minute: \.endMinute, identifier: "settings.data.quietEnd")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(AppColor.groundDeep, in: .rect(cornerRadius: 18))
            }
            caption("In quiet hours I keep measuring, with no sound, vibration or notification.")
        }
    }

    private var quietEnabled: Binding<Bool> {
        Binding { quietHours.isEnabled } set: { services.flipSetting(\.quietHours.isEnabled, to: $0) }
    }

    private func picker(
        _ title: LocalizedStringKey,
        minute: WritableKeyPath<QuietHours, Int>,
        identifier: String
    ) -> some View {
        DatePicker(
            selection: Binding {
                SettingsClock.date(minute: quietHours[keyPath: minute], on: .now)
            } set: { date in
                services.updateSettings { $0.quietHours[keyPath: minute] = SettingsClock.minute(of: date) }
            },
            displayedComponents: .hourAndMinute
        ) {
            Text(title).appFont(.button)
        }
        .frame(minHeight: 48)
        .environment(\.colorScheme, .dark)
        .tint(AppColor.ref)
        .accessibilityIdentifier(identifier)
    }

    // MARK: Data

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: AppMetrics.rowSpacing) {
            header("Your data")
            caption("Your sessions stay on this iPhone. They only leave it if you export them.")
            ShareLink(
                item: exportFile,
                preview: SharePreview(language.string("AirAlign data"))
            ) {
                AppButtonLabel("Export my data")
            }
            .appButtonStyle(.secondary)
            .accessibilityIdentifier("settings.data.export")
            // A running session would be saved again, with the measure just deleted.
            AppButton("Delete all data", kind: .plain) { isConfirmingDelete = true }
                .disabled(services.session.isSessionActive)
                .opacity(services.session.isSessionActive ? 0.5 : 1)
                .accessibilityIdentifier("settings.data.delete")
            if services.session.isSessionActive {
                caption("End your session before deleting.")
            }
            if let outcome {
                Text(outcome == .deleted ? "Your data is deleted." : "I could not delete your data. Try again.")
                    .appFont(.label)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settings.data.outcome")
            }
        }
    }

    private var exportFile: SettingsExportFile {
        let store = services.store
        return SettingsExportFile { try await store.exportData() }
    }

    private func deleteAll() {
        Task {
            do {
                try await services.store.deleteAllData()
                await services.session.reloadCalibration()
                await services.session.refreshToday()
                outcome = .deleted
                AccessibilityNotification.Announcement(language.string("Your data is deleted.")).post()
            } catch {
                outcome = .failed
                AccessibilityNotification.Announcement(
                    language.string("I could not delete your data. Try again.")
                ).post()
            }
        }
    }

    // MARK: What it knows

    private var measureSection: some View {
        VStack(alignment: .leading, spacing: AppMetrics.rowSpacing) {
            header("What it measures")
            caption("Which way your head points, using the motion sensor in your AirPods.")
            header("What it does not measure")
            caption("How the rest of your body sits. It gives no medical advice.")
        }
    }

    private var diagnosticsRow: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(AppColor.onGround.opacity(0.22))
                .frame(height: 1)
            NavigationLink {
                DiagnosticsScreen()
            } label: {
                SettingsRow(title: Text("Diagnostics"))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.data.diagnostics")
        }
    }

    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .appFont(.headline, size: 24)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func caption(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .appFont(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview {
    NavigationStack { SettingsDataScreen() }.appServices(.preview)
}
