import SwiftUI
import UIKit

/// A color written as 0xRRGGBB, split into its channels.
struct RGB: Equatable {
    let red: Double
    let green: Double
    let blue: Double

    init(hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    var uiColor: UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: 1)
    }
}

extension Color {
    /// A color that follows the system light/dark setting.
    init(light: UInt32, dark: UInt32) {
        let lightColor = RGB(hex: light).uiColor
        let darkColor = RGB(hex: dark).uiColor
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? darkColor : lightColor
        })
    }
}

/// bi’ design tokens. Views read colors and sizes from here; no raw hex values elsewhere.
enum Theme {
    static let background = Color(light: 0xFFFFFF, dark: 0x121110)
    static let surface = Color(light: 0xF6F6F4, dark: 0x1B1A18)
    static let textPrimary = Color(light: 0x2A2721, dark: 0xECE8E1)
    static let textSecondary = Color(light: 0x6E685E, dark: 0xB3ADA3)
    static let primary = Color(light: 0x14261C, dark: 0xF1EDE6)
    static let onPrimary = Color(light: 0xFBF7F0, dark: 0x1A1917)
    static let accent = Color(light: 0xC9744F, dark: 0xDE8B66)
    static let success = Color(light: 0x5F9C84, dark: 0x7CC4A3)
    static let water = Color(light: 0x8EC5D6, dark: 0x3F7F95)
    static let error = Color(light: 0xB4533A, dark: 0xE5806A)

    enum Space {
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
    }

    enum Radius {
        static let card: CGFloat = 18
        static let control: CGFloat = 14
    }

    enum Size {
        /// Height of text fields and filled buttons.
        static let control: CGFloat = 52
    }
}
