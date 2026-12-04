import SwiftUI

/// The drawing of a piece, bundled as `Ada-<itemId>`.
struct AdaArt: View {
    let itemID: String

    var body: some View {
        Image("Ada-\(itemID)")
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}

/// The island with every owned piece standing on it.
struct IslandView: View {
    let placements: [IslandPlacement]

    /// The drawing is three wide by two high.
    private static let aspect: CGFloat = 3 / 2
    /// A piece's foot sits this far below the middle of its drawing.
    private static let footOffset: CGFloat = 0.3

    var body: some View {
        Image("Ada-island")
            .resizable()
            .aspectRatio(Self.aspect, contentMode: .fit)
            .overlay {
                GeometryReader { geometry in
                    ForEach(placements) { placement in
                        let side = geometry.size.width * placement.width
                        AdaArt(itemID: placement.itemID)
                            .frame(width: side, height: side)
                            .position(
                                x: geometry.size.width * placement.x,
                                y: geometry.size.height * placement.y - side * Self.footOffset
                            )
                            .transition(.scale(scale: 0.4, anchor: .bottom).combined(with: .opacity))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large))
            .animation(.spring(duration: 0.5, bounce: 0.35), value: placements)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your island, \(placements.count) pieces")
    }
}
