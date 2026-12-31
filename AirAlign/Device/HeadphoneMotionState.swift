// Turns what the system reports about headphones into `MotionEvent`s.
// Pure state, so every rule is testable without hardware.

import Foundation

/// A raw report from the system.
nonisolated enum HeadphoneSignal: Sendable, Equatable {
    case connection(Bool)
    case sample(MotionSample)
    /// What the headphone activity classifier says. Both may be `false` when unsure.
    case activity(isMoving: Bool, isStill: Bool)
    case calls(active: Bool)
    case interruption(began: Bool)
    /// The app became active again.
    case appBecameActive
    case authorization(MotionAuthorization)
    /// The audio route changed, so the reported device name may differ.
    case routeChanged
}

nonisolated struct HeadphoneMotionState: Sendable, Equatable {
    private(set) var authorization: MotionAuthorization
    private(set) var isConnected = false
    private(set) var isSampling = false
    private(set) var isWalking = false
    private(set) var isInCall = false
    private(set) var isInterrupted = false
    /// Samples measured up to this moment belong to the connection that ended.
    private var disconnectedAt: TimeInterval?

    init(authorization: MotionAuthorization = .notDetermined) {
        self.authorization = authorization
    }

    /// `now` is in the time base of `MotionSample.timestamp`. `deviceName` is only
    /// read for a new connection, because asking the system for it is not free.
    mutating func apply(
        _ signal: HeadphoneSignal, at now: TimeInterval, deviceName: @autoclosure () -> String
    ) -> [MotionEvent] {
        switch signal {
        case .connection(true):
            disconnectedAt = nil
            guard !isConnected else { return [] }
            isConnected = true
            return [.connected(deviceName: deviceName())]

        case .connection(false):
            disconnectedAt = now
            guard isConnected else { return [] }
            isConnected = false
            // Ending the walk after the disconnection keeps a paused session paused.
            return [.disconnected] + endWalking()

        case .sample(let sample):
            guard sample.pitch.isFinite, sample.roll.isFinite, sample.yaw.isFinite else { return [] }
            if let disconnectedAt, sample.timestamp <= disconnectedAt { return [] }
            var events: [MotionEvent] = []
            // Data from the headphones proves they are there, even if no callback said so.
            if !isConnected {
                isConnected = true
                disconnectedAt = nil
                events.append(.connected(deviceName: deviceName()))
            }
            if isSampling { events.append(.sample(sample)) }
            return events

        case .activity(let isMoving, let isStill):
            guard isSampling else { return [] }
            if isMoving, !isWalking {
                isWalking = true
                return [.walking(true)]
            }
            if isStill, !isMoving { return endWalking() }
            return []

        case .calls(let active):
            guard active != isInCall else { return [] }
            isInCall = active
            return [.call(active)]

        case .interruption(let began):
            guard began != isInterrupted else { return [] }
            isInterrupted = began
            return [.interruption(began)]

        case .appBecameActive:
            // The system does not promise to report the end of an interruption.
            guard isInterrupted else { return [] }
            isInterrupted = false
            return [.interruption(false)]

        case .authorization(let status):
            guard status != authorization else { return [] }
            authorization = status
            return [.authorizationChanged(status)]

        case .routeChanged:
            return []
        }
    }

    /// Repeats the pause causes that are already there, for a consumer that starts now.
    mutating func startSampling() -> [MotionEvent] {
        guard !isSampling else { return [] }
        isSampling = true
        var events: [MotionEvent] = []
        if isInCall { events.append(.call(true)) }
        if isInterrupted { events.append(.interruption(true)) }
        return events
    }

    mutating func stopSampling() -> [MotionEvent] {
        guard isSampling else { return [] }
        isSampling = false
        return endWalking()
    }

    private mutating func endWalking() -> [MotionEvent] {
        guard isWalking else { return [] }
        isWalking = false
        return [.walking(false)]
    }
}
