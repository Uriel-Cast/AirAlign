// Reports each finger the moment it lands, with the time of the touch itself.

import SwiftUI
import UIKit

/// A round target. Buttons and tap gestures report on release, which feels late
/// when striking a rhythm.
struct SettingsStrikeSurface: UIViewRepresentable {
    /// Seconds of the system uptime clock.
    let onStrike: (TimeInterval) -> Void

    func makeUIView(context: Context) -> StrikeView {
        let view = StrikeView()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = .clear
        view.onStrike = onStrike
        return view
    }

    func updateUIView(_ view: StrikeView, context: Context) {
        view.onStrike = onStrike
    }

    final class StrikeView: UIView {
        var onStrike: ((TimeInterval) -> Void)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
                onStrike?(touch.timestamp)
            }
        }

        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            let radius = min(bounds.width, bounds.height) / 2
            return hypot(point.x - bounds.midX, point.y - bounds.midY) <= radius
        }
    }
}
