import Foundation
import Testing
@testable import AirAlign

/// Feeds the engine a 25 Hz stream plus a tick per second, the way the app does.
struct EngineDriver {
    static let step: TimeInterval = 0.04
    /// The input clock starts far from zero, like system uptime.
    static let origin: TimeInterval = 5_000
    /// Friday 2026-01-09 12:00:00 UTC.
    static let startDate = Date(timeIntervalSince1970: 1_767_960_000)

    static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    var engine: SessionPostureEngine
    private(set) var time = EngineDriver.origin
    /// Times in results are relative to this.
    private(set) var mark = EngineDriver.origin
    private(set) var log: [(time: TimeInterval, effect: EngineEffect)] = []
    var neutral: Double
    var sign: Double
    private var lastTick = EngineDriver.origin

    init(wait: Int = 30, threshold: Double = 12, quietHours: QuietHours = QuietHours()) {
        let configuration = EngineConfiguration(
            neutralPitch: 0,
            pitchSign: -1,
            thresholdDegrees: threshold,
            waitSeconds: wait,
            quietHours: quietHours,
            calendar: Self.utc
        )
        engine = SessionPostureEngine(configuration: configuration)
        neutral = configuration.neutralPitch
        sign = configuration.pitchSign
    }

    /// A session already centered and in range, with `mark` set to now.
    static func started(wait: Int = 30, threshold: Double = 12, quietHours: QuietHours = QuietHours()) -> EngineDriver {
        var driver = EngineDriver(wait: wait, threshold: threshold, quietHours: quietHours)
        driver.start()
        driver.hold(0, for: 2.04)
        #expect(driver.snapshot.phase == .inRange)
        driver.setMark()
        return driver
    }

    var snapshot: EngineSnapshot { engine.snapshot }
    var record: SessionRecord { engine.record! }
    var elapsedSinceMark: TimeInterval { time - mark }

    mutating func setMark() {
        mark = time
    }

    mutating func start() {
        send(.start(at: time, date: Self.startDate))
    }

    @discardableResult
    mutating func send(_ input: EngineInput) -> [EngineEffect] {
        let effects = engine.handle(input)
        log += effects.map { (time, $0) }
        return effects
    }

    func sample(tilt: Double, roll: Double = 0, yaw: Double = 0) -> MotionSample {
        MotionSample(timestamp: time, pitch: neutral + sign * tilt, roll: roll, yaw: yaw)
    }

    /// Holds the head at `tilt` degrees of forward tilt.
    mutating func hold(_ tilt: Double, for seconds: TimeInterval, roll: Double = 0, yaw: Double = 0) {
        let count = Int((seconds / Self.step).rounded())
        let begin = time
        for index in 1...max(1, count) {
            time = begin + Double(index) * Self.step
            send(.sample(sample(tilt: tilt, roll: roll, yaw: yaw)))
            tickIfDue()
        }
    }

    /// Time passes and the sensor says nothing.
    mutating func silence(for seconds: TimeInterval) {
        let end = time + seconds
        while time < end - 0.000_001 {
            time = min(end, time + 1)
            send(.tick(at: time))
        }
    }

    /// Moves the input clock without telling the engine.
    mutating func jump(_ seconds: TimeInterval) {
        time += seconds
    }

    private mutating func tickIfDue() {
        if time - lastTick >= 1 {
            lastTick = time
            send(.tick(at: time))
        }
    }

    // MARK: Results

    private func times(where matches: (EngineEffect) -> Bool) -> [TimeInterval] {
        log.filter { $0.time > mark && matches($0.effect) }.map { $0.time - mark }
    }

    func alertTimes(level: Int) -> [TimeInterval] {
        times { if case .playAlert(let alert) = $0 { alert.level == level } else { false } }
    }

    var notificationTimes: [TimeInterval] {
        times { if case .postNotification = $0 { true } else { false } }
    }

    var offerPauseTimes: [TimeInterval] { times { $0 == .offerPause } }
    var offerRecalibrationTimes: [TimeInterval] { times { $0 == .offerRecalibration } }

    var corrections: [TimeInterval] {
        log.compactMap { if case .returnedToRange(let after) = $0.effect { after } else { nil } }
    }

    func transitionTimes(to phase: PosturePhase) -> [TimeInterval] {
        times { if case .phaseChanged(_, let next) = $0 { next == phase } else { false } }
    }

    var endedEffects: [(record: SessionRecord, discard: Bool)] {
        log.compactMap { if case .ended(let record, let discard) = $0.effect { (record, discard) } else { nil } }
    }
}

/// The acceptance table allows a second either way because of the filter.
func expectTimes(
    _ actual: [TimeInterval],
    _ expected: [TimeInterval],
    tolerance: TimeInterval = 1,
    sourceLocation: SourceLocation = #_sourceLocation
) {
    let matches = actual.count == expected.count && zip(actual, expected).allSatisfy { abs($0 - $1) <= tolerance }
    #expect(matches, "got \(actual), expected \(expected)", sourceLocation: sourceLocation)
}
