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

    private var face: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let isDisc = shape == .disc
            let isOff = model.field == .off
            let reference = size.height * (isDisc ? 0.6 : 0.74)
            let perDegree = size.height / 36
            let edge = reference - CGFloat(InstrumentLayout.clampedTilt(model.tilt)) * perDegree
            let ground: Color = switch model.field {
            case .normal: AppColor.ground
            case .alert: AppColor.groundAlert
            case .off: AppColor.groundOff
            }
            ZStack(alignment: .topLeading) {
                isOff ? AppColor.skyOff : AppColor.sky
                Rectangle()
                    .fill(ground)
                    .frame(height: max(0, size.height - edge))
                    .offset(y: edge)
                if !isDisc, !isOff, let limit = model.limit {
                    LevelLine(y: reference - CGFloat(limit) * perDegree)
                        .stroke(AppColor.ink, style: StrokeStyle(lineWidth: 1.5, dash: [7, 6]))
                }
                wings(size: size, y: reference, isDisc: isDisc, color: isOff ? AppColor.wingOff : AppColor.ref)
            }
            .animation(reduceMotion ? nil : .linear(duration: 0.12), value: model.tilt)
        }
    }

    @ViewBuilder private func wings(size: CGSize, y: CGFloat, isDisc: Bool, color: Color) -> some View {
        // Unit of the mockups: a 28 point disc, or a 96 point tall card.
        let unit = isDisc ? size.height / 28 : size.height / 96
        let outer = isDisc ? 7 * unit : 40 * unit
        let inner = isDisc ? 2 * unit : 14 * unit
        let center = size.width / 2
        Path { path in
            for side: CGFloat in [-1, 1] {
                path.move(to: CGPoint(x: center + side * outer, y: y))
                path.addLine(to: CGPoint(x: center + side * inner, y: y))
            }
        }
        .stroke(color, style: StrokeStyle(lineWidth: (isDisc ? 2.5 : 5) * unit, lineCap: .round))
        if !isDisc {
            Circle()
                .fill(color)
                .frame(width: 8 * unit, height: 8 * unit)
                .position(x: center, y: y)
        }
    }
}
