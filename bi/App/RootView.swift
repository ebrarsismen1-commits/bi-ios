import SwiftUI

/// The three places in the app. Anything new goes inside one of these.
struct RootView: View {
    var body: some View {
        TabView {
            Tab("Today", systemImage: "sun.max") {
                TodayView()
            }
            Tab("Ada", systemImage: "leaf") {
                AdaView()
            }
            Tab("You", systemImage: "person") {
                ProfileView()
            }
        }
        .tint(Theme.primary)
    }
}

#Preview {
    RootView()
}
