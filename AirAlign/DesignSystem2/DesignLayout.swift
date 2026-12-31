// Layout pieces shared by the screens: margins, the bottom block and the screen that
// stacks it over an instrument.

import SwiftUI

nonisolated enum AppMetrics {
    static let margin: CGFloat = 24
    static let bottomPadding: CGFloat = 28
    static let buttonSpacing: CGFloat = 10
    static let rowSpacing: CGFloat = 12
}

/// Buttons side by side; stacked at accessibility text sizes.
struct ButtonRow<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AppMetrics.buttonSpacing))
            : AnyLayout(HStackLayout(spacing: AppMetrics.buttonSpacing))
        layout { content }
    }
}

/// State word or title, sentence and buttons, over the ground.
struct BottomBlock<Actions: View>: View {
    private let title: Text
    private let message: Text?
    private let footnote: Text?
    private let titleStyle: AppTextStyle
    private let titleSize: CGFloat?
    private let surface: AppSurface
    private let actions: Actions

    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - titleStyle: `.stateWord` stays on one line (shrinking if it must), `.title` wraps.
    ///   - titleSize: overrides the style's base size (O1 58, O6 64).
    init(
        _ title: Text,
        message: Text? = nil,
        footnote: Text? = nil,
        titleStyle: AppTextStyle = .title,
        titleSize: CGFloat? = nil,
        on surface: AppSurface = .ground,
        @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.message = message
        self.footnote = footnote
        self.titleStyle = titleStyle
        self.titleSize = titleSize
        self.surface = surface
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            title
                .appFont(titleStyle, size: titleSize)
                .lineLimit(titleStyle == .stateWord && !typeSize.isAccessibilitySize ? 1 : nil)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let message {
                message
                    .appFont(.sentence)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let footnote {
                footnote
                    .appFont(.secondary)
                    .opacity(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: AppMetrics.rowSpacing) { actions }
                .frame(maxWidth: .infinity)
                .padding(.top, 16)
        }
        .foregroundStyle(surface.foreground)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppMetrics.margin)
    }
}

/// A full screen instrument with its bottom content. At accessibility text sizes the
/// instrument takes the top part and the content scrolls under it.
struct InstrumentScreen<Bottom: View>: View {
    private let model: InstrumentModel
    private let limitAdjustment: LimitAdjustment?
    private let announcesStateChanges: Bool
    private let trailingInset: CGFloat
    private let bottom: Bottom

    @Environment(\.dynamicTypeSize) private var typeSize

    init(
        model: InstrumentModel,
        limitAdjustment: LimitAdjustment? = nil,
        announcesStateChanges: Bool = true,
        trailingInset: CGFloat = 0,
        @ViewBuilder bottom: () -> Bottom
    ) {
        self.model = model
        self.limitAdjustment = limitAdjustment
        self.announcesStateChanges = announcesStateChanges
        self.trailingInset = trailingInset
        self.bottom = bottom()
    }

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let fullHeight = proxy.size.height + insets.top + insets.bottom
            if typeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    // The toolbar sits over the ladder of this short instrument.
                    instrument(compact, topClearance: insets.top)
                        // Reaches under the status bar: the frame is the part below it.
                        .ignoresSafeArea(edges: [.top, .horizontal])
                        .frame(height: max(0, fullHeight * 0.42 - insets.top))
                    ScrollView {
                        bottom
                            .padding(.vertical, 16)
                    }
                    .background(model.field.surface.background.ignoresSafeArea(edges: [.bottom, .horizontal]))
                }
            } else {
                ZStack(alignment: .bottom) {
                    instrument(model)
                        .ignoresSafeArea()
                    bottom
                        .padding(.bottom, max(0, AppMetrics.bottomPadding - insets.bottom))
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
            }
        }
        .background(model.field.surface.background.ignoresSafeArea())
    }

    /// In the short top part the wings sit lower, so the ladder has room.
    private var compact: InstrumentModel {
        var compact = model
        compact.referenceFraction = 0.74
        return compact
    }

    private func instrument(_ model: InstrumentModel, topClearance: CGFloat = 0) -> some View {
        AttitudeInstrument(
            model: model,
            limitAdjustment: limitAdjustment,
            announcesStateChanges: announcesStateChanges,
            trailingInset: trailingInset,
            topClearance: topClearance
        )
    }
}
