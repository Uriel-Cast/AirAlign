// The last 7 days by hour, and its legend. Each mark leans more the worse the hour was.

import SwiftUI

struct RecordWeekGrid: View {
    let grid: WeekGrid
    var cellHeight: CGFloat = 34

    @Environment(LanguageStore.self) private var language
    @ScaledMetric(relativeTo: .footnote) private var labelWidth: CGFloat = 34

    private static let spacing: CGFloat = 2.4

    var body: some View {
        VStack(spacing: 4) {
            ForEach(Array(grid.days.enumerated()), id: \.element.date) { index, day in
                row(day, index: index)
            }
            hourLabels
        }
        // A figure with a fixed shape; VoiceOver reads every row in words.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func row(_ day: WeekGrid.Day, index: Int) -> some View {
        HStack(spacing: Self.spacing) {
            Text(verbatim: language.shortWeekday(day.date))
                .appFont(.caption)
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(AppColor.inkSecondary)
                .frame(width: labelWidth, alignment: .leading)
            ForEach(day.cells, id: \.hour) { cell in
                RecordCell(level: cell.level)
                    .frame(maxWidth: .infinity)
                    .frame(height: cellHeight)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(fullName(of: day.date))
        .accessibilityValue(RecordText.daySummary(day, language: language))
        .accessibilityIdentifier("record.grid.day.\(index)")
    }

    private var hourLabels: some View {
        HStack(spacing: Self.spacing) {
            Color.clear
                .frame(width: labelWidth, height: 1)
            ForEach(Array(WeekGrid.hours), id: \.self) { hour in
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 18)
                    .overlay {
                        if hour.isMultiple(of: 2) {
                            Text(verbatim: RecordText.columnHour(hour, language: language))
                                .appFont(.caption)
                                .foregroundStyle(AppColor.inkSecondary)
                                .fixedSize()
                        }
                    }
            }
        }
        .accessibilityHidden(true)
    }

    private func fullName(of date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().locale(language.locale))
    }
}

/// One hour: a mark that leans like the head did, or a dot when there is too little data.
struct RecordCell: View {
    let level: OutLevel?

    var body: some View {
        if let level {
            RecordTiltMark(lean: RecordTiltMark.lean(for: level))
                .fill(AppColor.grid(level: level.rawValue))
        } else {
            Circle()
                .fill(AppColor.fixed(0x9A9A9A))
                .frame(width: 3.2, height: 3.2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// A short bar. Upright is a level head; the more time out of range, the flatter it lies,
/// so the levels differ by shape as well as by color.
nonisolated struct RecordTiltMark: Shape {
    /// Degrees from upright.
    let lean: Double

    static func lean(for level: OutLevel) -> Double {
        Double(level.rawValue) * 90 / Double(OutLevel.allCases.count - 1)
    }

    func path(in rect: CGRect) -> Path {
        let length = min(rect.width, rect.height) * 0.9
        let width = length * 0.36
        let bar = CGRect(x: -width / 2, y: -length / 2, width: width, height: length)
        let transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .rotated(by: lean * .pi / 180)
        return Path(roundedRect: bar, cornerRadius: width / 2).applying(transform)
    }
}

struct RecordLegend: View {
    @Environment(LanguageStore.self) private var language

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { keys }
            VStack(alignment: .leading, spacing: 8) { keys }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.string("Legend: share of each hour out of range"))
        .accessibilityValue(
            OutLevel.allCases.map { language.string($0.titleKey) }.joined(separator: ", ")
        )
    }

    private var keys: some View {
        ForEach(OutLevel.allCases, id: \.self) { level in
            HStack(spacing: 6) {
                RecordCell(level: level)
                    .frame(width: 16, height: 16)
                Text(verbatim: language.string(level.titleKey))
                    .appFont(.caption)
                    .foregroundStyle(AppColor.inkSecondary)
                    .fixedSize()
            }
        }
    }
}
