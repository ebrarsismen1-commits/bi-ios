import SwiftUI

/// Chooses between the auth screens and the app, from the session alone.
struct RootView: View {
    let session: SessionModel?

    var body: some View {
        Group {
            switch session?.state {
            case .signedOut:
                SignInView()
            case .needsEmailVerification(let email):
                VerifyEmailView(email: email)
            case .signedIn:
                tabs
            case nil:
                ContentUnavailableView(
                    "bi’ is not set up yet",
                    systemImage: "wrench.and.screwdriver",
                    description: Text("This build has no Firebase configuration.")
                )
            }
        }
        .environment(session)
    }

    /// The three places in the app. Anything new goes inside one of these.
    private var tabs: some View {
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
    RootView(session: SessionModel(client: PreviewAuthClient(
        currentUser: AuthUser(id: "preview", email: "you@example.com", isEmailVerified: true)
    )))
}
