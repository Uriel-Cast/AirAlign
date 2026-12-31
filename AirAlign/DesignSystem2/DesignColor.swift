// Color tokens of AirAlign 2.0, DESIGN section 10. Light and dark values.

import SwiftUI
import UIKit

nonisolated enum AppColor {
    static let sky = dynamic(light: 0xC9DDEA, dark: 0x0B1420)
    static let ground = dynamic(light: 0x17324D, dark: 0x32679A)
    static let groundAlert = dynamic(light: 0xB93D0B, dark: 0xB4440F)
    static let skyOff = dynamic(light: 0xD5D5D0, dark: 0x16161A)
    static let groundOff = dynamic(light: 0x4C4C47, dark: 0x62625C)
    /// Wings, countdown, "on".
    static let ref = fixed(0xFFC531)
    static let wingOff = fixed(0xA9A9A2)
    /// Text on sky and paper.
    static let ink = dynamic(light: 0x000000, dark: 0xFFFFFF)
    /// Secondary text on paper.
    static let inkSecondary = dynamic(light: 0x333333, dark: 0xC7C7CC)
    /// Text on any ground.
    static let onGround = fixed(0xFFFFFF)
    static let paper = dynamic(light: 0xFFFFFF, dark: 0x000000)
    /// Quiet fill for controls on paper.
    static let paperControl = dynamic(light: 0xEEEEF0, dark: 0x1C1C1E)
    /// The in-range band of the record.
    static let band = dynamic(light: 0xDCEAF3, dark: 0x14283B)
    /// Recessed tracks on the settings ground (rocker housing, wheel).
    static let groundDeep = fixed(0x0B1C2D)

    // Fixed colors of objects that keep their look in both modes.
    static let tagFill = fixed(0xFFFFFF)
    static let tagInk = fixed(0x000000)
    static let outline = fixed(0x000000)

    /// Record grid, level 0 (hardly any) to 3 (a lot).
    static let grid: [Color] = [fixed(0xDCEAF3), fixed(0x9FBFD6), fixed(0xE8A27E), fixed(0xB93D0B)]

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
