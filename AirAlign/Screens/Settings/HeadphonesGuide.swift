// Which headphones can tell AirAlign where the head points, as Apple lists them in
// the AirPods User Guide, "Control Spatial Audio and head tracking" (iOS 27).
// Those that work move like a head; those that do not stay still and crossed out.

import SwiftUI

struct HeadphonesGuide: View {
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Which AirPods work?")
                        .appFont(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text("AirAlign needs headphones that sense how your head moves.")
                        .appFont(.sentence)
                }
                group(Text("They work")) {
                    tile(symbol: "airpods.pro", name: Text(verbatim: "AirPods Pro"), order: 0)
                    tile(symbol: "airpods.gen4", name: Text("AirPods 3, 4 and 5"), order: 1)
                    tile(symbol: "airpods.max", name: Text(verbatim: "AirPods Max"), order: 2)
                    tile(symbol: "beats.fit.pro", name: Text("Beats Fit Pro and others with head tracking"), order: 3)
                }
                group(Text("They do not work")) {
                    tile(symbol: "airpods", name: Text("AirPods 1st and 2nd generation"), works: false)
                    tile(symbol: "headphones", name: Text("Headphones without motion sensors"), works: false)
                }
                Text("Not sure which you have? In the iPhone Settings app, tap the name of your AirPods to see the model.")
                    .appFont(.secondary)
                    .opacity(0.85)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppMetrics.margin)
            .padding(.vertical, AppMetrics.bottomPadding)
            .duoReadableColumn()
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// Two across, or one per row with large text.
    private func group(_ title: Text, @ViewBuilder tiles: () -> some View) -> some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
            count: typeSize.isAccessibilitySize ? 1 : 2
        )
        return VStack(alignment: .leading, spacing: 12) {
            title
                .appFont(.button)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, spacing: 12, content: tiles)
        }
    }

    private func tile(symbol: String, name: Text, works: Bool = true, order: Int = 0) -> some View {
        VStack(spacing: 10) {
            HeadphonePicture(symbol: symbol, works: works, order: order)
            name
                .appFont(.label)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(AppColor.tagInk)
        .padding(.horizontal, 10)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(AppColor.tagFill.opacity(works ? 1 : 0.55), in: .rect(cornerRadius: 22))
        .overlay(alignment: .topTrailing) {
            Image(systemName: works ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 22, weight: .semibold))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, works ? AppColor.dropCalm : AppColor.tagInk.opacity(0.4))
                .padding(10)
                // The heading of the group already says whether these work.
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The headphones on a disc. The ones that work tilt with arcs at their sides, as
/// they would on a head that nods.
private struct HeadphonePicture: View {
    let symbol: String
    let works: Bool
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || !works)) { timeline in
            // Each tile a little behind the one before it.
            let time = reduceMotion || !works ? 0 : timeline.date.timeIntervalSinceReferenceDate * 2.2 - Double(order) * 0.9
            let tilt = works ? sin(time) * 11 : 0
            ZStack {
                Circle()
                    .fill(works ? AppColor.dropCalm.opacity(0.16) : AppColor.tagInk.opacity(0.08))
                    .frame(width: 92, height: 92)
                if works {
                    arcs(side: -1, strength: max(0, -sin(time)))
                    arcs(side: 1, strength: max(0, sin(time)))
                }
                Image(systemName: symbol)
                    .font(.system(size: 44, weight: .medium))
                    .foregroundStyle(works ? AppColor.tagInk : AppColor.tagInk.opacity(0.4))
                    .rotationEffect(.degrees(tilt))
            }
            .frame(width: 112, height: 96)
        }
        .accessibilityHidden(true)
    }

    private func arcs(side: CGFloat, strength: Double) -> some View {
        ZStack {
            ForEach(0..<2, id: \.self) { ring in
                Circle()
                    .trim(from: 0, to: 0.16)
                    .stroke(AppColor.dropCalm, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(side > 0 ? -29 : 151))
                    .frame(width: CGFloat(96 + ring * 14), height: CGFloat(96 + ring * 14))
                    .opacity((0.25 + 0.75 * strength) * (ring == 0 ? 1 : 0.55))
            }
        }
    }
}

#Preview {
    HeadphonesGuide()
}
