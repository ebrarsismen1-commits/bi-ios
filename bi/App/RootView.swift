import SwiftUI

/// Chooses between the auth screens and the app, from the session alone.
struct RootView: View {
    let session: SessionModel?
    let backend: Backend?

    var body: some View {
        Group {
            switch (session?.state, backend) {
            case (.signedOut, _):
                WelcomeView()
            case (.needsEmailVerification(let email), _):
                VerifyEmailView(email: email)
            case (.signedIn(let user), let backend?):
                SignedInView(user: user, backend: backend)
                    .id(user.id)
            default:
                ContentUnavailableView(
                    "bi’ is not set up yet",
                    systemImage: "wrench.and.screwdriver",
                    description: Text("This build has no Firebase configuration.")
                )
            }
        }
        .environment(session)
    }
}
