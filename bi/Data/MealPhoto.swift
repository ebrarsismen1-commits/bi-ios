import UIKit

/// A meal photo made small enough to send: at most 1024 points on the long side, as a JPEG.
/// Plenty to tell lentil soup from rice, and far under the server's limit.
nonisolated enum MealPhoto {
    static let maxSide: CGFloat = 1024

    static func jpeg(_ image: UIImage, maxSide: CGFloat = maxSide, quality: CGFloat = 0.7) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        // Drawing also applies the photo's orientation, so the server sees it upright.
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}
