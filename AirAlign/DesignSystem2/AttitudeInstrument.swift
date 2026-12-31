// The instrument: sky, ground, fixed wings, ladder and the user's line. The one visual
// object of the app (DESIGN section 2). It fills the frame it is given; full screen
// users add `.ignoresSafeArea()`. Needs `LanguageStore` in the environment.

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
                InstrumentFace(
                    model: shown, geometry: geometry, size: size,
                    trailingInset: trailingInset, topClearance: topClearance
                )
                    .animation(reduceMotion ? nil : .linear(duration: 0.12), value: motion(of: shown))
                    .animation(.easeInOut(duration: 0.25), value: shown.field)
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

    private func motion(of model: InstrumentModel) -> [Double] {
        [model.tilt, model.roll, model.countdownProgress ?? 0, model.limit ?? 0]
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

// MARK: - Drawing

private struct InstrumentFace: View {
    let model: InstrumentModel
    let geometry: InstrumentGeometry
    let size: CGSize
    let trailingInset: CGFloat
    let topClearance: CGFloat

    /// The right edge for objects that must stay visible.
    private var trailing: CGFloat { size.width - trailingInset }
    private var topInset: CGFloat {
        InstrumentLayout.ladderTopInset(height: size.height, clearance: topClearance)
    }
    private var isOff: Bool { model.field == .off }
    /// The water mark, unless it would end up under the top bar.
    private var slumpY: CGFloat? {
        guard !isOff, let slump = model.slumpMark else { return nil }
        let y = geometry.y(forDegrees: slump)
        return y >= topInset - 24 ? y : nil
    }
    private var limitY: CGFloat? {
        isOff ? nil : model.limit.map { geometry.y(forDegrees: $0) }
    }

    private var groundColor: Color {
        switch model.field {
        case .normal: AppColor.ground
        case .alert: AppColor.groundAlert
        case .off: AppColor.groundOff
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            isOff ? AppColor.skyOff : AppColor.sky
            horizon(.ground).fill(groundColor)
            // Every mark takes the color that reads on the field it falls on.
            marks(AppColor.ink).mask(horizon(.sky))
            marks(AppColor.onGround).mask(horizon(.ground))
            countdown
            slumpLine
            if model.showsLimitHandle, let limitY {
                LimitHandleShapeView()
                    .position(x: trailing - 52, y: limitY)
            }
            valueTag
            wings
            hazardBand
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    private func horizon(_ side: HorizonShape.Side) -> HorizonShape {
        HorizonShape(side: side, tilt: model.tilt, roll: model.roll, referenceFraction: model.referenceFraction)
    }

    // MARK: Ladder, line and labels

    private func marks(_ color: Color) -> some View {
        ZStack(alignment: .topLeading) {
            if model.showsLadder {
                ladder(color)
            }
            if let limitY, let limit = model.limit {
                LevelLine(y: limitY)
                    .stroke(color, style: StrokeStyle(lineWidth: 2, dash: [10, 8]))
                Text("your limit, \(Int(limit.rounded()))°")
                    .appFont(.label)
                    .lineLimit(1)
                    .frame(width: max(0, size.width - 80), height: 40, alignment: .bottomLeading)
                    .offset(x: 80, y: limitY - 48)
            }
            if let slumpY, let slump = model.slumpMark {
                Text("you drop to \(Int(slump.rounded()))°")
                    .appFont(.label)
                    .lineLimit(1)
                    .frame(width: max(0, trailing - 96), height: 40, alignment: .bottomTrailing)
                    .offset(y: slumpY - 48)
            }
        }
        .foregroundStyle(color)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    @ViewBuilder private func ladder(_ color: Color) -> some View {
        let ticks = InstrumentLayout.ladderTicks(geometry, topInset: topInset)
        Path { path in
            for tick in ticks where tick.isMajor {
                path.addRect(CGRect(x: 16, y: tick.y - 1, width: 22, height: 2))
            }
        }
        .fill(color.opacity(0.9))
        Path { path in
            for tick in ticks where !tick.isMajor {
                path.addRect(CGRect(x: 16, y: tick.y - 0.5, width: 9, height: 1))
            }
        }
        .fill(color.opacity(0.45))
        ForEach(ticks.filter(\.showsNumber)) { tick in
            Text(verbatim: "\(tick.degrees)")
                .appFont(.ladder)
                .frame(height: 24)
                .offset(x: 44, y: tick.y - 12)
        }
    }

    // MARK: Objects on top

    @ViewBuilder private var countdown: some View {
        if let limitY, let progress = model.countdownProgress, progress > 0 {
            let width = size.width * min(1, progress)
            Rectangle()
                .fill(AppColor.ref)
                .frame(width: width, height: 8)
                .padding(.vertical, 1)
                .background(AppColor.outline)
                .offset(y: limitY - 5)
        }
    }

    @ViewBuilder private var slumpLine: some View {
        if let slumpY {
            let line = LevelLine(y: slumpY, from: trailing - 150, to: trailing - 16)
            line.stroke(AppColor.outline, lineWidth: 8)
            line.stroke(AppColor.ref, lineWidth: 5)
        }
    }

    @ViewBuilder private var valueTag: some View {
        if model.showsValue, !isOff {
            let x = trailing - 50
            let edge = InstrumentLayout.edgeY(atX: x, width: size.width, tilt: model.tilt, roll: model.roll, geometry: geometry)
            Text(verbatim: "\(Int(InstrumentLayout.clampedTilt(model.tilt).rounded()))°")
                .appFont(.value)
                .monospacedDigit()
                .foregroundStyle(AppColor.tagInk)
                .padding(.horizontal, 10)
                .frame(minWidth: 68, minHeight: 38)
                .background(AppColor.tagFill, in: .capsule)
                .overlay(Capsule().stroke(AppColor.outline, lineWidth: 1.5))
                .position(x: x, y: min(size.height - 20, max(topInset + 20, edge)))
        }
    }

    private var wings: some View {
        let color = isOff ? AppColor.wingOff : AppColor.ref
        let shape = WingsShape(y: geometry.referenceY, halfSpan: min(96, size.width * 0.3))
        let round = { (width: CGFloat) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
        return ZStack {
            shape.stroke(AppColor.outline, style: round(13))
            shape.stroke(color, style: round(7))
            Circle()
                .fill(color)
                .stroke(AppColor.outline, lineWidth: 3)
                .frame(width: 14, height: 14)
                .position(x: size.width / 2, y: geometry.referenceY)
        }
    }

    @ViewBuilder private var hazardBand: some View {
        if let flag = model.flagText {
            Text(flag)
                .appFont(.value, size: 28)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .foregroundStyle(AppColor.tagInk)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(AppColor.tagFill, in: .rect(cornerRadius: 6))
                .padding(.horizontal, 36)
                .padding(.vertical, 15)
                .background {
                    ZStack {
                        AppColor.ref
                        HazardStripes().fill(AppColor.outline)
                    }
                    .clipped()
                }
                .frame(width: size.width)
                .position(x: size.width / 2, y: max(topInset + 37, geometry.referenceY - 113))
        }
    }
}

#Preview {
    AttitudeInstrument(model: InstrumentModel(tilt: 18, countdownProgress: 0.6))
        .ignoresSafeArea()
        .appServices(.preview)
}
