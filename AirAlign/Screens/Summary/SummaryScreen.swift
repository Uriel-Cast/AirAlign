import SwiftUI

/// One session. With `onDone` it was just finished and is presented full screen;
/// without it, it is a detail pushed from the record. The presenter provides the
/// `NavigationStack`. Placeholder.
struct SummaryScreen: View {
    let sessionID: UUID
    let onDone: (() -> Void)?

    init(sessionID: UUID, onDone: (() -> Void)? = nil) {
        self.sessionID = sessionID
        self.onDone = onDone
    }

    var body: some View {
        Text(verbatim: "SummaryScreen")
    }
}

#Preview {
    SummaryScreen(sessionID: PreviewData.summarySessionID).appServices(.preview)
}
