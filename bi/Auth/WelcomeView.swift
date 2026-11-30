import SwiftUI

/// The first thing a signed-out person sees, and the root of the auth screens.
struct WelcomeView: View {
    @State private var path: [AuthRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.large) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: "bi’")
                            .font(Theme.Typeface.wordmark)
                            .foregroundStyle(Theme.primary)
                        Spacer()
                        Eyebrow(text: "At your own pace", color: Theme.textSecondary)
                    }
                    Illustration(name: "Illustration-welcome", label: "A simple illustration of sunshine, a winding path and a plant")
                    VStack(alignment: .leading, spacing: Theme.Space.medium) {
                        Text("A more intelligent you.")
                            .font(Theme.Typeface.display)
                            .foregroundStyle(Theme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text("bi’ learns how your sleep, mood, energy and meals connect, based on your own patterns. Every field is optional, and there is no judgment.")
                            .font(.body)
                            .lineSpacing(Theme.Space.xSmall)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .padding(Theme.Space.large)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: Theme.Space.small) {
                    Button("Get started") { path = [.createAccount] }
                        .buttonStyle(.pill(.primary))
                    Button("I already have an account") { path = [.signIn] }
                        .buttonStyle(.pill(.secondary))
                }
                .padding(.horizontal, Theme.Space.large)
                .padding(.vertical, Theme.Space.medium)
                .background(Theme.background)
            }
            .background(Theme.background)
            .navigationDestination(for: AuthRoute.self) { route in
                switch route {
                case .signIn: SignInView(path: $path)
                case .createAccount: CreateAccountView(path: $path)
                case .forgotPassword(let email): ForgotPasswordView(path: $path, email: email)
                }
            }
        }
        .tint(Theme.primary)
    }
}

#Preview {
    WelcomeView()
        .environment(SessionModel(client: PreviewAuthClient()))
}
