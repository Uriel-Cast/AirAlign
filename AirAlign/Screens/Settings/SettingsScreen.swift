// F4: the panel. A sentence that says what will happen and the controls that change it.

import SwiftUI
import UIKit

/// Where the panel leads. Routes are values because the link that pushed a screen can
/// move to another pane, or leave, when the phone folds.
enum SettingsRoute: Hashable {
    case tap
    case line
    case data
    case diagnostics
    case headphones
}

/// The settings panel. Pushed inside a `NavigationStack`.
struct SettingsScreen: View {
    @Environment(AppServices.self) private var services
    @Environment(LanguageStore.self) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @State private var permission: NotificationPermission?
    /// Keeps the rockers still while the sentence changes length.
    @ScaledMetric(relativeTo: .title) private var sentenceHeight: CGFloat = 96

    private var settings: AppSettings { services.settings }

    private var plan: SettingsAlertPlan {
        SettingsAlertPlan(settings: settings, permission: permission)
    }

    var body: some View {
        DuoSplit {
            panel {
                sentence
                controls
                    .padding(.top, 20)
                links
                    .padding(.top, 28)
            }
        } primary: { arrangement in
            // On the table the sentence stands, to be read, and every control lies down.
            if arrangement == .stacked {
                panel { sentence }
                    .defaultScrollAnchor(.center, for: .alignment)
            } else {
                panel {
                    sentence
                    controls
                        .padding(.top, 20)
                }
            }
        } secondary: { arrangement in
            panel {
                if arrangement == .stacked {
                    controls
                        .padding(.top, 16)
                }
                links
                    .padding(.top, 16)
            }
        }
        .settingsChrome(title: language.string("Settings"))
        .navigationDestination(for: SettingsRoute.self) { route in
            switch route {
            case .tap: SettingsTapScreen()
            case .line: SettingsLineScreen()
            case .data: SettingsDataScreen()
            case .diagnostics: DiagnosticsScreen()
            case .headphones: HeadphonesGuide().settingsChrome(title: "")
            }
        }
        .task(id: scenePhase) {
            permission = await services.notifier.authorization()
        }
    }

    private func panel(@ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0, content: content)
                .padding(.horizontal, AppMetrics.margin)
                .padding(.bottom, AppMetrics.bottomPadding)
                .duoReadableColumn()
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// The rockers and the wheel. One view, so that outer padding applies once.
    private var controls: some View {
        VStack(alignment: .leading, spacing: 0) {
            rockers
            if settings.notificationOn, permission == .denied {
                blockedNotice
                    .padding(.top, 12)
            }
            wait
                .padding(.top, 28)
        }
    }

    private var links: some View {
        VStack(alignment: .leading, spacing: 16) {
            tapCard
            lineRow
            languageSelector
                .padding(.vertical, 6)
            dataRow
            headphonesRow
        }
    }

    // MARK: Sentence

