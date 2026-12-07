import Foundation

/// The pages App Review asks for next to a subscription.
nonisolated enum Legal {
    /// Apple's standard licence agreement, used as bi's terms of use.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// `backend/hosting/gizlilik.html` on Firebase Hosting.
    static let privacy = URL(string: "https://bi--wellness.web.app/gizlilik")!
    /// The explicit consent text on the same page.
    static let consent = URL(string: "https://bi--wellness.web.app/gizlilik#riza")!
}
