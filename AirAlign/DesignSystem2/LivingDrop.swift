// The drop on screen: liquid that follows your head, has a face, drips while you
// stay down, spills when you stay too long and gathers when you come back.

import SwiftUI

nonisolated enum DropMood: Sendable, Equatable {
    case asleep
    case content
    case worried
    case spilled

    init(_ model: InstrumentModel) {
        self = switch InstrumentLayout.status(of: model) {
        case .off: .asleep
        // Lifting the head starts gathering the puddle at once, before the alert clears.
        case .alert: model.limit.map { model.tilt < $0 } == true ? .worried : .spilled
        case .outOfRange: .worried
        case .inRange: .content
        }
    }
}

nonisolated enum DropMetrics {
    static func radius(in size: CGSize) -> CGFloat {
        max(24, min(104, size.width * 0.26, size.height * 0.15))
    }

    /// How far the drop has sagged towards the line, 0...1.
    static func heaviness(tilt: Double, limit: Double?) -> Double {
        min(1, max(0, InstrumentLayout.clampedTilt(tilt) / max(limit ?? 18, 1)))
    }
}

/// Fills the frame it is given. `limitY` and the drop share `geometry`.
struct LivingDrop: View {
    let model: InstrumentModel
    let geometry: InstrumentGeometry
    let size: CGSize
    let trailingInset: CGFloat
    /// A finger can play with the drop, unless it is dragging the line.
    var isPlayful: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage = DropStage()
    @State private var touches = 0
    @State private var releases = 0
    @State private var isFeelingPhone = false

    var body: some View {
        // Sixty frames are enough for water, and spare the battery over a long session.
        TimelineView(.animation(minimumInterval: reduceMotion ? 0.25 : 1.0 / 60)) { timeline in
            Canvas { context, canvas in
                stage.draw(
                    &context, size: canvas, scene: scene, at: timeline.date, isStill: reduceMotion
                )
            }
        }
        .overlay(alignment: .topLeading) { labels }
        .contentShape(.rect)
        .gesture(play, isEnabled: isPlayful && model.field != .off)
        .onAppear {
            guard !reduceMotion, !isFeelingPhone else { return }
            isFeelingPhone = true
            PhoneSlosh.shared.start()
        }
        .onDisappear {
            guard isFeelingPhone else { return }
            isFeelingPhone = false
            PhoneSlosh.shared.stop()
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.8), trigger: touches)
        // Letting go of a stretched drop snaps back.
        .sensoryFeedback(.impact(weight: .medium), trigger: releases)
        .sensoryFeedback(.success, trigger: model.field == .alert) { wasAlert, isAlert in
            wasAlert && !isAlert
        }
    }

    private var scene: DropScene {
        DropScene(model: model, geometry: geometry, size: size, trailingInset: trailingInset)
    }

    private var play: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { drag in
                let center = stage.drop.middle
                guard stage.touch != nil || hypot(drag.startLocation.x - center.x, drag.startLocation.y - center.y)
                        < DropMetrics.radius(in: size) * 1.8 else { return }
                if stage.touch == nil {
                    stage.drop.poke(
                        from: atan2(drag.location.y - center.y, drag.location.x - center.x),
                        strength: 3.5, radius: DropMetrics.radius(in: size)
                    )
                    touches += 1
                }
                stage.touch = drag.location
            }
            .onEnded { _ in
                if stage.drop.stretch > 0.35 { releases += 1 }
                stage.touch = nil
            }
    }

    @ViewBuilder private var labels: some View {
        let scene = scene
        ZStack(alignment: .topLeading) {
            if let limitY = scene.limitY, let limit = model.limit {
                Text("your limit, \(Int(limit.rounded()))°")
                    .appFont(.label)
                    .lineLimit(1)
                    .frame(width: max(0, size.width - 24), height: 30, alignment: .topLeading)
                    .offset(x: 24, y: limitY + 8)
            }
            if let slumpY = scene.slumpY, let slump = model.slumpMark {
                Text("you drop to \(Int(slump.rounded()))°")
                    .appFont(.caption)
                    .lineLimit(1)
                    .frame(width: max(0, size.width - trailingInset - 24), height: 24, alignment: .trailing)
                    .offset(y: slumpY - 12)
            }
            if model.showsValue, model.field != .off {
                Text(verbatim: "\(Int(InstrumentLayout.clampedTilt(model.tilt).rounded()))°")
                    .appFont(.value)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .frame(width: 70, height: 36, alignment: .trailing)
                    .offset(
                        x: size.width - trailingInset - 94,
                        y: scene.mood == .spilled ? scene.input.floor - scene.radius : scene.dropY - 18
                    )
            }
            if let flag = model.flagText {
                Text(verbatim: flag)
                    .appFont(.label)
                    .lineLimit(1)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(AppColor.paper, in: .capsule)
                    .position(
                        x: (size.width - trailingInset) / 2,
                        y: geometry.referenceY + DropMetrics.radius(in: size) + 36
                    )
            }
        }
        .foregroundStyle(model.field == .alert ? AppColor.onAlert : AppColor.ink)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}

/// Where everything goes for one model.
struct DropScene {
    let model: InstrumentModel
    let geometry: InstrumentGeometry
    let size: CGSize
    let trailingInset: CGFloat

    var radius: CGFloat { DropMetrics.radius(in: size) }
    var mood: DropMood { DropMood(model) }

    /// Counting down to the alert. Once it has sounded nothing more drips, so the
    /// drop gathering itself leaves no puddle behind.
    var isLosingWater: Bool {
        mood == .worried && model.field != .alert && model.countdownProgress != nil
    }

    var dropY: CGFloat {
        geometry.y(forDegrees: model.field == .off ? 0 : InstrumentLayout.clampedTilt(model.tilt))
    }

    /// The water line: the drop touches it when the head reaches the limit.
    var limitY: CGFloat? {
        guard model.field != .off, let limit = model.limit else { return nil }
        return geometry.y(forDegrees: limit) + radius
    }

    var slumpY: CGFloat? {
        guard model.field != .off, let slump = model.slumpMark else { return nil }
        return geometry.y(forDegrees: slump) + radius
    }

    var input: LiquidDrop.Input {
        let lean = InstrumentLayout.clampedRoll(model.roll) / 60
        let width = size.width - trailingInset
        return LiquidDrop.Input(
            target: CGPoint(x: width / 2 + lean * width * 0.35, y: dropY),
            radius: radius,
            heaviness: mood == .asleep ? 0.35 : DropMetrics.heaviness(tilt: model.tilt, limit: model.limit),
            isSpilled: mood == .spilled,
            floor: (limitY ?? dropY + radius) - radius * 0.3
        )
    }

    var liquid: Color {
        // The alert color stays until the alert clears, or the drop would vanish into the field.
        if model.field == .alert { return AppColor.dropAlert }
        return switch mood {
        case .asleep: AppColor.dropAsleep
        case .spilled: AppColor.dropAlert
        case .content, .worried:
            AppColor.dropCalm.mix(with: AppColor.dropHeavy, by: max(0, input.heaviness - 0.55) / 0.45)
        }
    }
}
