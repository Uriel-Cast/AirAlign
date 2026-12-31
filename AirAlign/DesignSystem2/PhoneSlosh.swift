// How the phone is being tilted and shaken, so the water in the drop can slosh.
// It has nothing to do with posture, which comes from the AirPods.

import CoreGraphics
import CoreMotion

final class PhoneSlosh {
    /// One motion manager for the whole app, as Core Motion asks.
    static let shared = PhoneSlosh()

    private let manager = CMMotionManager()
    private var users = 0
    /// The sideways gravity the phone has been resting at.
    private var resting: Double?

    func start() {
        users += 1
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        resting = nil
        manager.deviceMotionUpdateInterval = 1.0 / 60
        manager.startDeviceMotionUpdates()
    }

    func stop() {
        users = max(0, users - 1)
        if users == 0 { manager.stopDeviceMotionUpdates() }
    }

    /// Lean is measured from how the phone has been held lately, so any way of
    /// holding it counts as level after a moment.
    func read(_ elapsed: Double) -> (lean: Double, jolt: CGVector) {
        guard let motion = manager.deviceMotion else { return (0, .zero) }
        let sideways = motion.gravity.x
        let base = resting ?? sideways
        resting = base + (sideways - base) * min(1, elapsed / 2.5)

        let push = motion.userAcceleration
        guard abs(push.x) + abs(push.y) > 0.06 else {
            return (max(-1, min(1, (sideways - base) * 2)), .zero)
        }
        // Water goes the other way from the phone. Screen y grows downwards.
        let jolt = CGVector(
            dx: max(-1.5, min(1.5, -push.x)) * 2600,
            dy: max(-1.5, min(1.5, push.y)) * 2600
        )
        return (max(-1, min(1, (sideways - base) * 2)), jolt)
    }
}
