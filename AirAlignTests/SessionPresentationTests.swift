import Foundation
import Testing
@testable import AirAlign

struct SessionPresentationTests {
    private let language: LanguageStore

    init() {
        let suite = "SessionPresentationTests.\(UUID().uuidString)"
        language = LanguageStore(defaults: UserDefaults(suiteName: suite)!, preferredLanguages: ["en"])
        language.language = .en
    }

    private func context(_ scenario: PreviewScenario = .ready) -> NowContext {
        NowContext(snapshot: scenario.snapshot, deviceName: "AirPods Pro")
    }

    private func presentation(_ context: NowContext) -> NowPresentation {
        NowPresentation(context, language: language)
    }

    @Test func readyShowsTheHeadphonesAndToday() {
        var context = context()
        #expect(presentation(context).message == "Look ahead when you start.")
        #expect(presentation(context).header == "AirPods Pro")
        #expect(presentation(context).actions == .start(isEnabled: true))

        context.totals = DayTotals(measuredSeconds: 6_000, inRangeSeconds: 5_160)
        #expect(presentation(context).message == "Today you have 1 h 40 min, 86% in your range.")
    }

    @Test func missingHeadphonesDisableTheStart() {
        var context = context()
        context.deviceName = nil
        let shown = presentation(context)

        #expect(shown.title == "No AirPods")
        #expect(shown.actions == .start(isEnabled: false))
        #expect(shown.instrument.field == .off)
        #expect(shown.instrument.flagText == "No signal")
    }

    @Test(arguments: [
        (MotionAuthorization.denied, NowPresentation.Actions.openSettings),
        (.restricted, .openSettings),
        (.notDetermined, .allowMotion),
    ])
    func missingPermissionOffersTheWayOut(authorization: MotionAuthorization, actions: NowPresentation.Actions) {
        var context = context()
        context.authorization = authorization
        let shown = presentation(context)

        #expect(shown.actions == actions)
        #expect(shown.instrument.field == .off)
        #expect(shown.instrument.flagText == "Permission missing")
    }

    @Test func alertNamesOnlyTheChannelsUsed() {
        var context = context(.alerted)
        context.alertChannels = .vibration
        #expect(presentation(context).message == "Your iPhone vibrated.")
        #expect(presentation(context).instrument.field == .alert)

        context.alertChannels = [.sound, .notification]
        #expect(presentation(context).message == "It sounded in your AirPods and I sent a notification.")
        #expect(presentation(context).actions == .alerted)
    }

    @Test func groundStaysCalmWhenNothingReachedTheUser() {
        var context = context(.alerted)
        context.settings.soundOn = false
        context.settings.vibrationOn = false
        context.settings.notificationOn = false
        let shown = presentation(context)

        #expect(shown.instrument.field == .normal)
        #expect(shown.title == "Looking down")
        #expect(shown.message == "Alerts are off. I only keep the record.")
        #expect(shown.actions == .running(isSnoozed: false))
    }

    @Test func countdownSaysWhatWillHappen() {
        var context = context(.lookingDown)
        #expect(presentation(context).message == "Sounds in 12 seconds.")

        context.settings.soundOn = false
        #expect(presentation(context).message == "Vibrates in 12 seconds.")

        context.settings.vibrationOn = false
        #expect(presentation(context).message == "I will notify you in 32 seconds.")
    }

    @Test func snoozeAndQuietHoursReplaceTheCountdown() {
        var context = context(.lookingDown)
        context.snapshot.snooze = SnoozeState(duration: .fiveMinutes, remaining: 241)
        #expect(presentation(context).message == "Alerts snoozed. 5 min left.")
        #expect(presentation(context).actions == .running(isSnoozed: true))

        context.snapshot.snooze = nil
        context.snapshot.isQuietHours = true
        #expect(presentation(context).message == "Quiet hours. I only keep the record.")
    }

    @Test(arguments: PauseReason.allCases)
    func everyPauseHasItsOwnSentence(reason: PauseReason) {
        var context = context(.paused)
        context.snapshot.pauseReason = reason
        let shown = presentation(context)

        #expect(shown.title == "Paused")
        #expect(shown.message.hasSuffix("This time does not count."))
        #expect(shown.instrument.flagText != nil)
        #expect(shown.actions == .paused)
    }

    @Test func centeringCanOnlyBeCancelledBeforeMeasuring() {
        var context = context(.centering)
        #expect(presentation(context).actions == .centering(canCancel: true))

        context.snapshot.inRangeSeconds = 90
        #expect(presentation(context).actions == .centering(canCancel: false))

        context = self.context(.confirmPosture)
        #expect(presentation(context).actions == .confirmPosture)
    }

    @Test func offersChangeTheButtons() {
        var context = context(.lookingDown)
        context.offer = .pause
        #expect(presentation(context).actions == .offerPause)

        context.offer = .recalibration
        #expect(presentation(context).actions == .offerRecalibration)
    }

    @Test(arguments: [
        (0.0, "All in your range"),
        (30.0, "Under a minute out of your range"),
        (80.0, "1 minute out of your range"),
        (300.0, "5 minutes out of your range"),
    ])
    func summaryTitleCountsTheMinutesOut(seconds: TimeInterval, title: String) {
        let start = SessionHarness.startDate
        let record = SessionRecord(
            start: start, end: start.addingTimeInterval(600), thresholdDegrees: 12, waitSeconds: 30,
            segments: seconds > 0 ? [SegmentRecord(kind: .out, start: start, end: start.addingTimeInterval(seconds))] : []
        )

        #expect(SummaryScreen.title(of: record, language: language) == title)
    }
}
