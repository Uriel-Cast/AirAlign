// Color tokens of AirAlign 2.0, DESIGN section 10. Light and dark values.

import SwiftUI
import UIKit

nonisolated enum AppColor {
    /// The calm field. Sky and ground are one now: a single surface the drop lives on.
    static let sky = dynamic(light: 0xE9F6F3, dark: 0x0A2126)
    static let ground = sky
    static let groundAlert = dynamic(light: 0xB4371F, dark: 0x8F2C1B)
    static let skyOff = dynamic(light: 0xE6EAEB, dark: 0x1A2123)
    static let groundOff = skyOff
    /// The one accent: the drop's teal.
    static let ref = fixed(0x2EC4B2)
    /// Text on the calm and the resting fields, and on paper.
    static let ink = dynamic(light: 0x0C2F36, dark: 0xEAF7F5)
    /// Secondary text on paper.
    static let inkSecondary = dynamic(light: 0x3F5B60, dark: 0xA9C3C3)
    static let onGround = ink
    static let onAlert = fixed(0xFFFFFF)
    static let paper = dynamic(light: 0xF7FCFB, dark: 0x061518)
    /// Quiet fill for controls on paper.
    static let paperControl = dynamic(light: 0xEEF3F3, dark: 0x14272B)
    /// The in-range band of the record.
    static let band = dynamic(light: 0xD8F0EB, dark: 0x103036)
    /// Recessed tracks on the settings field (switch housing, wheel).
    static let groundDeep = dynamic(light: 0xD3EBE6, dark: 0x123138)

    // The water.
    static let dropCalm = dynamic(light: 0x00B8A2, dark: 0x2ADBC4)
    static let dropHeavy = fixed(0xF2A33A)
    static let dropAlert = fixed(0xFFB4A3)
    static let dropAsleep = dynamic(light: 0xA7BCBE, dark: 0x57707A)

    // Fixed colors of objects that keep their look in both modes.
    static let tagFill = fixed(0xFFFFFF)
    static let tagInk = fixed(0x0C2F36)
    static let outline = fixed(0x0C2F36)

    /// Record grid, level 0 (hardly any) to 3 (a lot).
    static let grid: [Color] = [fixed(0xD8F0EB), fixed(0x7FD3C6), fixed(0xF2A33A), fixed(0xD4492F)]

    static func grid(level: Int) -> Color {
        grid[min(grid.count - 1, max(0, level))]
    }

    static func fixed(_ hex: UInt32) -> Color {
        Color(uiColor: uiColor(hex))
    }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        let lightColor = uiColor(light)
        let darkColor = uiColor(dark)
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? darkColor : lightColor
        })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
