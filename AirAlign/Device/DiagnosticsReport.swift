// The diagnostics as text, for the screen and for sharing.

import Foundation

struct DiagnosticsReport {
    let language: LanguageStore

    struct Status {
        var isSupported: Bool
        var authorization: MotionAuthorization
        var deviceName: String?
        var isRunning: Bool
    }

    func yesNo(_ value: Bool) -> String {
        value ? language.string("Yes") : language.string("No")
    }

    func authorization(_ status: MotionAuthorization) -> String {
        switch status {
        case .notDetermined: language.string("Not asked yet")
        case .authorized: language.string("Allowed")
        case .denied: language.string("Denied")
        case .restricted: language.string("Restricted")
        }
    }

    func degrees(_ value: Double?) -> String {
        guard let value else { return "--" }
        // Adding zero turns a rounded "-0.0" into "0.0".
        let rounded = (value * 10).rounded() / 10 + 0.0
        return rounded.formatted(.number.precision(.fractionLength(1)).locale(language.locale)) + "°"
    }

    func seconds(_ value: TimeInterval?) -> String {
        guard let value else { return "--" }
        return value.formatted(.number.precision(.fractionLength(2)).locale(language.locale)) + " s"
    }

    func title(of kind: DiagnosticsLog.Kind) -> String {
        switch kind {
        case .connected(let name): language.string("Connected: \(name)")
        case .disconnected: language.string("Disconnected")
        case .walking(true): language.string("Started walking")
        case .walking(false): language.string("Stopped walking")
        case .call(true): language.string("Call started")
        case .call(false): language.string("Call ended")
        case .interruption(true): language.string("Audio interrupted")
        case .interruption(false): language.string("Audio interruption ended")
        case .authorization(let status): language.string("Permission: \(authorization(status))")
        case .enteredBackground: language.string("App left the screen")
        case .returnedToForeground: language.string("App came back")
        }
    }

    func summary(of period: DiagnosticsLog.BackgroundPeriod, now: TimeInterval) -> String {
        [
            language.string("Time away: \(seconds(period.length(at: now)))"),
            language.string("Samples received while away: \(period.liveSamples)"),
            language.string("Samples delivered later: \(period.lateSamples)"),
            language.string("Longest gap: \(seconds(period.longestGap(at: now)))"),
        ].joined(separator: "\n")
    }

    func text(status: Status, log: DiagnosticsLog, now: TimeInterval, date: Date) -> String {
        var lines = [
            "AirAlign · " + language.string("Diagnostics"),
            date.formatted(.dateTime.year().month().day().hour().minute().second().locale(language.locale)),
            "",
            line("Motion supported", yesNo(status.isSupported)),
            line("Motion permission", authorization(status.authorization)),
            line("Headphones", status.deviceName ?? language.string("None connected")),
            line("Sensor running", yesNo(status.isRunning)),
            line("Samples", "\(log.sampleCount)"),
            line("Sample delay", seconds(log.latency)),
            line("Pitch", degrees(log.latest?.pitch)),
            line("Roll", degrees(log.latest?.roll)),
            line("Yaw", degrees(log.latest?.yaw)),
            line("Pitch change since zero", degrees(log.pitchChange)),
            "",
            language.string("Background"),
        ]
        if log.periods.isEmpty {
            lines.append(language.string("The app has not left the screen yet."))
        }
        for period in log.periods {
            lines.append(time(period.date))
            lines.append(summary(of: period, now: now))
        }
        lines.append("")
        lines.append(language.string("Events"))
        lines.append(contentsOf: log.entries.map { "\(time($0.date))  \(title(of: $0.kind))" })
        return lines.joined(separator: "\n")
    }

    func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().second().locale(language.locale))
    }

    private func line(_ label: String.LocalizationValue, _ value: String) -> String {
        "\(language.string(label)): \(value)"
    }
}
