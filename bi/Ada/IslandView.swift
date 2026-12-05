import SwiftUI

/// The wellness island, drawn from shapes and SF Symbols until real artwork exists.
/// `items` is how many rewards stand on it: spring, flowers, spa, hammock.
struct IslandView: View {
    let items: Int
    var height: CGFloat = 236
    var showsSky = true

    private struct Piece {
        let symbol: String
        let color: Color
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat
    }

    /// Positions are fractions of the drawing's width and height, measured from its center.
    private let pieces = [
        Piece(symbol: "drop.fill", color: Color(hex: 0x7CC4D4), x: -0.05, y: 0.16, size: 0.16),
        Piece(symbol: "camera.macro", color: Theme.pink, x: 0.02, y: 0.30, size: 0.13),
        Piece(symbol: "sparkles", color: Color.white, x: 0.20, y: 0.06, size: 0.16),
        Piece(symbol: "moon.stars.fill", color: Theme.fuchsia, x: 0.27, y: 0.26, size: 0.14),
    ]

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            ZStack {
                if showsSky {
                    Theme.sky
                    Circle().fill(Theme.pink).frame(width: height * 0.18).offset(x: width * 0.36, y: -height * 0.32)
                }
                Ellipse().fill(showsSky ? Theme.sea : Theme.tealDark)
                    .frame(width: width * 0.96, height: height * 0.48).offset(y: height * 0.24)
                Ellipse().fill(Theme.sand)
                    .frame(width: width * 0.90, height: height * 0.46).offset(y: height * 0.21)
                Ellipse().fill(Theme.grass)
                    .frame(width: width * 0.83, height: height * 0.42).offset(y: height * 0.17)
                Image(systemName: "house.fill").font(.system(size: height * 0.22))
                    .foregroundStyle(Theme.fuchsia).offset(x: -width * 0.25, y: height * 0.02)
                Image(systemName: "tree.fill").font(.system(size: height * 0.22))
                    .foregroundStyle(Theme.teal).offset(x: -width * 0.06, y: -height * 0.04)
                ForEach(0..<min(max(items, 0), pieces.count), id: \.self) { index in
                    let piece = pieces[index]
                    Image(systemName: piece.symbol).font(.system(size: height * piece.size))
                        .foregroundStyle(piece.color)
                        .offset(x: width * piece.x, y: height * piece.y)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: width, height: height)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: showsSky ? 24 : 0))
        .animation(.spring(duration: 0.4), value: items)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Wellness adan, \(min(max(items, 0), pieces.count)) köşe açık")
    }
}
