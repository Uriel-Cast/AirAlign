// Shared formats so every screen writes durations, percentages and times the same way.

import Foundation

extension LanguageStore {
    /// "1 h 40 min", "42 min". Rounds down to whole minutes.
    func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int(seconds) / 60)
        guard minutes >= 60 else { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) min"
    }

    /// 0.86 as "86 %" (es) or "86%" (en).
    func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// Clock time, "10:02".
    func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(locale))
    }

    /// Short weekday, "vie" or "Fri".
    func shortWeekday(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).locale(locale))
    }
}
