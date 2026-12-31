// The last 7 days by hour, and its legend. The worst level carries a stripe besides
// its color.

import SwiftUI

struct RecordWeekGrid: View {
    let grid: WeekGrid

    @Environment(LanguageStore.self) private var language
    @ScaledMetric(relativeTo: .footnote) private var labelWidth: CGFloat = 34

    private static let cellHeight: CGFloat = 34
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
                    .frame(height: Self.cellHeight)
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

/// One hour: its level, or a dot when there is too little data.
struct RecordCell: View {
    let level: OutLevel?

    var body: some View {
        if let level {
            RoundedRectangle(cornerRadius: 5)
                .fill(AppColor.grid(level: level.rawValue))
                .overlay {
                    if level == .aLot {
                        RecordStripe()
                            .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    }
                }
        } else {
            Circle()
                .fill(AppColor.fixed(0x9A9A9A))
                .frame(width: 3.2, height: 3.2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// The diagonal mark of the worst level.
nonisolated struct RecordStripe: Shape {
    func path(in rect: CGRect) -> Path {
        let half = min(rect.width, rect.height) * 0.28
        var path = Path()
        path.move(to: CGPoint(x: rect.midX - half, y: rect.midY + half))
        path.addLine(to: CGPoint(x: rect.midX + half, y: rect.midY - half))
        return path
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
                    .frame(width: 14, height: 14)
                    .clipShape(.rect(cornerRadius: 4))
                Text(verbatim: language.string(level.titleKey))
                    .appFont(.caption)
                    .foregroundStyle(AppColor.inkSecondary)
                    .fixedSize()
            }
        }
    }
}
