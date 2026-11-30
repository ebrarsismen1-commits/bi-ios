import SwiftUI

struct CreateAccountView: View {
    @Environment(SessionModel.self) private var session
    @Binding var path: [AuthRoute]
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        AuthScreen(eyebrow: "Sign up", title: "Create your account", subtitle: Text("We’ll send a link to verify your email.")) {
            NoticeText(notice: session.notice)
            AuthField(title: "Email", prompt: Text(verbatim: "you@example.com"), text: $email, kind: .email)
            AuthField(title: "Password", prompt: Text("At least 8 characters"), text: $password, kind: .newPassword)
                .onSubmit(submit)
            PrimaryButton(title: "Create account", isBusy: session.isBusy, action: submit)
            TextButton(title: "I already have an account") { path = [.signIn] }
                .frame(maxWidth: .infinity)
            Text("By continuing, you agree to bi’s Terms and Privacy Policy.")
                .font(.footnote)
                .foregroundStyle(Theme.textMuted)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
        // A message from another form does not belong on this one.
        .onAppear { session.notice = nil }
    }

    private func submit() {
        Task { await session.createAccount(email: email, password: password) }
    }
}

#Preview {
    NavigationStack {
        CreateAccountView(path: .constant([]))
    }
    .environment(SessionModel(client: PreviewAuthClient()))
}
