// The black-box record of a session. Vertical for the summary and the opened Duo
// (time runs down, angle runs right); horizontal for the last 10 minutes on a
// table-top Duo (time runs right, angle runs down like the head).

import SwiftUI

nonisolated enum TraceOrientation: Sendable, Equatable {
    case vertical
    case horizontal
}

nonisolated struct TracePalette: Sendable, Equatable {
    var line: Color
    var limit: Color
    var band: Color
    var out: Color
    var text: Color
    var secondaryText: Color

    /// On `AppColor.paper`.
    static let paper = TracePalette(
        line: AppColor.dynamic(light: 0x17324D, dark: 0x9FBFD6),
        limit: AppColor.dynamic(light: 0x17324D, dark: 0x9FBFD6),
        band: AppColor.band,
        out: AppColor.groundAlert,
        text: AppColor.ink,
        secondaryText: AppColor.inkSecondary
    )
    /// On black.
    static let night = TracePalette(
        line: AppColor.fixed(0xFFFFFF),
        limit: AppColor.fixed(0x9FBFD6),
        band: AppColor.fixed(0x17324D),
        out: AppColor.fixed(0xB93D0B),
        text: AppColor.fixed(0xFFFFFF),
        secondaryText: AppColor.fixed(0xB8B8BD)
    )
}

/// Fills the frame it is given. Needs `LanguageStore`.
struct BlackBoxTrace: View {
    let model: TraceModel
    var orientation: TraceOrientation
    var palette: TracePalette
    /// Alert times and corrections beside the vertical trace.
    var showsNotes: Bool
    /// Time shown by the horizontal trace.
    var window: TimeInterval
    /// Live angle for the horizontal trace's dot; `nil` uses the last sample.
    var currentDegrees: Double?
    /// The session goes on: an alert still waiting for its correction says nothing yet.
    var isRunning: Bool

    @Environment(LanguageStore.self) private var language
    @ScaledMetric(relativeTo: .footnote) private var noteHeight: CGFloat = 38

    init(
        model: TraceModel,
        orientation: TraceOrientation = .vertical,
        palette: TracePalette? = nil,
        showsNotes: Bool = true,
        window: TimeInterval = 600,
        currentDegrees: Double? = nil,
        isRunning: Bool = false
    ) {
        self.model = model
        self.orientation = orientation
        self.palette = palette ?? (orientation == .vertical ? .paper : .night)
        self.showsNotes = showsNotes
        self.window = window
        self.currentDegrees = currentDegrees
        self.isRunning = isRunning
    }

    var body: some View {
        GeometryReader { proxy in
            switch orientation {
            case .vertical: vertical(proxy.size)
            case .horizontal: horizontal(proxy.size)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(orientation == .vertical ? language.string("Session record") : language.string("Last 10 minutes"))
        .accessibilityValue(spokenValue)
    }

    // MARK: Vertical

    private func vertical(_ size: CGSize) -> some View {
        let left: CGFloat = 56
        let perDegree = max(0, size.width - left - 8) / TraceLayout.maximumDegrees(of: model)
        let duration = max(model.duration, 1)
        let x = { (degrees: Double) in left + CGFloat(max(0, degrees)) * perDegree }
        let y = { (offset: TimeInterval) in 8 + CGFloat(offset / duration) * max(0, size.height - 16) }
        let ticks = TraceLayout.timeTicks(start: model.start, duration: model.duration)

        return ZStack(alignment: .topLeading) {
            Canvas { context, size in
                context.fill(
                    Path(CGRect(x: left, y: 0, width: x(model.limit) - left, height: size.height)),
                    with: .color(palette.band)
                )
                var limitLine = Path()
                limitLine.move(to: CGPoint(x: x(model.limit), y: 0))
                limitLine.addLine(to: CGPoint(x: x(model.limit), y: size.height))
                context.stroke(limitLine, with: .color(palette.limit), style: StrokeStyle(lineWidth: 2, dash: [8, 7]))
                let runs = TraceLayout.runs(of: model).map(TraceLayout.smoothed)
                for run in runs {
                    draw(run, in: context, point: { CGPoint(x: x($0.degrees), y: y($0.offset)) })
                }
                for alert in model.alerts {
                    // On the drawn line, or at the peak if that moment was not measured.
                    let degrees = TraceLayout.degrees(at: alert.offset, in: runs, tolerance: model.sampleInterval) ?? alert.peakDegrees
                    drawDot(at: CGPoint(x: x(degrees), y: y(alert.offset)), radius: 6, hollow: alert.falseAlarm, in: context)
                }
            }

            ForEach(Array(ticks.enumerated()), id: \.offset) { _, tick in
                Text(language.time(model.start.addingTimeInterval(tick)))
                    .appFont(.caption)
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: left - 4, alignment: .leading)
                    .position(x: (left - 4) / 2, y: min(size.height - 9, max(9, y(tick))))
            }

            ForEach(model.pauses, id: \.offset) { pause in
                if pause.duration >= 60, y(pause.duration) - y(0) >= 14 {
                    Text("pause of \(Int((pause.duration / 60).rounded())) min")
                        .appFont(.caption)
                        .foregroundStyle(palette.secondaryText)
                        .fixedSize()
                        .padding(.leading, x(3))
                        .frame(height: 24)
                        .offset(y: y(pause.offset + pause.duration / 2) - 12)
                }
            }

            if showsNotes {
                notes(size: size, y: y)
            }
        }
    }

    @ViewBuilder private func notes(size: CGSize, y: (TimeInterval) -> CGFloat) -> some View {
        let alerts = model.alerts.sorted { $0.offset < $1.offset }
        let centers = TraceLayout.noteCenters(
            desired: alerts.map { y($0.offset) + noteHeight * 0.75 },
            height: noteHeight,
            bounds: 0...max(0, size.height)
        )
        ForEach(Array(zip(alerts, centers)), id: \.0.id) { alert, center in
            if let center {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(verbatim: headline(of: alert))
                        .appFont(.value, size: 20)
                        .foregroundStyle(palette.text)
                    if let outcome = outcome(of: alert) {
                        Text(verbatim: outcome)
                            .appFont(.caption)
                            .foregroundStyle(palette.secondaryText)
                    }
                }
                .lineLimit(1)
                .frame(width: size.width, height: noteHeight, alignment: .trailing)
                .offset(y: center - noteHeight / 2)
            }
        }
    }

