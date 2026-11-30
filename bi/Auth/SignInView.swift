import SwiftUI

struct SignInView: View {
    @Environment(SessionModel.self) private var session
    @Binding var path: [AuthRoute]
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        AuthScreen(eyebrow: "Sign in", title: "Welcome back.", subtitle: Text("Pick up right where you left off.")) {
            NoticeText(notice: session.notice)
            AuthField(title: "Email", prompt: Text(verbatim: "you@example.com"), text: $email, kind: .email)
            AuthField(title: "Password", text: $password, kind: .password)
                .onSubmit(submit)
            TextButton(title: "Forgot your password?", color: Theme.textAccent) {
                path.append(.forgotPassword(email: email))
            }
            PrimaryButton(title: "Sign in", isBusy: session.isBusy, action: submit)
            TextButton(title: "Create an account") { path = [.createAccount] }
                .frame(maxWidth: .infinity)
        }
        // A message from another form does not belong on this one.
        .onAppear { session.notice = nil }
    }

    private func submit() {
        Task { await session.signIn(email: email, password: password) }
    }
}

#Preview {
    NavigationStack {
        SignInView(path: .constant([]))
    }
    .environment(SessionModel(client: PreviewAuthClient()))
}
