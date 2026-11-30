import SwiftUI
import Testing
import UIKit
@testable import bi

struct ThemeTests {
    @Test func hexSplitsIntoChannels() {
        let color = RGB(hex: 0x14261C)
        #expect(color.red == 20.0 / 255)
        #expect(color.green == 38.0 / 255)
        #expect(color.blue == 28.0 / 255)
    }

    @Test func whiteAndBlackAreTheExtremes() {
        #expect(RGB(hex: 0xFFFFFF) == RGB(hex: 0x00FFFFFF))
        #expect(RGB(hex: 0x000000).red == 0)
        #expect(RGB(hex: 0xFFFFFF).blue == 1)
    }

    /// SwiftUI asks for a color from background threads during animations; that used to crash.
    @Test func aThemeColorResolvesOffTheMainThread() async {
        let background = Theme.background
        let isDark = await Task.detached {
            let color = UIColor(background).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
            var white: CGFloat = 0
            color.getWhite(&white, alpha: nil)
            return white < 0.5
        }.value
        #expect(isDark)
    }
}