    // MARK: Horizontal

    private func horizontal(_ size: CGSize) -> some View {
        let maximum = TraceLayout.maximumDegrees(of: model)
        let y = { (degrees: Double) in 6 + CGFloat(max(0, degrees) / maximum) * max(0, size.height - 12) }
        let width = max(0, size.width - 7)
        let x = { (offset: TimeInterval) in
            TraceLayout.x(offset: offset, duration: model.duration, window: window, width: width)
        }

        return Canvas { context, size in
            context.fill(
                Path(CGRect(x: 0, y: 0, width: size.width, height: y(model.limit))),
                with: .color(palette.band)
            )
            var limitLine = Path()
            limitLine.move(to: CGPoint(x: 0, y: y(model.limit)))
            limitLine.addLine(to: CGPoint(x: size.width, y: y(model.limit)))
            context.stroke(limitLine, with: .color(palette.limit), style: StrokeStyle(lineWidth: 2, dash: [8, 7]))

            let runs = TraceLayout.runs(of: model).map(TraceLayout.smoothed)
            for run in runs {
                let visible = run.filter { $0.offset >= model.duration - window }
                var line = Path()
                line.addLines(visible.map { CGPoint(x: x($0.offset), y: y($0.degrees)) })
                context.stroke(line, with: .color(palette.line), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            let last = runs.last?.last
            // Without a live value, a session that stopped measuring has no "now" dot.
            let recent = last.flatMap { model.duration - $0.offset <= 2 * model.sampleInterval ? $0.degrees : nil }
            if let degrees = currentDegrees ?? recent {
                if let last, currentDegrees != nil {
                    var tail = Path()
                    tail.move(to: CGPoint(x: x(last.offset), y: y(last.degrees)))
                    tail.addLine(to: CGPoint(x: width, y: y(degrees)))
                    context.stroke(tail, with: .color(palette.line), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
                context.fill(
                    Path(ellipseIn: CGRect(x: width - 7, y: y(degrees) - 7, width: 14, height: 14)),
                    with: .color(AppColor.ref)
                )
            }
        }
    }

    // MARK: Drawing

    /// The out-of-range area first, the line over it.
    private func draw(_ run: [TracePoint], in context: GraphicsContext, point: (TracePoint) -> CGPoint) {
        guard let first = run.first, let last = run.last else { return }
        let over = TraceLayout.exceedance(of: run, limit: model.limit)
        var area = Path()
        area.move(to: point(TracePoint(offset: first.offset, degrees: model.limit)))
        for sample in over {
            area.addLine(to: point(sample))
        }
        area.addLine(to: point(TracePoint(offset: last.offset, degrees: model.limit)))
        area.closeSubpath()
        context.fill(area, with: .color(palette.out))

        var line = Path()
        line.addLines(run.map(point))
        if run.count == 1 {
            line.addLine(to: point(first))
        }
        context.stroke(line, with: .color(palette.line), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
    }

    private func drawDot(at center: CGPoint, radius: CGFloat, hollow: Bool, in context: GraphicsContext) {
        let dot = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
        context.fill(dot, with: .color(hollow ? AppColor.tagFill : AppColor.ref))
        context.stroke(dot, with: .color(AppColor.outline), lineWidth: 2)
    }

    // MARK: Words

    /// "10:14, 24°".
    private func headline(of alert: TraceModel.Alert) -> String {
        let time = language.time(model.start.addingTimeInterval(alert.offset))
        return "\(time), \(Int(alert.peakDegrees.rounded()))°"
    }

    private func outcome(of alert: TraceModel.Alert) -> String? {
        if alert.falseAlarm {
            return language.string("false alarm")
        }
        if isRunning, TraceLayout.isPending(alert, duration: model.duration) {
            return nil
        }
        guard let seconds = alert.correctedAfter, seconds <= AlertRecord.correctionLimit else {
            return language.string("not corrected")
        }
        return language.string("corrected in \(Int(seconds.rounded())) s")
    }

    private var spokenValue: String {
        let from = orientation == .vertical ? 0 : model.duration - window
        var parts = model.alerts
            .filter { $0.offset >= from }
            .sorted { $0.offset < $1.offset }
            .map { [headline(of: $0), outcome(of: $0)].compactMap(\.self).joined(separator: ", ") }
        if parts.isEmpty {
            parts = [language.string("No alerts")]
        }
        parts += model.pauses
            .filter { $0.duration >= 60 && $0.offset + $0.duration >= from }
            .map { language.string("pause of \(Int(($0.duration / 60).rounded())) min") }
        return parts.joined(separator: ". ")
    }
}

#Preview {
    BlackBoxTrace(model: TraceModel(session: PreviewData.summarySession))
        .padding(24)
        .appServices(.preview)
}
