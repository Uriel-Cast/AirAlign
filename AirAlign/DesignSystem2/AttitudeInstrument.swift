// The one visual object of the app: a drop that lives with the user's head and the
// line it must not cross. It fills the frame it is given; full screen users add
// `.ignoresSafeArea()`. Needs `LanguageStore` in the environment.

import SwiftUI

struct AttitudeInstrument: View {
    let model: InstrumentModel
    /// Non-nil turns the line into a draggable, adjustable control (O5, F6).
    var limitAdjustment: LimitAdjustment?
    /// Post a VoiceOver announcement when the state changes (never per degree).
    var announcesStateChanges: Bool
    /// Width on the right that the value capsule, the handle and the water mark keep
    /// clear, for side bars such as the closed iPhone Duo's (about 72).
    var trailingInset: CGFloat
    /// Height at the top covered by bars, which the ladder keeps out of.
    var topClearance: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LanguageStore.self) private var language
    @State private var latest: LatestModel
    /// Values held for one second under Reduce Motion.
    @State private var stepped: SteppedValues?

    init(
        model: InstrumentModel,
        limitAdjustment: LimitAdjustment? = nil,
        announcesStateChanges: Bool = true,
        trailingInset: CGFloat = 0,
        topClearance: CGFloat = 0
    ) {
        self.model = model
        self.limitAdjustment = limitAdjustment
        self.announcesStateChanges = announcesStateChanges
        self.trailingInset = trailingInset
        self.topClearance = topClearance
        _latest = State(initialValue: LatestModel(model))
    }

    var body: some View {
        let shown = displayedModel
        GeometryReader { proxy in
            let size = proxy.size
            let geometry = InstrumentGeometry(height: size.height, referenceFraction: shown.referenceFraction)
            ZStack(alignment: .topLeading) {
                LivingDrop(
                    model: shown, geometry: geometry, size: size,
                    trailingInset: trailingInset, isPlayful: limitAdjustment == nil
                )
                    .background(shown.field.surface.background)
                    .animation(.easeInOut(duration: 0.35), value: shown.field)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(language.string("Head angle"))
                    .accessibilityValue(spokenValue(of: shown))
                    .accessibilityAddTraits(.updatesFrequently)

                if let limitAdjustment, shown.field != .off {
                    LimitHandle(adjustment: limitAdjustment, geometry: geometry, width: size.width - trailingInset)
                }
            }
            .frame(width: size.width, height: size.height)
            .coordinateSpace(.named(LimitHandle.coordinateSpace))
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onChange(of: model) { _, new in latest.model = new }
        .onChange(of: discreteState) { stepped = SteppedValues(model) }
        .onChange(of: status) { announce() }
        .task(id: reduceMotion) {
            guard reduceMotion else {
                stepped = nil
                return
            }
            while !Task.isCancelled {
                stepped = SteppedValues(latest.model)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    // MARK: Reduce Motion

    private var displayedModel: InstrumentModel {
        var shown = model
        if let limitAdjustment {
            shown.limit = Double(limitAdjustment.value.wrappedValue)
            shown.showsLimitHandle = false
        }
        if reduceMotion {
            shown.roll = 0
            if let stepped {
                shown.tilt = stepped.tilt
                shown.countdownProgress = stepped.countdownProgress
            }
        }
        return shown
    }

    /// What changes at once even under Reduce Motion.
    private var discreteState: [String] {
        ["\(model.field)", model.flagText ?? "", "\(model.showsValue)", "\(model.countdownProgress == nil)"]
    }

    // MARK: Accessibility

    private var status: InstrumentStatus {
        InstrumentLayout.status(of: model)
    }

    private func announce() {
        guard announcesStateChanges, limitAdjustment == nil,
              model.showsValue || model.field == .off else { return }
        let message = switch status {
        case .inRange: language.string("In your range")
        case .outOfRange: language.string("Looking down")
        case .alert: language.string("Lift your gaze")
        case .off: model.flagText ?? language.string("No signal")
        }
        AccessibilityNotification.Announcement(message).post()
    }

    private func spokenValue(of model: InstrumentModel) -> String {
        InstrumentSpeech.value(of: model, language: language)
    }
}

/// The words for an instrument, shared with the small one.
enum InstrumentSpeech {
    static func value(of model: InstrumentModel, language: LanguageStore) -> String {
        if model.field == .off {
            return model.flagText ?? language.string("No signal")
        }
        var parts: [String] = []
        if model.showsValue {
            let degrees = Int(InstrumentLayout.clampedTilt(model.tilt).rounded())
            if degrees > 0 {
                parts.append(language.string("Head \(degrees)° down"))
            } else if degrees < 0 {
                parts.append(language.string("Head \(-degrees)° up"))
            } else {
                parts.append(language.string("Head level"))
            }
            if model.limit != nil {
                let out = InstrumentLayout.status(of: model) != .inRange
                parts.append(out ? language.string("outside your range") : language.string("in your range"))
            }
        } else {
            if let limit = model.limit {
                parts.append(language.string("your limit, \(Int(limit.rounded()))°"))
            }
            if let slump = model.slumpMark {
                parts.append(language.string("you drop to \(Int(slump.rounded()))°"))
            }
        }
        return parts.joined(separator: ", ")
    }
}

private struct SteppedValues: Equatable {
    var tilt: Double
    var countdownProgress: Double?

    init(_ model: InstrumentModel) {
        tilt = model.tilt
        countdownProgress = model.countdownProgress
    }
}

/// A reference, so the one-second loop reads the newest model.
private final class LatestModel {
    var model: InstrumentModel

    init(_ model: InstrumentModel) {
        self.model = model
    }
}
