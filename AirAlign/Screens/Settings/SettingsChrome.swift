// What every settings screen shares: the ground, its bar and its rows.

import SwiftUI

extension View {
    /// The calm field, its ink and the bar of every settings screen.
    func settingsChrome(title: String) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColor.ground.ignoresSafeArea())
            .foregroundStyle(AppColor.onGround)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }

    /// The white block that sets one entry of the panel apart from the next.
    func settingsCard() -> some View {
        padding(.horizontal, 18)
            .frame(minHeight: 60)
            .background(AppColor.tagFill, in: .rect(cornerRadius: 18))
            .contentShape(.rect(cornerRadius: 18))
    }
}

/// A line of the panel that leads somewhere.
struct SettingsRow: View {
    let title: Text
    var value: String?

    var body: some View {
        HStack(spacing: 8) {
            title
                .appFont(.button)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let value {
                Text(verbatim: value)
                    .appFont(.button)
                    .monospacedDigit()
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .accessibilityHidden(true)
        }
        .frame(minHeight: 52)
        .contentShape(.rect)
    }
}
