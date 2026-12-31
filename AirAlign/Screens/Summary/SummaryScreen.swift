import SwiftUI

/// One session. With `onDone` it was just finished and is presented full screen;
/// without it, it is a detail pushed from the record. The presenter provides the
/// `NavigationStack`.
struct SummaryScreen: View {
    let sessionID: UUID
    let onDone: (() -> Void)?

    @Environment(AppServices.self) private var services
    @Environment(LanguageStore.self) private var language
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var session: SessionRecord?
    @State private var isLoaded = false
    @State private var isAskingWhatToChange = false
    @State private var isRecalibrating = false
    @State private var isFilled = false
    /// Set after choosing to wait longer, to confirm it.
    @State private var chosenWait: Int?

    /// The wait offered to someone the alerts bothered.
    static let longerWait = 60

    init(sessionID: UUID, onDone: (() -> Void)? = nil) {
        self.sessionID = sessionID
        self.onDone = onDone
    }

    var body: some View {
        content
            .foregroundStyle(AppColor.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(AppColor.paper.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .task(id: sessionID) {
                session = try? await services.store.session(id: sessionID)
                isLoaded = true
            }
            .fullScreenCover(isPresented: $isRecalibrating) {
                RecalibrationFlow { isRecalibrating = false }
            }
    }

    @ViewBuilder private var content: some View {
        if let session {
            DuoSplit {
                page(session)
            } primary: { arrangement in
                // Side by side the words take one side and the record the other; on
                // the table the record stands and the buttons lie within reach.
                if arrangement == .stacked {
                    pane {
                        heading(session)
                        trace(session).frame(minHeight: 200)
                    }
                } else {
                    pane {
                        heading(session)
                        Spacer(minLength: 0)
                        buttons(session)
                    }
                }
            } secondary: { arrangement in
                if arrangement == .stacked {
                    pane {
                        Spacer(minLength: 0)
                        buttons(session)
                    }
                } else {
                    pane { trace(session).frame(minHeight: 200) }
                }
            }
        } else if isLoaded {
            VStack(spacing: 24) {
                Text("This session is not saved.")
                    .appFont(.sentence)
                if let onDone {
                    AppButton("Done", on: .paper, action: onDone)
                        .accessibilityIdentifier("summary.done")
                }
            }
            .padding(AppMetrics.margin)
            .frame(maxHeight: .infinity)
        } else {
            // Something has to be on screen for the load to start.
            Color.clear
        }
    }

    /// The whole summary in one column.
    @ViewBuilder private func page(_ session: SessionRecord) -> some View {
        if typeSize.isAccessibilitySize {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    heading(session)
                    trace(session).frame(height: 420)
                    buttons(session)
                }
                .padding(AppMetrics.margin)
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                heading(session)
                trace(session).frame(maxHeight: .infinity)
                buttons(session)
            }
            .padding(.horizontal, AppMetrics.margin)
            .padding(.vertical, 12)
        }
    }

    /// Half of a split summary. It scrolls only when its content does not fit.
    private func pane(@ViewBuilder content: () -> some View) -> some View {
        let column = VStack(alignment: .leading, spacing: 16, content: content)
            .padding(.horizontal, AppMetrics.margin)
            .padding(.vertical, 12)
        return ViewThatFits(in: .vertical) {
            column
            ScrollView { column }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// How full the drop ends: the share of the measured time spent in range.
    private func keptShare(_ session: SessionRecord) -> Double {
        guard session.measuredSeconds > 0 else { return 0 }
        return min(1, max(0, 1 - session.outSeconds / session.measuredSeconds))
    }

    private func heading(_ session: SessionRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .bottom, spacing: 14) {
                DropVessel(level: isFilled ? keptShare(session) : 0)
                    .frame(width: 76, height: 98)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: language.percent(keptShare(session)))
                        .appFont(.title, size: 52)
                        .monospacedDigit()
                    Text("in your range")
                        .appFont(.sentence)
                        .foregroundStyle(AppColor.inkSecondary)
                }
            }
            .padding(.bottom, 8)
            .accessibilityElement(children: .combine)
            // The water pours in once the screen is up.
            .onAppear {
                withAnimation(.spring(duration: 1.4, bounce: 0.25).delay(0.25)) { isFilled = true }
            }
            Text(verbatim: Self.title(of: session, language: language))
                .appFont(.title, size: 46)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("summary.title")
            Text(verbatim: Self.sentence(of: session, language: language))
                .appFont(.sentence)
                .foregroundStyle(AppColor.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func trace(_ session: SessionRecord) -> some View {
        BlackBoxTrace(model: TraceModel(session: session))
            // Beyond this the pause labels run into the alert notes. VoiceOver reads them all.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    @ViewBuilder private func buttons(_ session: SessionRecord) -> some View {
        if let onDone {
            VStack(spacing: 4) {
                if let chosenWait {
                    Text("From now on I will wait \(chosenWait) seconds.")
                        .appFont(.secondary)
                        .foregroundStyle(AppColor.inkSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 8)
                }
                AppButton("Done", on: .paper, action: onDone)
                    .accessibilityIdentifier("summary.done")
                if !session.alerts.isEmpty {
                    AppButton("The alerts bothered me", kind: .plain, on: .paper) {
                        isAskingWhatToChange = true
                    }
                    .accessibilityIdentifier("summary.bothered")
                    .confirmationDialog("What should change?", isPresented: $isAskingWhatToChange, titleVisibility: .visible) {
                        changes
                    }
                }
            }
        }
    }

    @ViewBuilder private var changes: some View {
        if services.settings.waitSeconds < Self.longerWait {
            Button("Wait 60 seconds before alerting") {
                services.updateSettings { $0.waitSeconds = Self.longerWait }
                chosenWait = Self.longerWait
            }
            .accessibilityIdentifier("summary.wait")
        }
        Button("Measure again") { isRecalibrating = true }
            .accessibilityIdentifier("summary.recalibrate")
        Button("Cancel", role: .cancel) {}
    }

    // MARK: - Words

    /// "5 minutes out of your range".
    static func title(of session: SessionRecord, language: LanguageStore) -> String {
        let seconds = session.outSeconds
        let minutes = Int((seconds / 60).rounded())
        if seconds < 1 { return language.string("All in your range") }
        if seconds < 60 { return language.string("Under a minute out of your range") }
        if minutes == 1 { return language.string("1 minute out of your range") }
        return language.string("\(minutes) minutes out of your range")
    }

    /// "Of 42 min measured, between 10:02 and 10:47."
    static func sentence(of session: SessionRecord, language: LanguageStore) -> String {
        language.string(
            "Of \(language.duration(session.measuredSeconds)) measured, between \(language.time(session.start)) and \(language.time(session.lastKnownDate))."
        )
    }
}

#Preview {
    NavigationStack {
        SummaryScreen(sessionID: PreviewData.summarySessionID, onDone: {})
    }
    .appServices(.preview)
}
