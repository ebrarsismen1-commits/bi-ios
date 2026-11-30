import SwiftUI

struct SignInView: View {
    @Environment(SessionModel.self) private var session
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        NavigationStack {
            AuthScreen(title: "Welcome back.", subtitle: Text("Pick up right where you left off.")) {
                AuthField(title: "Email", prompt: Text(verbatim: "you@example.com"), text: $email, kind: .email)
                AuthField(title: "Password", text: $password, kind: .password)
                    .onSubmit(submit)
                NoticeText(notice: session.notice)
                PrimaryButton(title: "Sign in", isBusy: session.isBusy, action: submit)
                NavigationLink("Create an account") {
                    CreateAccountView()
                }
                .font(.headline)
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity)
            }
        }
        .tint(Theme.primary)
    }

    private func submit() {
        Task { await session.signIn(email: email, password: password) }
    }
}

#Preview {
    SignInView()
        .environment(SessionModel(client: PreviewAuthClient()))
}
