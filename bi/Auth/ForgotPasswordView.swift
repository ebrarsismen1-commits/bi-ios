import SwiftUI

/// Asks for a reset link. The answer is the same whether or not the email has an account.
struct ForgotPasswordView: View {
    @Environment(SessionModel.self) private var session
    @Binding var path: [AuthRoute]
    @State var email: String

    private var isSent: Bool { session.notice == .resetSent }

    var body: some View {
        AuthScreen(
            eyebrow: "Reset password",
            title: "Forgot your password?",
            subtitle: Text("Enter your email and we’ll send you a link to choose a new one.")
        ) {
            NoticeText(notice: session.notice)
            AuthField(title: "Email", prompt: Text(verbatim: "you@example.com"), text: $email, kind: .email)
                .onSubmit(submit)
                .disabled(isSent)
            if isSent {
                PrimaryButton(title: "Back to sign in", isBusy: false) { path = [.signIn] }
            } else {
                PrimaryButton(title: "Send reset link", isBusy: session.isBusy, action: submit)
                TextButton(title: "Back to sign in") { path = [.signIn] }
                    .frame(maxWidth: .infinity)
            }
        }
        .onAppear { session.notice = nil }
    }

    private func submit() {
        Task { await session.sendPasswordReset(email: email) }
    }
}

#Preview {
    NavigationStack {
        ForgotPasswordView(path: .constant([]), email: "")
    }
    .environment(SessionModel(client: PreviewAuthClient()))
}
