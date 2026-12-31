// The numbers of the design that only the engine and the calibrator need.
// Initial values, to be tuned with real measurements.

import Foundation

nonisolated enum EngineTuning {
    /// Low-pass time constant applied to every sample.
    static let filterTimeConstant: TimeInterval = 0.5
    /// Back in range needs the tilt this far under the line.
    static let hysteresisDegrees = 3.0
    static let correctionSeconds: TimeInterval = 3
    static let signalTimeout: TimeInterval = 3
    static let walkingDelay: TimeInterval = 3
    static let headTurnDegrees = 40.0
    /// Turned this long, that is the new front: sensor drift must not mute the app.
    static let headTurnRecenterSeconds: TimeInterval = 30
    static let postureDifferenceDegrees = 10.0
    /// Above this standard deviation the head is not still.
    static let stillDeviationDegrees = 3.0
    /// The second alert of a cycle, counted after the first one.
    static let repeatDelay: TimeInterval = 20
    static let silenceAfterRepeat: TimeInterval = 180
    static let silenceAfterIgnoredCycles: TimeInterval = 600
    static let ignoredCycleLimit = 3
    static let cyclesPerHour = 6
    static let silenceAfterFalseAlarm: TimeInterval = 180
    static let falseAlarmLimit = 3
    /// Absorbs floating point error when comparing times.
    static let timeTolerance: TimeInterval = 0.000_001
}