    private var sentence: some View {
        let main = language.string(plan.sentenceKey)
        let note = SettingsSentence.quietNote(
            plan: plan, quietHours: settings.quietHours, now: .now, language: language
        )
        return VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: main)
                .appFont(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
            if let note {
                Text(verbatim: note)
                    .appFont(.secondary)
                    .opacity(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: sentenceHeight, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("settings.sentence")
        .onChange(of: main) { _, new in
            AccessibilityNotification.Announcement(new).post()
        }
    }

    // MARK: Rockers

    /// Three across, or one per row when their names do not fit.
    private var rockers: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 0) {
                rocker("Sound", sound, .sound, layout: .column)
                Spacer(minLength: 8)
                rocker("Vibration", vibration, .vibration, layout: .column)
                Spacer(minLength: 8)
                rocker("Notification", notification, .notification, layout: .column)
            }
            VStack(spacing: AppMetrics.rowSpacing) {
                rocker("Sound", sound, .sound, layout: .row)
                rocker("Vibration", vibration, .vibration, layout: .row)
                rocker("Notification", notification, .notification, layout: .row)
            }
        }
    }

    private func rocker(
        _ title: LocalizedStringKey,
        _ isOn: Binding<Bool>,
        _ kind: SettingsRockerKind,
        layout: SettingsRocker.Layout
    ) -> some View {
        SettingsRocker(
            title: Text(title), isOn: isOn, layout: layout, kind: kind,
            identifier: "settings.rocker.\(kind.rawValue)", order: kind.order
        )
    }

    private var sound: Binding<Bool> {
        Binding { settings.soundOn } set: { services.flipSetting(\.soundOn, to: $0) }
    }

    private var vibration: Binding<Bool> {
        Binding { settings.vibrationOn } set: { services.flipSetting(\.vibrationOn, to: $0) }
    }

    private var notification: Binding<Bool> {
        Binding { settings.notificationOn } set: { isOn in
            services.flipSetting(\.notificationOn, to: isOn)
            guard isOn else { return }
            Task { permission = await services.notifier.requestAuthorization() }
        }
    }

    private var blockedNotice: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("iOS is blocking AirAlign notifications.")
                .appFont(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    openURL(url)
                }
            } label: {
                Text("Open Settings")
                    .appFont(.label)
                    .underline()
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.notifications.openSettings")
        }
    }

    // MARK: Wait

    private var wait: some View {
        VStack(alignment: .leading, spacing: 6) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .lastTextBaseline))
            layout {
                Text("I wait")
                    .appFont(.button)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(settings.waitSeconds) s")
                    .appFont(.numeral)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.ref)
            }
            // The wheel carries the same words and value.
            .accessibilityHidden(true)
            SettingsWaitWheel(seconds: waitSeconds)
        }
    }

    private var waitSeconds: Binding<Int> {
        Binding { settings.waitSeconds } set: { seconds in
            services.updateSettings { $0.waitSeconds = seconds }
            services.haptics.wheelNotch(seconds: seconds)
        }
    }

    // MARK: Links

    private var tapCard: some View {
        NavigationLink(value: SettingsRoute.tap) {
            HStack(spacing: 12) {
                Text("Your tap")
                    .appFont(.button)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SettingsRhythmDots(rhythm: settings.rhythm)
            }
            .foregroundStyle(AppColor.tagInk)
            .settingsCard()
        }
        .buttonStyle(SettingsPressStyle())
        .accessibilityIdentifier("settings.tap")
    }

    private var lineRow: some View {
        NavigationLink(value: SettingsRoute.line) {
            SettingsRow(title: Text("Your line"), value: "\(settings.thresholdDegrees)°")
                .foregroundStyle(AppColor.tagInk)
                .settingsCard()
        }
        .buttonStyle(SettingsPressStyle())
        .accessibilityIdentifier("settings.line")
    }

    private var dataRow: some View {
        NavigationLink(value: SettingsRoute.data) {
            SettingsRow(title: Text("Quiet hours and your data"))
                .foregroundStyle(AppColor.tagInk)
                .settingsCard()
        }
        .buttonStyle(SettingsPressStyle())
        .accessibilityIdentifier("settings.data")
    }

    private var headphonesRow: some View {
        NavigationLink(value: SettingsRoute.headphones) {
            SettingsRow(title: Text("Compatible AirPods"))
                .foregroundStyle(AppColor.tagInk)
                .settingsCard()
        }
        .buttonStyle(SettingsPressStyle())
        .accessibilityIdentifier("settings.headphones")
    }

    // MARK: Language

    private var languageSelector: some View {
        SettingsSegmented(
            options: AppLanguage.allCases,
            selection: settings.language,
            title: { language.title(of: $0) },
            identifier: { "settings.language.\($0.rawValue)" }
        ) { choice in
            services.updateSettings { $0.language = choice }
            services.haptics.languageChanged()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(language.string("Language"))
    }
}

/// The saved rhythm as dots, further apart the longer the pause.
struct SettingsRhythmDots: View {
    let rhythm: AlertRhythm

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(rhythm.offsets.enumerated()), id: \.offset) { index, offset in
                Circle()
                    .fill(AppColor.fixed(0x17324D))
                    .frame(width: 12, height: 12)
                    .padding(.leading, index == 0 ? 0 : gap(offset - rhythm.offsets[index - 1]))
            }
        }
        .accessibilityHidden(true)
    }

    private func gap(_ seconds: TimeInterval) -> CGFloat {
        min(24, max(5, seconds * 34))
    }
}

#Preview {
    NavigationStack { SettingsScreen() }.appServices(.preview)
}
