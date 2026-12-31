// Typography of AirAlign 2.0, in one place.
//
// State words, titles and numerals use a condensed face, everything else the regular one.
// Today that is the system font. To switch to Barlow, add the .ttf files (and the OFL
// license) to a `Fonts` folder inside the app target: they are registered at launch of the
// first text and picked up by PostScript name. Missing files keep the system font.

import CoreText
import SwiftUI
import UIKit

nonisolated enum AppTextStyle: Sendable, CaseIterable {
    /// The status word on Now, 72.
    case stateWord
    /// Screen titles, 52.
    case title
    /// The sentence that heads the settings panel, 31.
    case headline
    /// Big figures (wait seconds), 40.
    case numeral
    /// The value capsule and the hazard band, 24 and 28.
    case value
    /// Ladder numbers, 16 condensed.
    case ladder
    /// Sentences under a title, 19.
    case sentence
    /// Button labels, 18.
    case button
    /// Secondary text, 16.
    case secondary
    /// Small emphasized labels, 16.
    case label
    /// Times and notes, 14.
    case caption

    var size: CGFloat {
        switch self {
        case .stateWord: 72
        case .title: 52
        case .headline: 31
        case .numeral: 40
        case .value: 24
        case .ladder: 16
        case .sentence: 19
        case .button: 18
        case .secondary: 16
        case .label: 16
        case .caption: 14
        }
    }

    var weight: Font.Weight {
        switch self {
        case .stateWord, .title, .headline, .numeral, .value: .bold
        case .ladder, .button, .label: .semibold
        case .sentence, .secondary, .caption: .medium
        }
    }

    var isCondensed: Bool {
        switch self {
        case .stateWord, .title, .headline, .numeral, .value, .ladder: true
        case .sentence, .button, .secondary, .label, .caption: false
        }
    }

    /// The system style whose Dynamic Type curve this one follows.
    var textStyle: Font.TextStyle {
        switch self {
        case .stateWord, .title: .largeTitle
        case .headline, .numeral: .title
        case .value: .title2
        case .ladder, .secondary, .label: .callout
        case .sentence, .button: .body
        case .caption: .footnote
        }
    }

    /// Display styles are set tight, as in the mockups.
    var lineHeight: CGFloat? {
        switch self {
        case .stateWord, .title, .headline: 1.0
        default: nil
        }
    }
}

nonisolated enum AppFont {
    /// The font of a style at a fixed size. In views prefer `.appFont(_:)`, which
    /// follows Dynamic Type.
    static func font(_ style: AppTextStyle, size: CGFloat? = nil) -> Font {
        var size = size ?? style.size
        if let name = bundledName(style), bundledFonts.contains(name) {
            return .custom(name, fixedSize: size)
        }
        if style.isCondensed, size > 24 { size = max(24, size * 0.72) }
        return .system(size: size, weight: style.weight, design: .rounded)
    }

    /// PostScript names of the Barlow files this design asks for.
    static func bundledName(_ style: AppTextStyle) -> String? {
        let family = style.isCondensed ? "BarlowCondensed" : "Barlow"
        let weight = switch style.weight {
        case .bold: "Bold"
        case .semibold: "SemiBold"
        case .medium: "Medium"
        default: "Regular"
        }
        return "\(family)-\(weight)"
    }

    /// PostScript names of the fonts found in the bundle, registered on first use.
    static let bundledFonts: Set<String> = registerFonts(in: .main)

    /// Registers every .ttf of the bundle (a `Fonts` folder or its root, since
    /// synchronized folders flatten resources) and returns their PostScript names.
    static func registerFonts(in bundle: Bundle) -> Set<String> {
        let urls = (bundle.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? [])
            + (bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [])
        var names: Set<String> = []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] ?? []
            for descriptor in descriptors {
                if let name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String {
                    names.insert(name)
                }
            }
        }
        return names
    }
}

extension View {
    /// Applies a style of the app, scaled with Dynamic Type.
    /// `size` overrides the base size (at the default text size).
    func appFont(_ style: AppTextStyle, size: CGFloat? = nil) -> some View {
        modifier(AppFontModifier(style: style, size: size ?? style.size))
    }
}

private struct AppFontModifier: ViewModifier {
    let style: AppTextStyle
    @ScaledMetric private var size: CGFloat

    init(style: AppTextStyle, size: CGFloat) {
        self.style = style
        _size = ScaledMetric(wrappedValue: size, relativeTo: style.textStyle)
    }

    func body(content: Content) -> some View {
        content
            .font(AppFont.font(style, size: size))
            .lineHeight(style.lineHeight.map { AttributedString.LineHeight.multiple(factor: $0) })
    }
}
