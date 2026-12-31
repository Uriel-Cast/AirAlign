// The grab handle of the line: drag it, or adjust it with VoiceOver.

import SwiftUI

/// Makes the instrument's line adjustable between 8 and 20 degrees.
struct LimitAdjustment {
    /// The line in whole degrees. The instrument draws it, whatever the model says.
    var value: Binding<Int>
    /// The proposed line, felt more firmly when the drag crosses it. `nil` for none.
    var proposed: Int?
    var onDegreeStep: () -> Void
    var onProposalCrossed: () -> Void

    init(
        value: Binding<Int>,
        proposed: Int?,
        onDegreeStep: @escaping () -> Void,
        onProposalCrossed: @escaping () -> Void
    ) {
        self.value = value
        self.proposed = proposed
        self.onDegreeStep = onDegreeStep
        self.onProposalCrossed = onProposalCrossed
    }

    /// With the two haptics of the vocabulary.
    init(value: Binding<Int>, proposed: Int?, haptics: any HapticsPlayer) {
        self.init(
            value: value,
            proposed: proposed,
            onDegreeStep: { haptics.limitDegreeStep() },
            onProposalCrossed: { haptics.limitProposalCrossed() }
        )
    }

    /// Writes a new value and reports what it should feel like.
    func set(_ degrees: Int) {
        let old = value.wrappedValue
        let new = LimitDragLogic.clamp(degrees)
        guard old != new else { return }
        value.wrappedValue = new
        switch LimitDragLogic.feedback(from: old, to: new, proposed: proposed) {
        case .step: onDegreeStep()
        case .proposal: onProposalCrossed()
        case .none: break
        }
    }
}

/// The yellow capsule with two bars.
struct LimitHandleShapeView: View {
    var body: some View {
        Capsule()
            .fill(AppColor.ref)
            .frame(width: 68, height: 44)
            .overlay {
                VStack(spacing: 7) {
                    Capsule().frame(width: 27, height: 3)
                    Capsule().frame(width: 27, height: 3)
                }
                .foregroundStyle(AppColor.outline)
            }
    }
}

/// The interactive handle. The whole line is grabbable, not only the capsule.
struct LimitHandle: View {
    static let coordinateSpace = "attitudeInstrument"

    let adjustment: LimitAdjustment
    let geometry: InstrumentGeometry
    let width: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LanguageStore.self) private var language
    /// The value when the drag began; the drag is relative, so a touch never jumps.
    @State private var origin: Int?
    /// Resets also when the system cancels the drag, which skips `onEnded`.
    @GestureState private var isDragging = false

    var body: some View {
        let limit = adjustment.value.wrappedValue
        // On the water line, which sits under the drop by its radius.
        let y = geometry.y(forDegrees: Double(limit))
            + DropMetrics.radius(in: CGSize(width: width, height: geometry.height))
        ZStack(alignment: .trailing) {
            Color.clear
            LimitHandleShapeView()
                .scaleEffect(isDragging && !reduceMotion ? 1.12 : 1)
                .padding(.trailing, 18)
        }
        .frame(width: width, height: 56)
        .contentShape(.rect)
        .gesture(drag)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.string("Your line"))
        .accessibilityValue(Text(verbatim: "\(limit)°"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: adjustment.set(limit + 1)
            case .decrement: adjustment.set(limit - 1)
            @unknown default: break
            }
        }
        .offset(y: y - 28)
        .animation(reduceMotion ? nil : .snappy(duration: 0.15), value: limit)
        .onChange(of: isDragging) { _, dragging in
            if !dragging {
                origin = nil
            }
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.coordinateSpace))
            .updating($isDragging) { _, isDragging, _ in
                isDragging = true
            }
            .onChanged { drag in
                let start = origin ?? adjustment.value.wrappedValue
                origin = start
                adjustment.set(LimitDragLogic.degrees(from: start, translation: drag.translation.height, geometry: geometry))
            }
            .onEnded { _ in origin = nil }
    }
}
