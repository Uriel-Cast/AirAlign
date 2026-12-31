// Which arrangement fits a space (DESIGN section 9). Pure: it works from sizes and
// reserved regions and never asks what the device is.

import CoreGraphics

nonisolated enum DuoArrangement: Sendable, Equatable {
    case single
    /// Primary leading, secondary trailing.
    case sideBySide
    /// Primary on top, secondary below.
    case stacked
}

nonisolated struct DuoSpace: Sendable, Equatable {
    /// The whole container, safe areas included.
    var size: CGSize
    /// The active division region (the fold), in the container's coordinates.
    var fold: CGRect?
    var isCompactHeight: Bool
}

nonisolated enum DuoLayout {
    /// A fold closer to an edge than this leaves no room for a pane there.
    static let minimumFoldPane: CGFloat = 200
    /// The smallest space that holds two panes of an app side by side.
    static let sideBySideMinimum = CGSize(width: 720, height: 500)
    /// The smallest space that holds two panes one over the other.
    static let stackedMinimum = CGSize(width: 600, height: 840)
    /// Text and buttons over a full screen instrument get no wider than this.
    static let readableWidth: CGFloat = 520
    /// Room between the wings and the words under them.
    static let wingClearance: CGFloat = 24
    static let lowestReferenceFraction = 0.2
    /// Height of the wings in a pane over the fold, 280 of 455.
    static let tableReferenceFraction = 280.0 / 455

    /// A fold decides first. Without one, `splitsBySpace` allows two panes in a roomy space.
    static func arrangement(for space: DuoSpace, splitsBySpace: Bool = true) -> DuoArrangement {
        if let fold = space.fold, let divided = arrangement(dividedBy: fold, in: space.size) {
            return divided
        }
        guard splitsBySpace, !space.isCompactHeight else { return .single }
        let size = space.size
        let isWide = size.width > size.height
        let minimum = isWide ? sideBySideMinimum : stackedMinimum
        guard size.width >= minimum.width, size.height >= minimum.height else { return .single }
        return isWide ? .sideBySide : .stacked
    }

    /// The split a fold asks for, or `nil` if it does not cut the container in two
    /// usable parts.
    static func arrangement(dividedBy fold: CGRect, in size: CGSize) -> DuoArrangement? {
        let runsAcross = fold.width >= fold.height
        let before = runsAcross ? fold.minY : fold.minX
        let after = runsAcross ? size.height - fold.maxY : size.width - fold.maxX
        guard before >= minimumFoldPane, after >= minimumFoldPane else { return nil }
        return runsAcross ? .stacked : .sideBySide
    }

    /// Where the wings go so that the content at the bottom does not cover them:
    /// `requested`, or higher if it must. `height` is the instrument's.
    static func referenceFraction(
        _ requested: Double, height: CGFloat, coveredFromBottom covered: CGFloat
    ) -> Double {
        guard height > 0, covered > 0 else { return requested }
        let highest = Double((height - covered - wingClearance) / height)
        return min(requested, max(lowestReferenceFraction, highest))
    }

    /// Width on the right that the instrument's value keeps clear of a side bar. Short
    /// screens keep theirs: there the side inset is a sensor housing in landscape.
    static func trailingInset(safeArea: CGFloat, isCompactHeight: Bool) -> CGFloat {
        isCompactHeight ? 0 : max(0, safeArea)
    }
}
