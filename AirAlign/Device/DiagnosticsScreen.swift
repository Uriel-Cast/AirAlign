// The owner's tool to check on a real iPhone what cannot be checked anywhere else.

import SwiftUI

/// Live sensor values, a log of what arrives in the background and a text report.
/// Pushed from Settings, inside a `NavigationStack`.
struct DiagnosticsScreen: View {
    @Environment(AppServices.self) private var services
    @Environment(LanguageStore.self) private var language
    @Environment(\.scenePhase) private var scenePhase

    @State private var log = DiagnosticsLog()
    /// Stop only what this screen started: a session may be using the sensor.
    @State private var startedHere = false
    @State private var alertResult: AlertChannels?

    private var motion: any MotionSource { services.motion }
    private var report: DiagnosticsReport { DiagnosticsReport(language: language) }

    var body: some View {
        List {
            sensorSection
            attitudeSection
            pitchSection
            backgroundSection
            alertSection
            eventSection
        }
        .navigationTitle(Text("Diagnostics"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: reportText) {
                    Label("Share report", systemImage: "square.and.arrow.up")
                }
            }
        }
        .task {
            for await event in motion.events() {
                log.record(event, arrival: motion.currentTime, date: .now)
            }
        }
        .onAppear {
            if motion.authorization == .authorized { startSensor() }
        }
        .onDisappear {
            if startedHere {
                motion.stop()
                startedHere = false
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: log.enterBackground(at: motion.currentTime, date: .now)
            case .active: log.leaveBackground(at: motion.currentTime, date: .now)
            default: break
            }
        }
    }

    private var sensorSection: some View {
        Section("Sensor") {
            LabeledContent("Motion supported", value: report.yesNo(motion.isSupported))
            LabeledContent("Motion permission", value: report.authorization(motion.authorization))
            LabeledContent("Headphones", value: motion.connectedDeviceName ?? language.string("None connected"))
            LabeledContent("Sensor running", value: report.yesNo(motion.isRunning))
            LabeledContent("Samples per second") {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(log.rate(at: motion.currentTime).formatted(.number.locale(language.locale)))
                }
            }
            LabeledContent("Sample delay", value: report.seconds(log.latency))
            if motion.authorization == .notDetermined {
                Button("Allow motion") {
                    Task {
                        if await motion.requestAuthorization() == .authorized { startSensor() }
                    }
                }
            } else if !motion.isRunning {
                Button("Start sensor", action: startSensor)
            }
        }
    }

    private var attitudeSection: some View {
        Section("Head angles") {
            LabeledContent("Pitch", value: report.degrees(log.latest?.pitch))
            LabeledContent("Roll", value: report.degrees(log.latest?.roll))
            LabeledContent("Yaw", value: report.degrees(log.latest?.yaw))
        }
        .monospacedDigit()
    }

    private var pitchSection: some View {
        Section("Check the sign of pitch") {
            Text("Wear your AirPods, look straight ahead and tap Set zero. Then look down at your lap.")
            Text("The change below should be negative. If it is positive, the sensor sign is the other way round.")
            LabeledContent("Pitch change since zero", value: report.degrees(log.pitchChange))
                .monospacedDigit()
            Button("Set zero") { log.markZero() }
                .disabled(log.latest == nil)
        }
    }

    private var backgroundSection: some View {
        Section("Background") {
            Text("With the sensor running and your AirPods in, lock the screen for one minute. Unlock and read the result here.")
            if log.periods.isEmpty {
                Text("The app has not left the screen yet.")
                    .foregroundStyle(.secondary)
            }
            ForEach(log.periods) { period in
                VStack(alignment: .leading) {
                    Text(report.time(period.date))
                        .font(.headline)
                    Text(report.summary(of: period, now: motion.currentTime))
                }
            }
        }
    }

    private var alertSection: some View {
        Section("Alert") {
            Button("Play test alert", action: playTestAlert)
            if let alertResult {
                LabeledContent("Sound", value: report.yesNo(alertResult.contains(.sound)))
                LabeledContent("Vibration", value: report.yesNo(alertResult.contains(.vibration)))
            }
            Button("Send test notification") {
                Task {
                    await services.notifier.requestAuthorization()
                    services.notifier.postPostureReminder()
                }
            }
        }
    }

    private var eventSection: some View {
        Section("Events") {
            if log.entries.isEmpty {
                Text("No events yet.")
                    .foregroundStyle(.secondary)
            }
            ForEach(log.entries) { entry in
                LabeledContent(report.title(of: entry.kind), value: report.time(entry.date))
            }
        }
    }

    private var reportText: String {
        report.text(
            status: DiagnosticsReport.Status(
                isSupported: motion.isSupported,
                authorization: motion.authorization,
                deviceName: motion.connectedDeviceName,
                isRunning: motion.isRunning
            ),
            log: log,
            now: motion.currentTime,
            date: .now
        )
    }

    private func startSensor() {
        guard !motion.isRunning else { return }
        motion.start()
        startedHere = motion.isRunning
    }

    private func playTestAlert() {
        let settings = services.settings
        alertResult = services.alertPlayer.play(
            rhythm: settings.rhythm,
            sound: settings.soundOn ? settings.sound : nil,
            vibrate: settings.vibrationOn
        )
    }
}

#Preview {
    NavigationStack { DiagnosticsScreen() }.appServices(.preview)
}
