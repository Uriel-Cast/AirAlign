import SwiftUI

/// The root screen after the first run. Owns the `NavigationStack`. Placeholder.
struct NowScreen: View {
    var body: some View {
        Text(verbatim: "NowScreen")
    }
}

#Preview {
    NowScreen().appServices(.preview)
}
