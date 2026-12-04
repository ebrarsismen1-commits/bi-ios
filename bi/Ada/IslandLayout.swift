import Foundation

/// One owned piece standing on the island drawing. Positions and sizes are fractions of the drawing.
nonisolated struct IslandPlacement: Equatable, Identifiable, Sendable {
    /// The spot it stands on; stable while the piece stays.
    let id: Int
    let itemID: String
    /// Where its foot is: 0 is the left or top edge, 1 the right or bottom.
    let x: Double
    let y: Double
    /// Its width against the drawing's width.
    let width: Double
}

/// Puts what the person owns on the island. The same pieces always land on the same spots.
nonisolated enum IslandLayout {
    /// Spots on the grass, the most central first. Buildings take the first ones.
    static let spots: [(x: Double, y: Double)] = [
        (0.50, 0.44), (0.38, 0.36), (0.63, 0.36), (0.44, 0.57), (0.61, 0.54), (0.52, 0.29), (0.72, 0.45),
        (0.33, 0.46), (0.56, 0.62), (0.68, 0.58), (0.45, 0.25), (0.60, 0.23), (0.30, 0.35), (0.76, 0.35),
        (0.40, 0.47), (0.55, 0.51), (0.66, 0.43), (0.48, 0.35), (0.36, 0.58), (0.72, 0.27),
    ]

    /// Buildings are the largest, trees and fountains in between, the rest small.
    static func width(of item: AdaItem) -> Double {
        if item.isUnique { return 0.24 }
        return item.price >= 200 ? 0.16 : 0.11
    }

    /// One placement per owned piece, largest first, until the spots run out.
    /// The result is ordered back to front, so nearer pieces are drawn over farther ones.
    static func placements(owned: [(item: AdaItem, count: Int)]) -> [IslandPlacement] {
        let pieces = owned
            .sorted { ($0.item.isUnique ? 1 : 0, $0.item.price, $1.item.id) > ($1.item.isUnique ? 1 : 0, $1.item.price, $0.item.id) }
            .flatMap { entry in Array(repeating: entry.item, count: entry.count) }
        return zip(spots.indices, pieces)
            .map { index, item in
                IslandPlacement(id: index, itemID: item.id, x: spots[index].x, y: spots[index].y, width: width(of: item))
            }
            .sorted { ($0.y, $0.id) < ($1.y, $1.id) }
    }
}
