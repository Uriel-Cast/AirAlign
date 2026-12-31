// What every settings screen shares: the ground, its bar and its rows.

import SwiftUI

extension View {
    /// The ground, white text and the bar of every settings screen.
    func settingsChrome(title: String) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColor.ground.ignoresSafeArea())
            .foregroundStyle(AppColor.onGround)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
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
