// What the instrument and the black-box trace views take, and the instrument's geometry.
// The views themselves live in DesignSystem2.

import Foundation
import CoreGraphics

nonisolated enum InstrumentFieldState: Sendable, Equatable {
    case normal
    /// An alert has sounded: orange ground.
    case alert
    /// No data: gray sky, ground and wings.
    case off
}

nonisolated struct InstrumentModel: Sendable, Equatable {
    /// Degrees of forward tilt, positive is head down. The view clamps to `InstrumentGeometry.tiltRange`.
    var tilt: Double
    /// Degrees; rotates the ground around (center, reference height).
    var roll: Double
    /// The line, T. `nil` hides it and its label.
    var limit: Double?
    var field: InstrumentFieldState
    /// Fill of the limit line, 0...1. `nil` draws no fill.
    var countdownProgress: Double?
    /// Already localized text on the striped band ("No signal"). `nil` hides the band.
    var flagText: String?
    /// The white "N°" capsule on the ground edge.
    var showsValue: Bool
    /// "You drop to N°" water mark, in degrees.
    var slumpMark: Double?
    /// Draws the grab handle on the limit line. Screens add the drag gesture
    /// using `InstrumentGeometry`.
    var showsLimitHandle: Bool
    var showsLadder: Bool
    /// Height of the fixed reference as a fraction of the instrument's height.
    var referenceFraction: Double
    /// A ring around the drop while a pose is being held, 0...1. `nil` draws none.
    var holdProgress: Double?

    init(
        tilt: Double = 0,
        roll: Double = 0,
        limit: Double? = Double(PostureRules.defaultThresholdDegrees),
        field: InstrumentFieldState = .normal,
        countdownProgress: Double? = nil,
        flagText: String? = nil,
        showsValue: Bool = true,
        slumpMark: Double? = nil,
        showsLimitHandle: Bool = false,
        showsLadder: Bool = true,
        referenceFraction: Double = InstrumentGeometry.defaultReferenceFraction,
        holdProgress: Double? = nil
    ) {
        self.holdProgress = holdProgress
        self.tilt = tilt
        self.roll = roll
        self.limit = limit
        self.field = field
        self.countdownProgress = countdownProgress
        self.flagText = flagText
        self.showsValue = showsValue
        self.slumpMark = slumpMark
        self.showsLimitHandle = showsLimitHandle
        self.showsLadder = showsLadder
        self.referenceFraction = referenceFraction
    }

    /// The model for a live session. `flagText` is shown only while paused.
    /// Ready and ended show a level instrument without the value.
    init(snapshot: EngineSnapshot, flagText: String? = nil) {
        let isMeasuring = switch snapshot.phase {
        case .inRange, .lookingDown, .alerted: true
        case .ready, .centering, .paused, .ended: false
        }
        let field: InstrumentFieldState = switch snapshot.phase {
        case .alerted: .alert
        case .paused: .off
        case .ready, .centering, .inRange, .lookingDown, .ended: .normal
        }
        self.init(
            tilt: isMeasuring ? snapshot.tilt : 0,
            roll: isMeasuring ? snapshot.roll : 0,
            limit: snapshot.limit,
            field: field,
            countdownProgress: isMeasuring ? snapshot.countdownProgress : nil,
            flagText: snapshot.phase == .paused ? flagText : nil,
            showsValue: isMeasuring
        )
    }
}

/// Where things sit inside an instrument of a given height. The view uses it and so
/// does any overlay (drag handle, countdown digit).
nonisolated struct InstrumentGeometry: Sendable, Equatable {
    static let defaultReferenceFraction = 0.5
    static let tiltRange: ClosedRange<Double> = -15...40
    static let ladderRange: ClosedRange<Int> = 0...30

    var height: CGFloat
    var referenceFraction: Double

    init(height: CGFloat, referenceFraction: Double = InstrumentGeometry.defaultReferenceFraction) {
        self.height = height
        self.referenceFraction = referenceFraction
    }

    /// R: the fixed wings, "looking ahead".
    var referenceY: CGFloat { height * referenceFraction }
    /// k: how far the drop travels per degree, less in short frames.
    var pointsPerDegree: CGFloat { min(6, max(2.5, height / 140)) }

    /// Vertical position of an angle, `R + degrees * k`: a head that drops takes the drop down.
    func y(forDegrees degrees: Double) -> CGFloat {
        referenceY + CGFloat(degrees) * pointsPerDegree
    }

    func degrees(forY y: CGFloat) -> Double {
        Double((y - referenceY) / pointsPerDegree)
    }
}

/// Input of the black-box trace: time runs down, angle runs right.
nonisolated struct TraceModel: Sendable, Equatable {
    nonisolated struct Pause: Sendable, Equatable {
        /// Seconds from `start`.
        var offset: TimeInterval
        var duration: TimeInterval
        var reason: PauseReason?

        init(offset: TimeInterval, duration: TimeInterval, reason: PauseReason? = nil) {
            self.offset = offset
            self.duration = duration
            self.reason = reason
        }
    }

    nonisolated struct Alert: Sendable, Equatable, Identifiable {
        var id: UUID
        /// Seconds from `start`.
        var offset: TimeInterval
        var peakDegrees: Double
        var correctedAfter: TimeInterval?
        var falseAlarm: Bool

        init(id: UUID, offset: TimeInterval, peakDegrees: Double, correctedAfter: TimeInterval?, falseAlarm: Bool) {
            self.id = id
            self.offset = offset
            self.peakDegrees = peakDegrees
            self.correctedAfter = correctedAfter
            self.falseAlarm = falseAlarm
        }
    }

    var start: Date
    var end: Date
    /// One value per `sampleInterval` from `start`; `nil` is a gap.
    var samples: [Double?]
    var sampleInterval: TimeInterval
    var limit: Double
    var pauses: [Pause]
    var alerts: [Alert]

    init(
        start: Date,
        end: Date,
        samples: [Double?],
        sampleInterval: TimeInterval = TraceCodec.interval,
        limit: Double,
        pauses: [Pause] = [],
        alerts: [Alert] = []
    ) {
        self.start = start
        self.end = end
        self.samples = samples
        self.sampleInterval = sampleInterval
        self.limit = limit
        self.pauses = pauses
        self.alerts = alerts
    }

    /// Works for finished and running sessions.
    init(session: SessionRecord) {
        self.init(
            start: session.start,
            end: session.lastKnownDate,
            samples: TraceCodec.decode(session.trace),
            limit: session.thresholdDegrees,
            pauses: session.segments.filter { $0.kind == .paused }.map {
                Pause(offset: $0.start.timeIntervalSince(session.start), duration: $0.duration, reason: $0.reason)
            },
            alerts: session.alerts.map {
                Alert(
                    id: $0.id,
                    offset: $0.time.timeIntervalSince(session.start),
                    peakDegrees: $0.peakDegrees,
                    correctedAfter: $0.correctedAfter,
                    falseAlarm: $0.falseAlarm
                )
            }
        )
    }

    var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
}
