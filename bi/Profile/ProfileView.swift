import SwiftUI

struct ProfileView: View {
    @Environment(SessionModel.self) private var session

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    private var email: String {
        if case .signedIn(let user) = session.state { user.email ?? "" } else { "" }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Email", value: email)
                    LabeledContent("Version", value: version)
                }
                Section {
                    Button("Sign out") {
                        session.signOut()
                    }
                    .foregroundStyle(Theme.error)
                }
            }
            .navigationTitle("You")
        }
    }
}

#Preview {
    ProfileView()
        .environment(SessionModel(client: PreviewAuthClient(
            currentUser: AuthUser(id: "preview", email: "you@example.com", isEmailVerified: true)
        )))
}
