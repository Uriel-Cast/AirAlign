// The posture session state machine of design sections 5 and 6.
// It owns no clock: every time below comes from an input, and is kept as
// seconds since the session started.

import Foundation

nonisolated struct SessionPostureEngine: PostureEngine {
    private var configuration: EngineConfiguration
    private var phase = PosturePhase.ready
    private var journal: EngineJournal?

    // Time base: `elapsedAnchor` seconds had passed at `inputAnchor` in input time.
    private var inputAnchor: TimeInterval = 0
    private var elapsedAnchor: TimeInterval = 0
    private var now: TimeInterval = 0

    // Signal
    private var filter = EngineSignalFilter()
    private var lastSignal: TimeInterval = 0
    private var measuredUntil: TimeInterval = 0

    // Centering
    private var centering = EngineCenteringWindow()
    private var poseToConfirm: EnginePose?
    private var neutralPitch: Double
    private var acceptedPitch: Double?
    private var centerRoll = 0.0
    private var centerYaw = 0.0
    private var turnedSince: TimeInterval?

    // Pauses
    private var pauseCauses: [PauseReason] = []
    private var pausedSince: TimeInterval?
    private var walkingStart: TimeInterval?

    // Alerts
    private var policy = EngineAlertPolicy()
    private var isCounting = false
    private var correctionStart: TimeInterval?
    private var peak = 0.0
    private var snooze: (duration: SnoozeDuration, end: TimeInterval?)?
    private var snoozeEndedAt: TimeInterval = 0

    init(configuration: EngineConfiguration) {
        self.configuration = configuration
        neutralPitch = configuration.neutralPitch
    }

    var record: SessionRecord? { journal?.record }

    var snapshot: EngineSnapshot {
        guard let record = journal?.record else {
            return EngineSnapshot(limit: configuration.thresholdDegrees)
        }
        let isActive = phase.isSessionActive
        return EngineSnapshot(
            phase: phase,
            tilt: tilt,
            roll: filter.pose.map { EngineAngle.wrapped($0.roll - centerRoll) } ?? 0,
            limit: configuration.thresholdDegrees,
            countdownProgress: countdownProgress,
            secondsToAlert: secondsToAlert,
            isSilenced: isActive && policy.isHolding(at: now),
            snooze: snooze.map { SnoozeState(duration: $0.duration, remaining: $0.end.map { max(0, $0 - now) }) },
            isQuietHours: isActive && isQuiet,
            isHeadTurned: isActive && isHeadTurned,
            pauseReason: phase == .paused ? currentPauseReason : nil,
            postureDifferenceToConfirm: poseToConfirm.map { abs($0.pitch - configuration.neutralPitch) },
            elapsed: now,
            inRangeSeconds: record.inRangeSeconds,
            outSeconds: record.outSeconds
        )
    }

    mutating func handle(_ input: EngineInput) -> [EngineEffect] {
        var effects: [EngineEffect] = []

        switch input {
        case .start(let time, let date):
            start(at: time, date: date, &effects)
        case .updateConfiguration(let new, let time):
            if phase.isSessionActive { advance(to: elapsed(at: time), &effects) }
            apply(new, &effects)
        default:
            guard phase.isSessionActive else { return [] }
            handleActive(input, &effects)
        }

        if journal?.takeChanges() == true, phase != .ended {
            effects.append(.recordChanged)
        }
        return effects
    }

    // MARK: - Inputs

    private mutating func handleActive(_ input: EngineInput, _ effects: inout [EngineEffect]) {
        if case .syncClock(let date, let time) = input, let start = journal?.record.start {
            inputAnchor = time
            elapsedAnchor = max(now, date.timeIntervalSince(start))
            advance(to: elapsedAnchor, &effects)
            return
        }

        let time: TimeInterval = switch input {
        case .sample(let sample): sample.timestamp
        case .tick(let at), .beginPause(_, let at), .endPause(_, let at), .snooze(_, let at),
             .cancelSnooze(let at), .falseAlarm(let at), .confirmPosture(_, let at), .end(let at): at
        case .start(let at, _), .syncClock(_, let at), .updateConfiguration(_, let at): at
        }
        advance(to: elapsed(at: time), &effects)
        // A long pause may have ended the session while time advanced.
        guard phase.isSessionActive else { return }

        switch input {
        case .sample(let sample):
            process(sample, &effects)
        case .beginPause(let reason, _):
            beginPause(reason, &effects)
        case .endPause(let reason, _):
            endPause(reason, &effects)
        case .snooze(let duration, _):
            startSnooze(duration, &effects)
        case .cancelSnooze:
            if snooze != nil { finishSnooze(at: now) }
        case .falseAlarm:
            markFalseAlarm(&effects)
        case .confirmPosture(let accepted, _):
            confirmPosture(accepted: accepted, &effects)
        case .end:
            finish(at: now, reason: .user, &effects)
        case .start, .tick, .syncClock, .updateConfiguration:
            break
        }
    }

    private mutating func start(at time: TimeInterval, date: Date, _ effects: inout [EngineEffect]) {
        guard !phase.isSessionActive else { return }
        let previous = phase
        self = SessionPostureEngine(configuration: configuration)
        phase = previous
        inputAnchor = time
        journal = EngineJournal(record: SessionRecord(
            start: date,
            thresholdDegrees: configuration.thresholdDegrees,
            waitSeconds: configuration.waitSeconds
        ))
        change(to: .centering, &effects)
    }

    private mutating func apply(_ new: EngineConfiguration, _ effects: inout [EngineEffect]) {
        let old = configuration
        configuration = new
        let isRecalibrated = new.neutralPitch != old.neutralPitch || new.pitchSign != old.pitchSign

        if isRecalibrated {
            neutralPitch = new.neutralPitch
            acceptedPitch = nil
            poseToConfirm = nil
            centering.reset()
        }
        if new.waitSeconds != old.waitSeconds || new.thresholdDegrees != old.thresholdDegrees {
            // A pending repeat keeps its distance to the first alert; a countdown starts over.
            if policy.isAwaitingRepeat {
                policy.countdown += Double(new.waitSeconds - old.waitSeconds)
            } else {
                policy.countdown = 0
            }
        }
        guard phase.isSessionActive else { return }
        journal?.update(threshold: new.thresholdDegrees, wait: new.waitSeconds)

        // An open alert means nothing under a new neutral, or under a line the head has not crossed.
        let isNowUnderLine = new.thresholdDegrees != old.thresholdDegrees && tilt <= new.thresholdDegrees
        if phase.isMeasuring, isRecalibrated || isNowUnderLine {
            policy.interrupt()
            isCounting = false
            correctionStart = nil
            change(to: .inRange, &effects)
        }
    }

    // MARK: - Time

    private func elapsed(at inputTime: TimeInterval) -> TimeInterval {
        elapsedAnchor + (inputTime - inputAnchor)
    }

    /// Moves to `time`, applying in order everything that was due on the way.
    private mutating func advance(to time: TimeInterval, _ effects: inout [EngineEffect]) {
        if time.isFinite { now = max(now, time) }

        while phase.isSessionActive {
            let walkingDue = walkingStart.map { $0 + EngineTuning.walkingDelay }
            if let pausedSince {
                let limit = pausedSince + PostureRules.maximumPauseSeconds
                if let walkingDue, walkingDue <= now + EngineTuning.timeTolerance, walkingDue < limit {
                    confirmWalking(at: walkingDue, &effects)
                } else if now >= limit - EngineTuning.timeTolerance {
                    finish(at: limit, reason: .pausedTooLong, &effects)
                } else {
                    break
                }
            } else {
                let signalLost = lastSignal + EngineTuning.signalTimeout
                if let walkingStart, let walkingDue,
                   walkingDue <= now + EngineTuning.timeTolerance, walkingDue <= signalLost {
                    confirmWalking(at: walkingStart, &effects)
                } else if now >= signalLost - EngineTuning.timeTolerance {
                    enterPause(from: lastSignal, &effects)
                } else {
                    break
                }
            }
        }
        guard phase.isSessionActive else { return }

        if pausedSince != nil {
            journal?.extendPause(to: now)
        }
        if let end = snooze?.end, now >= end - EngineTuning.timeTolerance {
            finishSnooze(at: end)
        }
        if isQuiet, policy.isAwaitingRepeat || phase == .alerted {
            policy.cancelRepeat()
            dropAlertedPhase(&effects)
        }
        journal?.flushTrace(upTo: pausedSince == nil ? walkingStart ?? now : now)
    }

    // MARK: - Samples

    private mutating func process(_ sample: MotionSample, _ effects: inout [EngineEffect]) {
        guard filter.add(sample) else { return }
        if pausedSince != nil {
            // Only the silence of the sensor ends by itself when a sample shows up.
            guard pauseCauses.isEmpty else { return }
            resume(&effects)
        }
        let previousSignal = lastSignal
        lastSignal = now

        if walkingStart != nil {
            if phase.isMeasuring {
                let tilt = tilt
                journal?.holdTilt(tilt, at: now)
            }
            centering.reset()
            isCounting = false
            correctionStart = nil
            return
        }

        if phase == .centering {
            guard poseToConfirm == nil, let pose = centering.add(sample, at: now) else { return }
            evaluate(pose, &effects)
        } else if phase.isMeasuring {
            let (kind, tilt) = (measuredKind, tilt)
            journal?.measure(kind, from: measuredUntil, to: now)
            journal?.addTilt(tilt, at: now)
            measuredUntil = now
            followHeadTurn()
            advanceCountdown(from: previousSignal)
            evaluatePosture(&effects)
        }
    }

    // MARK: - Centering

    private mutating func evaluate(_ pose: EnginePose, _ effects: inout [EngineEffect]) {
        let fromCalibration = abs(pose.pitch - configuration.neutralPitch)
        // A pose the user already accepted today is not questioned again.
        let fromAccepted = acceptedPitch.map { abs(pose.pitch - $0) } ?? .infinity
        if min(fromCalibration, fromAccepted) > EngineTuning.postureDifferenceDegrees {
            poseToConfirm = pose
            effects.append(.askPostureConfirmation(differenceDegrees: fromCalibration))
        } else {
            beginMeasuring(from: pose, &effects)
        }
    }

    private mutating func confirmPosture(accepted: Bool, _ effects: inout [EngineEffect]) {
        guard let pose = poseToConfirm else { return }
        poseToConfirm = nil
        centering.reset()
        if accepted {
            acceptedPitch = pose.pitch
            beginMeasuring(from: pose, &effects)
        }
    }

    private mutating func beginMeasuring(from pose: EnginePose, _ effects: inout [EngineEffect]) {
        neutralPitch = pose.pitch
        centerRoll = pose.roll
        centerYaw = pose.yaw
        turnedSince = nil
        centering.reset()
        measuredUntil = now
        isCounting = false
        correctionStart = nil
        change(to: .inRange, &effects)
    }

    // MARK: - Posture and alerts

    private var tilt: Double {
        filter.pose.map { configuration.pitchSign * ($0.pitch - neutralPitch) } ?? 0
    }

    private var isHeadTurned: Bool {
        guard phase.isMeasuring, let pose = filter.pose else { return false }
        return abs(EngineAngle.wrapped(pose.yaw - centerYaw)) > EngineTuning.headTurnDegrees
    }

    private mutating func followHeadTurn() {
        guard isHeadTurned, let pose = filter.pose else {
            turnedSince = nil
            return
        }
        let since = turnedSince ?? now
        turnedSince = since
        if now - since >= EngineTuning.headTurnRecenterSeconds - EngineTuning.timeTolerance {
            centerYaw = pose.yaw
            turnedSince = nil
        }
    }

    private var isQuiet: Bool {
        guard let journal else { return false }
        return configuration.quietHours.contains(journal.date(now), calendar: configuration.calendar)
    }

    /// Snoozed or in quiet hours: measure, never alert.
    private var isSuppressed: Bool { snooze != nil || isQuiet }

    private var measuredKind: SegmentKind { phase == .inRange ? .inRange : .out }

    private mutating func advanceCountdown(from previousSignal: TimeInterval) {
        guard !isSuppressed, !policy.isHolding(at: now) else {
            // The next alert reports the peak of its own countdown.
            policy.countdown = 0
            peak = 0
            return
        }
        guard isCounting else { return }
        let start = max(previousSignal, snoozeEndedAt, policy.holdEnd)
        policy.countdown += max(0, now - start)
    }

    private mutating func evaluatePosture(_ effects: inout [EngineEffect]) {
        let tilt = tilt
        let limit = configuration.thresholdDegrees

        if phase == .inRange {
            guard tilt > limit else { return }
            policy.countdown = 0
            peak = tilt
            correctionStart = nil
            isCounting = !isHeadTurned
            change(to: .lookingDown, &effects)
            return
        }

        peak = max(peak, tilt)
        // An alert's peak stops growing once the countdown for the next one starts.
        if policy.isAwaitingRepeat || policy.isHolding(at: now), let open = policy.episode.last {
            journal?.raisePeak(open, to: tilt)
        }
        if tilt < limit - EngineTuning.hysteresisDegrees {
            isCounting = false
            let start = correctionStart ?? now
            correctionStart = start
            if now - start >= EngineTuning.correctionSeconds - EngineTuning.timeTolerance {
                correct(at: start, &effects)
            }
            return
        }
        correctionStart = nil
        isCounting = !isHeadTurned
        if isCounting {
            alertIfDue(&effects)
        }
    }

    private mutating func alertIfDue(_ effects: inout [EngineEffect]) {
        guard let journal, !isSuppressed, !policy.isHolding(at: now) else { return }
        let wait = Double(configuration.waitSeconds)

        if !policy.isAwaitingRepeat {
            guard policy.countdown >= wait - EngineTuning.timeTolerance else { return }
            let alert = AlertRecord(time: journal.date(now), peakDegrees: peak)
            self.journal?.add(alert)
            policy.startCycle(alert.id, at: now)
            change(to: .alerted, &effects)
            effects.append(.playAlert(EngineAlert(id: alert.id, level: 1, peakDegrees: alert.peakDegrees)))
        } else {
            guard policy.countdown >= wait + EngineTuning.repeatDelay - EngineTuning.timeTolerance,
                  let id = policy.episode.last
            else { return }
            self.journal?.updateAlert(id) { $0.level = 2 }
            let alert = EngineAlert(id: id, level: 2, peakDegrees: self.journal?.alert(id)?.peakDegrees ?? peak)
            effects.append(.playAlert(alert))
            effects.append(.postNotification(alert))
            if policy.finishIgnoredCycle(at: now) {
                effects.append(.offerPause)
            }
            peak = tilt
        }
    }

    /// `time` is when the head came back up, three seconds before it was confirmed.
    private mutating func correct(at time: TimeInterval, _ effects: inout [EngineEffect]) {
        var firstCorrection: TimeInterval?
        if let journal {
            let corrected = journal.date(time)
            for id in policy.episode {
                guard let alert = journal.alert(id), !alert.falseAlarm else { continue }
                let after = max(0, corrected.timeIntervalSince(alert.time))
                self.journal?.updateAlert(id) { $0.correctedAfter = after }
                firstCorrection = firstCorrection ?? after
            }
        }
        policy.correct()
        isCounting = false
        correctionStart = nil
        change(to: .inRange, &effects)
        if let firstCorrection, !isSuppressed {
            effects.append(.returnedToRange(correctedAfter: firstCorrection))
        }
    }

    private mutating func markFalseAlarm(_ effects: inout [EngineEffect]) {
        guard let latest = journal?.record.alerts.last, !latest.falseAlarm else { return }
        journal?.updateAlert(latest.id) { $0.falseAlarm = true }
        let offerRecalibration = policy.markFalseAlarm(latest.id, at: now)
        dropAlertedPhase(&effects)
        if offerRecalibration {
            effects.append(.offerRecalibration)
        }
    }

    private mutating func dropAlertedPhase(_ effects: inout [EngineEffect]) {
        if phase == .alerted {
            change(to: .lookingDown, &effects)
        }
    }

    private var countdownProgress: Double? {
        let filled = min(1, policy.countdown / Double(configuration.waitSeconds))
        switch phase {
        case .lookingDown:
            return isSuppressed || policy.isHolding(at: now) ? nil : filled
        case .alerted:
            return policy.isAwaitingRepeat || policy.isHolding(at: now) ? 1 : filled
        case .ready, .centering, .inRange, .paused, .ended:
            return nil
        }
    }

    private var secondsToAlert: Int? {
        guard phase == .lookingDown || phase == .alerted, !isSuppressed, !policy.isHolding(at: now) else {
            return nil
        }
        let target = Double(configuration.waitSeconds) + (policy.isAwaitingRepeat ? EngineTuning.repeatDelay : 0)
        return max(0, Int((target - policy.countdown - 0.001).rounded(.up)))
    }

    // MARK: - Snooze

    private mutating func startSnooze(_ duration: SnoozeDuration, _ effects: inout [EngineEffect]) {
        snooze = (duration, duration.seconds.map { now + $0 })
        policy.snooze()
        dropAlertedPhase(&effects)
    }

    private mutating func finishSnooze(at time: TimeInterval) {
        snooze = nil
        snoozeEndedAt = time
        policy.countdown = 0
    }

    // MARK: - Pauses

    private var currentPauseReason: PauseReason { pauseCauses.first ?? .noSignal }

    private mutating func beginPause(_ reason: PauseReason, _ effects: inout [EngineEffect]) {
        guard reason != .noSignal, !pauseCauses.contains(reason) else { return }
        if reason == .walking {
            if walkingStart == nil { walkingStart = now }
            return
        }
        pauseCauses.append(reason)
        if pausedSince == nil {
            enterPause(from: now, &effects)
        } else {
            changePauseReason(at: now)
        }
    }

    private mutating func endPause(_ reason: PauseReason, _ effects: inout [EngineEffect]) {
        if reason == .walking, walkingStart != nil {
            walkingStart = nil
            journal?.releaseHeldTilts()
            return
        }
        guard let index = pauseCauses.firstIndex(of: reason) else { return }
        pauseCauses.remove(at: index)
        if pauseCauses.isEmpty {
            resume(&effects)
        } else {
            changePauseReason(at: now)
        }
    }

    /// The walk lasted long enough. `time` is where its pause begins, or where its reason does.
    private mutating func confirmWalking(at time: TimeInterval, _ effects: inout [EngineEffect]) {
        walkingStart = nil
        pauseCauses.append(.walking)
        if pausedSince == nil {
            enterPause(from: time, &effects)
        } else {
            changePauseReason(at: time)
        }
    }

    private mutating func changePauseReason(at time: TimeInterval) {
        let reason = currentPauseReason
        journal?.changePause(to: reason, at: time)
    }

    private mutating func enterPause(from time: TimeInterval, _ effects: inout [EngineEffect]) {
        pausedSince = time
        journal?.discardHeldTilts()
        let reason = currentPauseReason
        journal?.openPause(reason, at: time)
        policy.interrupt()
        isCounting = false
        correctionStart = nil
        poseToConfirm = nil
        centering.reset()
        change(to: .paused, &effects)
    }

    private mutating func resume(_ effects: inout [EngineEffect]) {
        journal?.extendPause(to: now)
        pausedSince = nil
        lastSignal = now
        centering.reset()
        change(to: .centering, &effects)
    }

    // MARK: - End

    private mutating func finish(at time: TimeInterval, reason: SessionEndReason, _ effects: inout [EngineEffect]) {
        now = time
        if pausedSince != nil {
            journal?.extendPause(to: time)
        } else if phase.isMeasuring, walkingStart == nil {
            let kind = measuredKind
            journal?.measure(kind, from: measuredUntil, to: time)
        }
        journal?.close(at: time, reason: reason)
        pausedSince = nil
        pauseCauses = []
        walkingStart = nil
        snooze = nil
        poseToConfirm = nil
        policy.interrupt()
        change(to: .ended, &effects)
        if let record = journal?.record {
            // Paused time does not count: a session needs a minute of measured posture.
            let discard = record.measuredSeconds < PostureRules.minimumSessionSeconds - EngineTuning.timeTolerance
            effects.append(.ended(record, discard: discard))
        }
    }

    private mutating func change(to next: PosturePhase, _ effects: inout [EngineEffect]) {
        guard next != phase else { return }
        effects.append(.phaseChanged(from: phase, to: next))
        phase = next
    }
}

nonisolated private extension PosturePhase {
    var isMeasuring: Bool {
        self == .inRange || self == .lookingDown || self == .alerted
    }
}
