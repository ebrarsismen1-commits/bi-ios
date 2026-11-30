import SwiftUI

@main
struct BiApp: App {
    /// Nil only when a release build has no Firebase configuration (see `FirebaseSetup`).
    @State private var session: SessionModel?
    private let backend: Backend?

    init() {
        Theme.registerFonts()
        let firebase = FirebaseSetup.make()
        backend = firebase?.backend
        _session = State(initialValue: firebase.map { SessionModel(client: $0.auth) })
    }

    var body: some Scene {
        WindowGroup {
            RootView(session: session, backend: backend)
        }
    }
}
