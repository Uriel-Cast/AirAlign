// Motion input: samples, events and the source that produces them.

import Foundation
import Observation

/// One head attitude reading, straight from the sensor. No filtering, no calibration.
nonisolated struct MotionSample: Sendable, Equatable, Codable {
    /// Monotonic seconds in the source's time base (system uptime for real hardware).
    var timestamp: TimeInterval
    /// Raw pitch in degrees. Negative is assumed to mean "head down" until calibration says otherwise.
    var pitch: Double
    /// Raw roll in degrees.
    var roll: Double
    /// Raw yaw in degrees.
    var yaw: Double

    init(timestamp: TimeInterval, pitch: Double, roll: Double = 0, yaw: Double = 0) {
        self.timestamp = timestamp
        self.pitch = pitch
        self.roll = roll
        self.yaw = yaw
    }
}

nonisolated enum MotionAuthorization: String, Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
    case restricted
}

nonisolated enum MotionEvent: Sendable, Equatable {
    case sample(MotionSample)
    /// Compatible headphones are connected. The name is what the system reports, for display.
    case connected(deviceName: String)
    case disconnected
    /// The wearer started (`true`) or stopped (`false`) walking.
    case walking(Bool)
    /// A phone or FaceTime call started or ended.
    case call(Bool)
    /// Any other audio or system interruption started or ended.
    case interruption(Bool)
    case authorizationChanged(MotionAuthorization)
}

/// A source of head motion. Implementations are `@Observable` so views can read
/// `authorization` and `connectedDeviceName` directly.
@MainActor
protocol MotionSource: AnyObject, Observable {
    /// `false` when this device cannot read headphone motion at all.
    var isSupported: Bool { get }
    var authorization: MotionAuthorization { get }
    /// `nil` when no compatible headphones are connected.
    /// Kept up to date whether or not sampling is running, as far as the system allows.
    var connectedDeviceName: String? { get }
    var isRunning: Bool { get }
    /// "Now" in the same time base as `MotionSample.timestamp`. Used to tick the engine.
    var currentTime: TimeInterval { get }

    /// Shows the system prompt when needed and returns the resulting status.
    func requestAuthorization() async -> MotionAuthorization
    /// Starts sampling (about 25 Hz). Calling it twice is harmless.
    func start()
    func stop()
    /// A new stream on every call. Every live stream receives every event.
    func events() -> AsyncStream<MotionEvent>
}

/// A source driven by a slider, for "try without AirPods". Nothing it produces is saved.
@MainActor
protocol DemoMotionSource: MotionSource {
    /// Degrees of forward tilt. The source emits `pitch == -demoTilt`,
    /// which matches `CalibrationRecord.fallback` (neutral 0, sign -1).
    var demoTilt: Double { get set }
}
