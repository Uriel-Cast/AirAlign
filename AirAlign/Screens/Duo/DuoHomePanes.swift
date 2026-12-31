// U2 and U3: what the home screen shows beside or under the instrument.

import SwiftUI

/// U3, the pane that stands on the table: a big instrument with the status word, read
/// from across a desk. The buttons live in `DuoTableBoard`.
struct DuoTableInstrument: View {
    let presentation: NowPresentation

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var wordsHeight: CGFloat = 0

    var body: some View {
        let surface = presentation.instrument.field.surface
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            ZStack(alignment: .bottom) {
                AttitudeInstrument(
                    model: model(height: proxy.size.height + insets.top + insets.bottom, bottom: insets.bottom),
                    trailingInset: DuoLayout.trailingInset(safeArea: insets.trailing, isCompactHeight: false),
                    topClearance: insets.top
                )
                .ignoresSafeArea()
                words
                    .foregroundStyle(surface.foreground)
                    // Legible also when the head tips back and the sky reaches down here.
                    .background(surface.background.ignoresSafeArea(edges: [.horizontal, .bottom]))
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { wordsHeight = $0 }
            }
        }
        .overlay(alignment: .top) {
            if !presentation.header.isEmpty, !presentation.isSessionActive {
                DuoPaneHeader(text: presentation.header)
            }
        }
    }

    private func model(height: CGFloat, bottom: CGFloat) -> InstrumentModel {
        var model = presentation.instrument
        model.referenceFraction = DuoLayout.referenceFraction(
            DuoLayout.tableReferenceFraction, height: height, coveredFromBottom: wordsHeight + bottom
        )
        return model
    }

    private var words: some View {
        VStack(spacing: 4) {
            Text(verbatim: presentation.title)
                .appFont(
                    presentation.isStateWord ? .stateWord : .title,
                    size: presentation.isStateWord ? 80 : presentation.titleSize
                )
                .lineLimit(presentation.isStateWord ? 1 : 2)
                .minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
            // At accessibility sizes the sentence scrolls with the buttons below.
            if !typeSize.isAccessibilitySize {
                Text(verbatim: presentation.message)
                    .appFont(.sentence, size: 26)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.center)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, AppMetrics.margin)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
    }
}

/// U3, the pane lying on the table: the last 10 minutes and the buttons.
struct DuoTableBoard<Actions: View>: View {
    let presentation: NowPresentation
    @ViewBuilder var actions: Actions

    @Environment(AppServices.self) private var services
    @Environment(LanguageStore.self) private var language
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollView { content(traceHeight: 200) }
            } else {
                content(traceHeight: nil)
            }
        }
        .foregroundStyle(TracePalette.night.text)
        .background(AppColor.fixed(0x000000).ignoresSafeArea())
    }

    private func content(traceHeight: CGFloat?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if typeSize.isAccessibilitySize {
                Text(verbatim: presentation.message)
                    .appFont(.sentence)
                    .fixedSize(horizontal: false, vertical: true)
            }
            record(traceHeight: traceHeight)
            if let footnote = presentation.footnote {
                Text(verbatim: footnote)
                    .appFont(.secondary)
                    .opacity(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: AppMetrics.rowSpacing) { actions }
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 20)
    }

    @ViewBuilder private func record(traceHeight: CGFloat?) -> some View {
        if let record = services.session.record {
            let header = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            header {
                Text("Last 10 minutes")
                    .appFont(.button)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                Text("\(language.duration(services.session.snapshot.elapsed)) in session")
                    .appFont(.sentence)
                    .foregroundStyle(TracePalette.night.secondaryText)
                    .accessibilityIdentifier("now.sessionDuration")
            }
            BlackBoxTrace(
                model: TraceModel(session: record),
                orientation: .horizontal,
                currentDegrees: presentation.instrument.showsValue ? presentation.instrument.tilt : nil
            )
            .frame(height: traceHeight)
            .frame(maxHeight: traceHeight == nil ? .infinity : nil)
        } else {
            Text("The record of this session shows here while it runs.")
                .appFont(.sentence)
                .foregroundStyle(TracePalette.night.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, maxHeight: traceHeight == nil ? .infinity : nil, alignment: .topLeading)
        }
    }
}

/// U2, beside the instrument: the running session's record, top to bottom.
struct DuoSessionPane: View {
    @Environment(AppServices.self) private var services

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("This session")
                .appFont(.title, size: 34)
                .accessibilityAddTraits(.isHeader)
            if let record = services.session.record {
                BlackBoxTrace(model: TraceModel(session: record), isRunning: true)
                    // As on the summary: larger notes would run into the pause labels.
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            } else {
                Text("The record of this session shows here while it runs.")
                    .appFont(.sentence)
                    .foregroundStyle(AppColor.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 32)
        .padding(.vertical, 12)
        .foregroundStyle(AppColor.ink)
        .background(AppColor.paper.ignoresSafeArea())
    }
}

/// The toolbar's title, drawn inside the instrument's pane so it stays off the fold.
struct DuoPaneHeader: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .appFont(.label, size: 17)
            .foregroundStyle(AppColor.ink)
            .lineLimit(1)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.top, 12)
            .accessibilityIdentifier("now.header")
    }
}
