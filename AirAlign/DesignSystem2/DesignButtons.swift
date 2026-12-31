// Buttons shared by the screens: native glass styles, capsule, 56 points.

import SwiftUI

/// What a control sits on. It decides the colors of buttons and text.
nonisolated enum AppSurface: Sendable, Equatable {
    case ground
    case alert
    case off
    case paper

    /// The color behind.
    var background: Color {
        switch self {
        case .ground: AppColor.ground
        case .alert: AppColor.groundAlert
        case .off: AppColor.groundOff
        case .paper: AppColor.paper
        }
    }

    /// Text set directly on the surface.
    var foreground: Color {
        self == .paper ? AppColor.ink : AppColor.onGround
    }

    /// Fill of the main button.
    var primaryFill: Color {
        self == .paper ? AppColor.fixed(0x17324D) : AppColor.fixed(0xFFFFFF)
    }

    /// Label of the main button: the field color on white, white on paper's blue.
    var primaryLabel: Color {
        switch self {
        case .ground: AppColor.fixed(0x17324D)
        case .alert: AppColor.fixed(0xB93D0B)
        case .off: AppColor.fixed(0x4C4C47)
        case .paper: AppColor.fixed(0xFFFFFF)
        }
    }
}

extension InstrumentFieldState {
    /// The surface under the bottom block of an instrument in this state.
    var surface: AppSurface {
        switch self {
        case .normal: .ground
        case .alert: .alert
        case .off: .off
        }
    }
}

nonisolated enum AppButtonKind: Sendable, Equatable {
    /// Solid glass, the main action.
    case primary
    /// Clear glass.
    case secondary
    /// Text only, 44 points.
    case plain
}

/// The label of an app button. Use it with `appButtonStyle` for a `Menu` or a
/// `NavigationLink`; otherwise use `AppButton`.
struct AppButtonLabel: View {
    let text: Text

    init(_ title: LocalizedStringKey) {
        text = Text(title)
    }

    init(text: Text) {
        self.text = text
    }

    var body: some View {
        text
            .appFont(.button)
            .multilineTextAlignment(.center)
            // With the extra large control padding this makes a 56 point button.
            .frame(maxWidth: .infinity, minHeight: 26)
    }
}

extension View {
    /// Styles a `Button`, `Menu` or `NavigationLink` whose label is an `AppButtonLabel`.
    func appButtonStyle(_ kind: AppButtonKind, on surface: AppSurface = .ground) -> some View {
        modifier(AppButtonStyleModifier(kind: kind, surface: surface))
    }
}

private struct AppButtonStyleModifier: ViewModifier {
    let kind: AppButtonKind
    let surface: AppSurface

    func body(content: Content) -> some View {
        switch kind {
        case .primary:
            content
                .foregroundStyle(surface.primaryLabel)
                .buttonStyle(.glassProminent)
                .tint(surface.primaryFill)
                .buttonBorderShape(.capsule)
                .controlSize(.extraLarge)
                .buttonSizing(.flexible)
        case .secondary:
            content
                .foregroundStyle(surface.foreground)
                .tint(surface.foreground)
                // Darkened clear glass: the only tried variant that keeps white labels
                // above 4.5:1 on all three grounds, in light and dark.
                .buttonStyle(.glass(surface == .paper ? .regular : .clear.tint(.black.opacity(0.2))))
                .buttonBorderShape(.capsule)
                .controlSize(.extraLarge)
                .buttonSizing(.flexible)
                .environment(\.colorScheme, surface == .paper ? .light : .dark)
        case .plain:
            content
                .foregroundStyle(surface == .paper ? AppColor.dynamic(light: 0x17324D, dark: 0x9FBFD6) : surface.foreground)
                .frame(minHeight: 44)
                .contentShape(.rect)
                .buttonStyle(.borderless)
        }
    }
}

/// A button of the bottom block.
struct AppButton: View {
    private let label: AppButtonLabel
    private let kind: AppButtonKind
    private let surface: AppSurface
    private let action: () -> Void

    init(
        _ title: LocalizedStringKey,
        kind: AppButtonKind = .primary,
        on surface: AppSurface = .ground,
        action: @escaping () -> Void
    ) {
        self.init(label: AppButtonLabel(title), kind: kind, on: surface, action: action)
    }

    init(
        text: Text,
        kind: AppButtonKind = .primary,
        on surface: AppSurface = .ground,
        action: @escaping () -> Void
    ) {
        self.init(label: AppButtonLabel(text: text), kind: kind, on: surface, action: action)
    }

    private init(label: AppButtonLabel, kind: AppButtonKind, on surface: AppSurface, action: @escaping () -> Void) {
        self.label = label
        self.kind = kind
        self.surface = surface
        self.action = action
    }

    var body: some View {
        Button(action: action) { label }
            .appButtonStyle(kind, on: surface)
    }
}

/// A 48 point round glass button, for places without a toolbar. Inside `.toolbar`
/// use a plain `Button`: the system already gives it glass.
struct RoundTopButton: View {
    let systemImage: String
    /// Read by VoiceOver.
    let label: Text
    let action: () -> Void

    init(systemImage: String, label: Text, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.label = label
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 19, weight: .semibold))
                .frame(width: 48, height: 48)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(label)
    }
}
