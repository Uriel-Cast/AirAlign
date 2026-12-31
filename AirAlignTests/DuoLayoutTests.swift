import CoreGraphics
import Foundation
import Testing
@testable import AirAlign

struct DuoLayoutTests {
    /// The open inner screen with a flat display, and the same one rotated.
    private let open = CGSize(width: 951, height: 669)
    private let upright = CGSize(width: 669, height: 951)

    private func arrangement(
        _ size: CGSize, fold: CGRect? = nil, isCompactHeight: Bool = false, splitsBySpace: Bool = true
    ) -> DuoArrangement {
        DuoLayout.arrangement(
            for: DuoSpace(size: size, fold: fold, isCompactHeight: isCompactHeight),
            splitsBySpace: splitsBySpace
        )
    }

    private func foldAcross(_ size: CGSize, at y: CGFloat) -> CGRect {
        CGRect(x: 0, y: y - 20, width: size.width, height: 40)
    }

    private func foldDown(_ size: CGSize, at x: CGFloat) -> CGRect {
        CGRect(x: x - 20, y: 0, width: 40, height: size.height)
    }

    @Test(arguments: [
        CGSize(width: 466, height: 678),
        CGSize(width: 402, height: 874),
        CGSize(width: 440, height: 956),
    ])
    func duoNarrowScreensStaySingle(size: CGSize) {
        #expect(arrangement(size) == .single)
    }

    @Test func duoShortScreensStaySingle() {
        #expect(arrangement(CGSize(width: 956, height: 440), isCompactHeight: true) == .single)
    }

    @Test func duoOpenFlatScreenShowsTwoPanesByItsShape() {
        #expect(arrangement(open) == .sideBySide)
        #expect(arrangement(upright) == .stacked)
    }

    @Test func duoRoomyScreenStaysSingleForInstrumentsWithoutAFold() {
        #expect(arrangement(open, splitsBySpace: false) == .single)
        #expect(arrangement(upright, splitsBySpace: false) == .single)
    }

    @Test func duoFoldDecidesTheAxis() {
        #expect(arrangement(upright, fold: foldAcross(upright, at: 475)) == .stacked)
        #expect(arrangement(open, fold: foldDown(open, at: 475)) == .sideBySide)
        #expect(arrangement(open, fold: foldDown(open, at: 475), splitsBySpace: false) == .sideBySide)
    }

    @Test func duoFoldSplitsEvenACompactHeight() {
        let size = CGSize(width: 900, height: 450)
        #expect(arrangement(size, fold: foldDown(size, at: 450), isCompactHeight: true) == .sideBySide)
    }

    @Test func duoFoldNearAnEdgeIsIgnored() {
        let fold = foldAcross(upright, at: 100)
        #expect(DuoLayout.arrangement(dividedBy: fold, in: upright) == nil)
        #expect(arrangement(upright, fold: fold, splitsBySpace: false) == .single)
    }

    @Test func duoWingsStayPutWhenNothingCoversThem() {
        #expect(DuoLayout.referenceFraction(0.5, height: 900, coveredFromBottom: 300) == 0.5)
        #expect(DuoLayout.referenceFraction(0.5, height: 900, coveredFromBottom: 0) == 0.5)
        #expect(DuoLayout.referenceFraction(0.5, height: 0, coveredFromBottom: 300) == 0.5)
    }

    @Test func duoWingsRiseAboveTheWordsUpToALimit() {
        let raised = DuoLayout.referenceFraction(0.5, height: 600, coveredFromBottom: 340)
        #expect(raised == Double((600 - 340 - DuoLayout.wingClearance) / 600))
        #expect(
            DuoLayout.referenceFraction(0.5, height: 600, coveredFromBottom: 590)
                == DuoLayout.lowestReferenceFraction
        )
    }

    @Test func duoValueClearsASideBarOnlyOnTallScreens() {
        #expect(DuoLayout.trailingInset(safeArea: 84, isCompactHeight: false) == 84)
        #expect(DuoLayout.trailingInset(safeArea: 62, isCompactHeight: true) == 0)
        #expect(DuoLayout.trailingInset(safeArea: 0, isCompactHeight: false) == 0)
    }
}

/// What the open posture adds to the words and to the running record.
struct DuoPresentationTests {
    private let language: LanguageStore

    init() {
        let suite = "DuoPresentationTests.\(UUID().uuidString)"
        language = LanguageStore(defaults: UserDefaults(suiteName: suite)!, preferredLanguages: ["en"])
        language.language = .en
    }

    @Test func duoCalmSentenceSaysTheDurationBesideTheRecord() {
        var context = NowContext(snapshot: PreviewScenario.inRange.snapshot, deviceName: "AirPods Pro")
        let alone = NowPresentation(context, language: language)
        context.saysDuration = true
        let beside = NowPresentation(context, language: language)

        #expect(alone.message == "Nothing to do.")
        #expect(beside.message == "\(alone.header) in session.")
        #expect(beside.header.isEmpty)
    }

    @Test func duoDurationStaysInTheHeaderWhenTheSentenceSaysSomethingElse() {
        var context = NowContext(snapshot: PreviewScenario.alerted.snapshot, deviceName: "AirPods Pro")
        context.saysDuration = true

        #expect(!NowPresentation(context, language: language).header.isEmpty)
    }

    @Test func duoUncorrectedAlertIsPendingOnlyForAWhile() {
        let alert = TraceModel.Alert(id: UUID(), offset: 100, peakDegrees: 20, correctedAfter: nil, falseAlarm: false)
        var corrected = alert
        corrected.correctedAfter = 5

        #expect(TraceLayout.isPending(alert, duration: 100 + AlertRecord.correctionLimit))
        #expect(!TraceLayout.isPending(alert, duration: 101 + AlertRecord.correctionLimit))
        #expect(!TraceLayout.isPending(corrected, duration: 110))
    }
}
