import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import AirAlign

struct DesignInstrumentLayoutTests {
    private let phone = InstrumentGeometry(height: 874)

    @Test(arguments: [(-40.0, -15.0), (12, 12), (90, 40), (.nan, 0)])
    func tiltIsClamped(input: Double, expected: Double) {
        #expect(InstrumentLayout.clampedTilt(input) == expected)
    }

    @Test func aDroppedHeadTakesTheDropDown() {
        #expect(phone.y(forDegrees: 10) > phone.referenceY)
        #expect(phone.degrees(forY: phone.y(forDegrees: 7)) == 7)
        #expect(InstrumentGeometry(height: 367).pointsPerDegree < phone.pointsPerDegree)
    }

    @Test func statusFollowsFieldLimitAndCountdown() {
        #expect(InstrumentLayout.status(of: InstrumentModel(tilt: 3)) == .inRange)
        #expect(InstrumentLayout.status(of: InstrumentModel(tilt: 13)) == .outOfRange)
        // Inside the hysteresis the countdown says it is still out.
        #expect(InstrumentLayout.status(of: InstrumentModel(tilt: 10, countdownProgress: 0.4)) == .outOfRange)
        #expect(InstrumentLayout.status(of: InstrumentModel(tilt: 19, field: .alert)) == .alert)
        #expect(InstrumentLayout.status(of: InstrumentModel(field: .off)) == .off)
    }

    @Test func dragSnapsToAllowedDegrees() {
        #expect(LimitDragLogic.degrees(forY: phone.y(forDegrees: 14.4), geometry: phone) == 14)
        #expect(LimitDragLogic.degrees(from: 12, translation: 18, geometry: phone) == 15)
        #expect(LimitDragLogic.degrees(from: 12, translation: -500, geometry: phone) == 8)
        #expect(LimitDragLogic.degrees(from: 12, translation: 500, geometry: phone) == 20)
    }

    @Test(arguments: [
        (10, 11, LimitFeedback.step),
        (11, 12, .proposal),
        (13, 12, .proposal),
        (10, 15, .proposal),
        (12, 13, .step),
        (12, 12, .none),
    ])
    func dragFeedback(old: Int, new: Int, expected: LimitFeedback) {
        #expect(LimitDragLogic.feedback(from: old, to: new, proposed: 12) == expected)
    }

    @Test @MainActor func adjustmentWritesAndCallsBackOncePerChange() {
        final class Box {
            var value = 10
            var steps = 0
            var crossings = 0
        }
        let box = Box()
        let adjustment = LimitAdjustment(
            value: .init(get: { box.value }, set: { box.value = $0 }),
            proposed: 12,
            onDegreeStep: { box.steps += 1 },
            onProposalCrossed: { box.crossings += 1 }
        )

        for degrees in [11, 11, 12, 13, 30, 25] {
            adjustment.set(degrees)
        }

        #expect(box.value == 20)
        #expect(box.steps == 3)
        #expect(box.crossings == 1)
    }

    @Test @MainActor func spokenValueNamesAngleAndZone() {
        let defaults = UserDefaults(suiteName: "DesignInstrumentLayoutTests.\(UUID().uuidString)")!
        let language = LanguageStore(defaults: defaults, preferredLanguages: ["en"])
        language.language = .en

        func value(_ model: InstrumentModel) -> String {
            InstrumentSpeech.value(of: model, language: language)
        }

        #expect(value(InstrumentModel(tilt: 3.2)) == "Head 3° down, in your range")
        #expect(value(InstrumentModel(tilt: 19)) == "Head 19° down, outside your range")
        #expect(value(InstrumentModel(tilt: -4, limit: nil)) == "Head 4° up")
        #expect(value(InstrumentModel(limit: 12, showsValue: false, slumpMark: 22)) == "your limit, 12°, you drop to 22°")
        #expect(value(InstrumentModel(field: .off, flagText: "Permission needed")) == "Permission needed")
    }

    @Test func colorsKeepTextLegibleInBothModes() {
        let texts: [(Color, Color)] = [
            (AppColor.onGround, AppColor.ground),
            (AppColor.onAlert, AppColor.groundAlert),
            (AppColor.onGround, AppColor.groundOff),
            (AppColor.ink, AppColor.sky),
            (AppColor.ink, AppColor.skyOff),
            (AppColor.ink, AppColor.band),
            (AppColor.inkSecondary, AppColor.paper),
        ]
        for style in [UIUserInterfaceStyle.light, .dark] {
            for (text, background) in texts {
                #expect(contrast(text, background, style) >= 4.5)
            }
        }
    }

    private func contrast(_ first: Color, _ second: Color, _ style: UIUserInterfaceStyle) -> Double {
        func luminance(_ color: Color) -> Double {
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
            UIColor(color)
                .resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
                .getRed(&red, green: &green, blue: &blue, alpha: nil)
            func linear(_ value: CGFloat) -> Double {
                value <= 0.04045 ? Double(value) / 12.92 : pow((Double(value) + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }
        let a = luminance(first), b = luminance(second)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
