// F3: when it happens, and the sessions behind it.

import SwiftUI

/// A session of the list. A value, because its row can move to another pane, or leave,
/// when the phone folds.
struct RecordRoute: Hashable {
    let sessionID: UUID
}

/// Week grid and session list. Pushed inside a `NavigationStack`.
struct RecordScreen: View {
    @Environment(AppServices.self) private var services
    @Environment(LanguageStore.self) private var language
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var model = RecordModel()

    var body: some View {
        DuoSplit(isEnabled: model.pattern != nil && !model.sessions.isEmpty) {
            list {
                header
                week()
                rows
            }
        } primary: { arrangement in
            list {
                header
                // Above the fold there is half the height: the week has to fit it.
                week(compact: arrangement == .stacked)
            }
        } secondary: { _ in
            list { rows }
        }
        .background(AppColor.paper.ignoresSafeArea())
        .foregroundStyle(AppColor.ink)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: RecordRoute.self) { route in
            SummaryScreen(sessionID: route.sessionID)
        }
        // Also runs on coming back from a session.
        .task {
            await model.load(from: services.store)
        }
    }

    private func list(@ViewBuilder content: () -> some View) -> some View {
        List(content: content)
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
    }

    @ViewBuilder private var header: some View {
        if model.hasFailed {
            Text("I could not read your record.")
                .appFont(.sentence)
                .recordRow()
        }
        if model.isLoaded, let pattern = model.pattern {
            headline(pattern)
                .recordRow()
        }
    }

    @ViewBuilder private func week(compact: Bool = false) -> some View {
        if model.isLoaded, model.pattern != nil, !model.sessions.isEmpty, let grid = model.grid {
            VStack(alignment: .leading, spacing: compact ? 8 : 14) {
                RecordWeekGrid(grid: grid, cellHeight: compact ? 22 : 34)
                RecordLegend()
            }
            .padding(.vertical, compact ? 0 : 14)
            .recordRow()
        }
    }

    @ViewBuilder private var rows: some View {
        if model.isLoaded, model.pattern != nil, model.grid != nil {
            ForEach(Array(model.sessions.enumerated()), id: \.element.id) { index, session in
                row(session, index: index)
            }
        }
    }

    private func headline(_ pattern: PatternFinding) -> some View {
        let headline = RecordText.headline(
            pattern: pattern, hasSessions: !model.sessions.isEmpty, language: language
        )
        return VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: headline.title)
                .appFont(.title)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("record.headline")
            if let message = headline.message {
                Text(verbatim: message)
                    .appFont(.sentence)
                    .foregroundStyle(AppColor.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("record.message")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ session: SessionSummary, index: Int) -> some View {
        NavigationLink(value: RecordRoute(sessionID: session.id)) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                Text(verbatim: RecordText.sessionTitle(start: session.start, now: .now, language: language))
                    .appFont(.button)
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: RecordText.sessionValue(session, language: language))
                    .appFont(.button)
                    .fontWeight(.medium)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.inkSecondary)
                    .accessibilityLabel(RecordText.spokenSessionValue(session, language: language))
            }
            .frame(minHeight: 40)
        }
        .listRowBackground(AppColor.paper)
        .listRowInsets(.horizontal, AppMetrics.margin)
        .accessibilityIdentifier("record.session.\(index)")
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                Task { await model.delete(session.id, from: services.store) }
            } label: {
                Label {
                    Text(verbatim: language.string("Delete"))
                } icon: {
                    Image(systemName: "trash")
                }
            }
            .accessibilityIdentifier("record.delete")
        }
    }
}

private extension View {
    /// A part of the page that is not a session: no line, no highlight.
    func recordRow() -> some View {
        listRowSeparator(.hidden)
            .listRowBackground(AppColor.paper)
            .listRowInsets(.horizontal, AppMetrics.margin)
    }
}

#Preview {
    NavigationStack { RecordScreen() }.appServices(.preview)
}
