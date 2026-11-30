import SwiftUI

@main
struct BiApp: App {
    /// Nil only when a release build has no Firebase configuration (see `FirebaseSetup`).
    @State private var session = FirebaseSetup.makeAuthClient().map { SessionModel(client: $0) }

    var body: some Scene {
        WindowGroup {
            RootView(session: session)
        }
    }
}
