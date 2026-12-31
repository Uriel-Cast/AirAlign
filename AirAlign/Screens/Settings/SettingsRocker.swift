// A little drop that fills and wakes when on. For assistive technologies it is a plain `Toggle`.

import SwiftUI

extension AppServices {
    /// Flips one of the on and off settings with its own touch. The "off" thud plays
    /// before the change, so that turning vibration off is still felt.
    func flipSetting(_ path: WritableKeyPath<AppSettings, Bool>, to isOn: Bool) {
        guard settings[keyPath: path] != isOn else { return }
        if !isOn { haptics.rockerOff() }
        updateSettings { $0[keyPath: path] = isOn }
        if isOn { haptics.rockerOn() }
    }
}

struct SettingsRocker: View {
    nonisolated enum Layout {
        /// Name under the switch, three across the panel.
        case column
        /// Name at the leading edge, for large text and single switches.
        case row
    }

    let title: Text
    @Binding var isOn: Bool
    var layout: Layout = .column
    var kind: SettingsRockerKind = .quiet
    let identifier: String
    /// Where it sits in a row, so that they greet one after another.
    var order = 0

    var body: some View {
        // The name is part of the target, so the whole column or row flips the switch.
        Button {
            isOn.toggle()
        } label: {
            label.contentShape(.rect)
        }
        .buttonStyle(SettingsPressStyle())
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) { title }
                .accessibilityIdentifier(identifier)
        }
    }

    @ViewBuilder private var label: some View {
        switch layout {
        case .column:
            VStack(spacing: 8) {
                SettingsRockerFace(isOn: isOn, kind: kind, order: order)
                title
                    .appFont(.label)
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(minWidth: 92)
        case .row:
            HStack(spacing: 16) {
                title
                    .appFont(.button)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                SettingsRockerFace(isOn: isOn, kind: kind, order: order)
            }
        }
    }
}

/// A small give under the finger.
struct SettingsPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(.snappy(duration: 0.12), value: configuration.isPressed)
    }
}
