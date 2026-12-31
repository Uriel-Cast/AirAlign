// The instrument cut down for compact places: sky and ground, no ladder, no labels.

import SwiftUI

nonisolated enum MiniInstrumentShape: Sendable, Equatable {
    case disc
    case rounded(cornerRadius: CGFloat = 18)
}

/// Fills the frame it is given (a disc is squared). Needs `LanguageStore`.
struct MiniInstrument: View {
    let model: InstrumentModel
    var shape: MiniInstrumentShape = .rounded()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LanguageStore.self) private var language

    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(language.string("Head angle"))
            .accessibilityValue(InstrumentSpeech.value(of: model, language: language))
    }

    @ViewBuilder private var content: some View {
        switch shape {
        case .disc:
            face.aspectRatio(1, contentMode: .fit).clipShape(.circle)
        case .rounded(let radius):
            face.clipShape(.rect(cornerRadius: radius))
        }
    }

    /// A still drop over its line: enough to read where the head is.
    private var face: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let radius = min(size.width, size.height) * (shape == .disc ? 0.3 : 0.2)
            let level = size.height * (shape == .disc ? 0.45 : 0.36)
            let perDegree = size.height / 70
            let limit = model.field == .off ? nil : model.limit
            let y = level + CGFloat(InstrumentLayout.clampedTilt(model.tilt)) * perDegree
            var drop = LiquidDrop()
            let input = LiquidDrop.Input(
                target: CGPoint(x: size.width / 2, y: y),
                radius: radius,
                heaviness: DropMetrics.heaviness(tilt: model.tilt, limit: model.limit),
                isSpilled: model.field == .alert,
                floor: level + CGFloat(model.limit ?? 12) * perDegree + radius * 0.7
            )
            drop.settle(input)
            let color: Color = switch model.field {
            case .normal: AppColor.dropCalm
            case .alert: AppColor.dropAlert
            case .off: AppColor.dropAsleep
            }
            return ZStack(alignment: .topLeading) {
                model.field.surface.background
                if shape != .disc, let limit {
                    Path { path in
                        let line = level + CGFloat(limit) * perDegree + radius
                        path.move(to: CGPoint(x: 0, y: line))
                        path.addLine(to: CGPoint(x: size.width, y: line))
                    }
                    .stroke(
                        model.field.surface.foreground.opacity(0.45),
                        style: StrokeStyle(lineWidth: 1.5, dash: [2, 6])
                    )
                }
                DropStage.smooth(drop.outline(input)).fill(color)
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.3), value: model.tilt)
        }
    }
}
