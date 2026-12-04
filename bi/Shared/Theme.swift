import SwiftUI
import CoreText
import UIKit

/// A color written as 0xRRGGBB, split into its channels.
nonisolated struct RGB: Equatable, Sendable {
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
    /// SwiftUI resolves colors off the main thread too (during animations), so nothing here may be tied to it.
    nonisolated init(light: UInt32, dark: UInt32, lightOpacity: Double = 1, darkOpacity: Double = 1) {
        let lightColor = RGB(hex: light).uiColor.withAlphaComponent(lightOpacity)
        let darkColor = RGB(hex: dark).uiColor.withAlphaComponent(darkOpacity)
        self.init(uiColor: UIColor { @Sendable traits in
            traits.userInterfaceStyle == .dark ? darkColor : lightColor
        })
    }
}

/// bi’ design tokens. Views read colors, sizes and fonts from here; no raw values elsewhere.
enum Theme {
    static let background = Color(light: 0xF8F7F3, dark: 0x121110)
    /// Cards and fields: white with a hairline. A fill shows only where something is selected.
    static let surface = Color(light: 0xFFFFFF, dark: 0x1B1A18)
    static let surfaceSelected = Color(light: 0xEFE6D8, dark: 0x262421)
    static let hairline = Color(light: 0x28241E, dark: 0xFFFAF0, lightOpacity: 0.08, darkOpacity: 0.13)
    static let textPrimary = Color(light: 0x2A2721, dark: 0xECE8E1)
    static let textSecondary = Color(light: 0x6E685E, dark: 0xB3ADA3)
    static let textMuted = Color(light: 0x8B857A, dark: 0x8C867C)
    static let primary = Color(light: 0x14261C, dark: 0xF1EDE6)
    static let onPrimary = Color(light: 0xFBF7F0, dark: 0x1A1917)
    static let accent = Color(light: 0xC9744F, dark: 0xDE8B66)
    /// The accent, dark enough for small text.
    static let textAccent = Color(light: 0xA65A38, dark: 0xE9A283)
    static let accentSoft = Color(light: 0xFBEFE4, dark: 0x2B211B)
    static let success = Color(light: 0x5F9C84, dark: 0x7CC4A3)
    static let sage = Color(light: 0xA3B18A, dark: 0x8FB09A)
    static let sun = Color(light: 0xE6B450, dark: 0xE6B450)
    static let water = Color(light: 0x8EC5D6, dark: 0x3F7F95)
    static let error = Color(light: 0xB4533A, dark: 0xE5806A)
    static let errorSoft = Color(light: 0xC9744F, dark: 0xDE8B66, lightOpacity: 0.13, darkOpacity: 0.16)
    /// Behind an illustration. The drawings carry this cream themselves, in both schemes.
    static let illustration = Color(light: 0xF5F3EA, dark: 0xF5F3EA)

    /// The color of one kind of record: `ink` for its symbol and marks, `soft` for the ground behind them.
    struct Tint: Sendable {
        let ink: Color
        let soft: Color

        static let accent = Tint(ink: Theme.textAccent, soft: Theme.accentSoft)
        static let sage = Tint(ink: Color(light: 0x56704A, dark: 0xA9C3A0), soft: Color(light: 0xEBF0E3, dark: 0x1F2620))
        static let water = Tint(ink: Color(light: 0x3A7A90, dark: 0x8EC5D6), soft: Color(light: 0xE4F1F5, dark: 0x17272D))
        static let sun = Tint(ink: Color(light: 0x96690F, dark: 0xE6B450), soft: Color(light: 0xFBF1DA, dark: 0x2C2516))
    }

    enum Space {
        static let xSmall: CGFloat = 4
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let xLarge: CGFloat = 32
        static let xxLarge: CGFloat = 48
    }

    enum Radius {
        static let small: CGFloat = 10
        static let control: CGFloat = 14
        static let card: CGFloat = 18
        static let large: CGFloat = 24
    }

    enum Size {
        /// Height of text fields and filled buttons.
        static let control: CGFloat = 54
        /// Height of a button inside a card, and the smallest thing a finger should have to hit.
        static let compactControl: CGFloat = 44
        /// Side of the ring that shows how much of today is logged.
        static let ring: CGFloat = 56
        /// Side of a small drawing in a row of them.
        static let thumbnail: CGFloat = 72
        /// Height of the drawing on a shop card.
        static let artwork: CGFloat = 104
        /// Height of an illustration at the top of a screen.
        static let hero: CGFloat = 240
    }

    /// Headings are set in Newsreader; everything else is the system font.
    /// Every size follows Dynamic Type.
    enum Typeface {
        static let display = Font.custom(Name.regular, size: 40, relativeTo: .largeTitle)
        static let title = Font.custom(Name.regular, size: 32, relativeTo: .title)
        static let heading = Font.custom(Name.regular, size: 22, relativeTo: .title2)
        static let quote = Font.custom(Name.italic, size: 18, relativeTo: .body)
        static let wordmark = Font.custom(Name.medium, size: 40, relativeTo: .largeTitle)
        static let label = Font.body.weight(.medium)
        static let eyebrow = Font.caption.weight(.medium)
        /// Letter spacing of an eyebrow line.
        static let eyebrowTracking: CGFloat = 1.6

        enum Name {
            static let regular = "Newsreader-Regular"
            static let italic = "Newsreader-Italic"
            static let medium = "Newsreader-Medium"
            static let all = [regular, italic, medium]
        }
    }

    /// Makes the bundled fonts available. Call once, before the first view is drawn.
    static func registerFonts(in bundle: Bundle = .main) {
        for name in Typeface.Name.all {
            guard let url = bundle.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
