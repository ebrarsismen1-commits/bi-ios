import SwiftUI

/// Every color and type size comes from here. The app is light only for now.
enum Theme {
    static let teal = Color(hex: 0x08646A)
    static let tealDark = Color(hex: 0x064E53)
    static let tealSoft = Color(hex: 0xC9F1F0)
    static let turquoise = Color(hex: 0x2EC4C6)
    static let ground = Color(hex: 0xF1FBFB)
    static let ink = Color(hex: 0x18221C)
    static let muted = Color(hex: 0x4A5F61)
    static let line = Color(hex: 0xC7E1E1)
    static let hairline = Color(hex: 0xD9ECEC)
    static let fuchsia = Color(hex: 0xC2188F)
    static let pink = Color(hex: 0xFF8AD1)
    static let pinkSoft = Color(hex: 0xFFD6EF)
    static let onTeal = Color(hex: 0xDDF4F4)

    static let sky = Color(hex: 0xBFE0E6)
    static let sea = Color(hex: 0xA9D3DB)
    static let sand = Color(hex: 0xF3DDB3)
    static let grass = Color(hex: 0x8CCB7A)

    static let avatars = [teal, fuchsia, turquoise, pink, Color(hex: 0xE6D9F2)]

    /// The initial on an avatar: white on the two dark colors, ink on the light ones.
    static func onAvatar(_ index: Int) -> Color { index < 2 ? .white : ink }

    /// Headings. The design uses Bricolage Grotesque; until the font files are added this is
    /// the system rounded face.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    /// Every text and symbol size the screens use, smallest first.
    enum TextSize: CGFloat {
        case caption = 12, footnote = 13, label = 14, body = 15, callout = 16, headline = 17
        case title = 20, symbol = 22, symbolLarge = 24, symbolXL = 26
    }

    /// Body text and SF Symbols. Views take their size from here, never a number.
    static func text(_ size: TextSize, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size.rawValue, weight: weight)
    }
}

nonisolated extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
