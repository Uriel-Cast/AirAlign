import SwiftUI

extension View {
    /// Keeps a column of text and controls from stretching across a wide screen.
    func duoReadableColumn() -> some View {
        modifier(DuoReadableColumn())
    }
}

private struct DuoReadableColumn: ViewModifier {
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: isCapped ? DuoLayout.readableWidth : .infinity)
            .frame(maxWidth: .infinity)
    }

    private var isCapped: Bool {
        if #available(iOS 27.1, *) { verticalSizeClass != .compact } else { false }
    }
}
