// A physical rocker switch. For assistive technologies it is a plain `Toggle`.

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
    let identifier: String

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
                SettingsRockerFace(isOn: isOn)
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
                SettingsRockerFace(isOn: isOn)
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

/// Top half pressed in and lit when on ("I"), bottom half pressed in when off ("O").
private struct SettingsRockerFace: View {
    let isOn: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let raised = AppColor.fixed(0x35506B)
    private static let pressedOff = AppColor.fixed(0x8296A9)

    var body: some View {
        VStack(spacing: 0) {
            half(
                shape: UnevenRoundedRectangle(
                    topLeadingRadius: 17, bottomLeadingRadius: 6, bottomTrailingRadius: 6, topTrailingRadius: 17
                ),
                color: isOn ? AppColor.ref : Self.raised,
                isPressedIn: isOn
            ) {
                Capsule()
                    .fill(isOn ? AppColor.outline : AppColor.onGround)
                    .frame(width: 8, height: 28)
            }
            half(
                shape: UnevenRoundedRectangle(
                    topLeadingRadius: 6, bottomLeadingRadius: 17, bottomTrailingRadius: 17, topTrailingRadius: 6
                ),
                color: isOn ? Self.raised : Self.pressedOff,
                isPressedIn: !isOn
            ) {
                Circle()
                    .strokeBorder(isOn ? AppColor.onGround : AppColor.outline, lineWidth: 5)
                    .frame(width: 26, height: 26)
            }
        }
        .padding(6)
        .frame(width: 92, height: 128)
        .background(AppColor.groundDeep, in: .rect(cornerRadius: 22))
        .contentShape(.rect(cornerRadius: 22))
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: isOn)
    }

    private func half(
        shape: UnevenRoundedRectangle,
        color: Color,
        isPressedIn: Bool,
        @ViewBuilder mark: () -> some View
    ) -> some View {
        let shadow: ShadowStyle = isPressedIn
            ? .inner(color: .black.opacity(0.35), radius: 5, y: 6)
            : .inner(color: .black.opacity(0.3), radius: 0, y: -4)
        return shape
            .fill(color.shadow(shadow))
            .overlay(content: mark)
    }
}
