import SwiftUI

struct CreateAccountView: View {
    @Environment(SessionModel.self) private var session
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        AuthScreen(title: "Create your account", subtitle: Text("We’ll send a link to verify your email.")) {
            AuthField(title: "Email", prompt: Text(verbatim: "you@example.com"), text: $email, kind: .email)
            AuthField(title: "Password", prompt: Text("At least 8 characters"), text: $password, kind: .newPassword)
                .onSubmit(submit)
            NoticeText(notice: session.notice)
            PrimaryButton(title: "Create account", isBusy: session.isBusy, action: submit)
            Text("By continuing, you agree to bi’s Terms and Privacy Policy.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
        // A message from the sign-in form does not belong on this one, or the other way round.
        .onAppear { session.notice = nil }
        .onDisappear { session.notice = nil }
    }

    private func submit() {
        Task { await session.createAccount(email: email, password: password) }
    }
}

#Preview {
    NavigationStack {
        CreateAccountView()
    }
    .environment(SessionModel(client: PreviewAuthClient()))
}
