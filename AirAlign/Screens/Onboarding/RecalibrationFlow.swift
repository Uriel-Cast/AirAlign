import SwiftUI

/// O3 to O5, presented modally. Calls `onFinish` when saved or cancelled. Placeholder.
struct RecalibrationFlow: View {
    let onFinish: () -> Void

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        Text(verbatim: "RecalibrationFlow")
    }
}

#Preview {
    RecalibrationFlow(onFinish: {}).appServices(.preview)
}
