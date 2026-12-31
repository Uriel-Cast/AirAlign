// Two panes around the fold, or in a roomy window. Everything here that needs
// iOS 27.1 (`ArrangementView`, `ReservedRegion`) stays behind `#available`, so earlier
// systems always get the single layout.

import SwiftUI

extension EnvironmentValues {
    /// Set inside a pane, which is never split again.
    @Entry var isDuoPane = false
}

/// Shows `single`, or `primary` and `secondary` as `DuoLayout` decides. State that must
/// survive folding belongs to the view that owns this one.
struct DuoSplit<Single: View, Primary: View, Secondary: View>: View {
    private let isEnabled: Bool
    private let splitsBySpace: Bool
    private let onChange: (DuoArrangement) -> Void
    private let single: Single
    private let primary: (DuoArrangement) -> Primary
    private let secondary: (DuoArrangement) -> Secondary

    @Environment(\.isDuoPane) private var isDuoPane

    /// - Parameters:
    ///   - isEnabled: `false` while there is nothing for a second pane.
    ///   - splitsBySpace: `false` splits only around a fold.
    ///   - onChange: reports the arrangement in use.
    init(
        isEnabled: Bool = true,
        splitsBySpace: Bool = true,
        onChange: @escaping (DuoArrangement) -> Void = { _ in },
        @ViewBuilder single: () -> Single,
        @ViewBuilder primary: @escaping (DuoArrangement) -> Primary,
        @ViewBuilder secondary: @escaping (DuoArrangement) -> Secondary
    ) {
        self.isEnabled = isEnabled
        self.splitsBySpace = splitsBySpace
        self.onChange = onChange
        self.single = single()
        self.primary = primary
        self.secondary = secondary
    }

    var body: some View {
        if #available(iOS 27.1, *), isEnabled, !isDuoPane {
            DuoRegionReader(splitsBySpace: splitsBySpace) { arrangement in
                Group {
                    if arrangement == .single {
                        single
                    } else {
                        ArrangementView {
                            primary(arrangement)
                                .environment(\.isDuoPane, true)
                        } secondary: {
                            secondary(arrangement)
                                .environment(\.isDuoPane, true)
                        }
                        .arrangementViewStyle(.split.axes(arrangement == .stacked ? .vertical : .horizontal))
                    }
                }
                .onChange(of: arrangement, initial: true) { _, new in onChange(new) }
            }
        } else {
            single
        }
    }
}

/// Reads the space and the fold, and hands the arrangement to its content.
@available(iOS 27.1, *)
struct DuoRegionReader<Content: View>: View {
    var splitsBySpace = true
    @ViewBuilder var content: (DuoArrangement) -> Content

    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        GeometryReader { proxy in
            content(DuoLayout.arrangement(
                for: DuoSpace(proxy: proxy, isCompactHeight: verticalSizeClass == .compact),
                splitsBySpace: splitsBySpace
            ))
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

@available(iOS 27.1, *)
extension DuoSpace {
    /// The proxy's frame grown by its safe areas, with the fold moved to match.
    init(proxy: GeometryProxy, isCompactHeight: Bool) {
        let insets = proxy.safeAreaInsets
        let fold = proxy.reservedRegions(kind: .division)
            .first(where: \.isActive)?
            .frame
            .offsetBy(dx: insets.leading, dy: insets.top)
        self.init(
            size: CGSize(
                width: proxy.size.width + insets.leading + insets.trailing,
                height: proxy.size.height + insets.top + insets.bottom
            ),
            fold: fold,
            isCompactHeight: isCompactHeight
        )
    }
}

/// Hands its content the part of this frame that the instrument takes: all of it, or
/// the first pane of an instrument screen split by a fold.
struct DuoInstrumentArea<Content: View>: View {
    @ViewBuilder var content: (CGSize) -> Content

    var body: some View {
        if #available(iOS 27.1, *) {
            GeometryReader { proxy in
                content(Self.area(of: proxy))
            }
        } else {
            GeometryReader { proxy in
                content(proxy.size)
            }
        }
    }

    @available(iOS 27.1, *)
    private static func area(of proxy: GeometryProxy) -> CGSize {
        guard let fold = proxy.reservedRegions(kind: .division).first(where: \.isActive)?.frame else {
            return proxy.size
        }
        return switch DuoLayout.arrangement(dividedBy: fold, in: proxy.size) {
        case .stacked: CGSize(width: proxy.size.width, height: fold.minY)
        case .sideBySide: CGSize(width: fold.minX, height: proxy.size.height)
        case .single, nil: proxy.size
        }
    }
}
