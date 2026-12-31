// What the diagnostics screen remembers. Kept in memory only.

import Foundation

nonisolated struct DiagnosticsLog: Sendable, Equatable {
    /// A sample older than this when it arrives was held back by the system.
    static let liveLatency: TimeInterval = 1
    static let maximumEntries = 100
    static let maximumPeriods = 20
    private static let rateWindow: TimeInterval = 2

    nonisolated enum Kind: Sendable, Equatable {
        case connected(String)
        case disconnected
        case walking(Bool)
        case call(Bool)
        case interruption(Bool)
        case authorization(MotionAuthorization)
        case enteredBackground
        case returnedToForeground
    }

    nonisolated struct Entry: Sendable, Equatable, Identifiable {
        var id: Int
        var date: Date
        var kind: Kind
    }

    /// One stay in the background, judged by when each sample was measured.
    nonisolated struct BackgroundPeriod: Sendable, Equatable, Identifiable {
        var id: Int
        var date: Date
        var start: TimeInterval
        var end: TimeInterval?
        /// Delivered while still in the background.
        var liveSamples = 0
        /// Measured in the background and delivered afterwards.
        var lateSamples = 0
        fileprivate var lastLive: TimeInterval
        fileprivate var widestGap: TimeInterval = 0

        /// The longest time without a live sample, edges included.
        func longestGap(at now: TimeInterval) -> TimeInterval {
            max(widestGap, (end ?? now) - lastLive)
        }

        func length(at now: TimeInterval) -> TimeInterval {
            (end ?? now) - start
        }

        fileprivate func contains(_ time: TimeInterval) -> Bool {
            time >= start && time <= (end ?? .infinity)
        }
    }

    private(set) var latest: MotionSample?
    /// Age of the latest sample when it arrived.
    private(set) var latency: TimeInterval?
    private(set) var sampleCount = 0
    private(set) var zeroPitch: Double?
    /// Newest first.
    private(set) var entries: [Entry] = []
    /// Newest first.
    private(set) var periods: [BackgroundPeriod] = []
    private var arrivals: [TimeInterval] = []
    private var nextID = 0

    var isInBackground: Bool { periods.first.map { $0.end == nil } ?? false }

    /// Change in pitch since `markZero`, degrees.
    var pitchChange: Double? {
        guard let latest, let zeroPitch else { return nil }
        return latest.pitch - zeroPitch
    }

    /// Samples per second over the last two seconds.
    func rate(at now: TimeInterval) -> Double {
        Double(arrivals.count { now - $0 <= Self.rateWindow }) / Self.rateWindow
    }

    mutating func markZero() {
        zeroPitch = latest?.pitch
    }

    /// `arrival` is the source's current time when the event was received.
    mutating func record(_ event: MotionEvent, arrival: TimeInterval, date: Date) {
        switch event {
        case .sample(let sample): record(sample, arrival: arrival)
        case .connected(let name): append(.connected(name), date: date)
        case .disconnected:
            latest = nil
            latency = nil
            append(.disconnected, date: date)
        case .walking(let isWalking): append(.walking(isWalking), date: date)
        case .call(let isActive): append(.call(isActive), date: date)
        case .interruption(let isActive): append(.interruption(isActive), date: date)
        case .authorizationChanged(let status): append(.authorization(status), date: date)
        }
    }

    mutating func enterBackground(at time: TimeInterval, date: Date) {
        guard !isInBackground else { return }
        append(.enteredBackground, date: date)
        periods.insert(BackgroundPeriod(id: makeID(), date: date, start: time, lastLive: time), at: 0)
        if periods.count > Self.maximumPeriods { periods.removeLast() }
    }

    mutating func leaveBackground(at time: TimeInterval, date: Date) {
        guard isInBackground else { return }
        periods[0].end = max(time, periods[0].start)
        append(.returnedToForeground, date: date)
    }

    private mutating func record(_ sample: MotionSample, arrival: TimeInterval) {
        latest = sample
        latency = arrival - sample.timestamp
        sampleCount += 1
        arrivals.removeAll { arrival - $0 > Self.rateWindow }
        arrivals.append(arrival)

        guard let index = periods.firstIndex(where: { $0.contains(sample.timestamp) }) else { return }
        let beforeReturn = arrival <= (periods[index].end ?? .infinity)
        if beforeReturn, arrival - sample.timestamp < Self.liveLatency {
            periods[index].liveSamples += 1
            periods[index].widestGap = max(periods[index].widestGap, sample.timestamp - periods[index].lastLive)
            periods[index].lastLive = max(periods[index].lastLive, sample.timestamp)
        } else {
            periods[index].lateSamples += 1
        }
    }

    private mutating func append(_ kind: Kind, date: Date) {
        entries.insert(Entry(id: makeID(), date: date, kind: kind), at: 0)
        if entries.count > Self.maximumEntries { entries.removeLast() }
    }

    private mutating func makeID() -> Int {
        nextID += 1
        return nextID
    }
}
