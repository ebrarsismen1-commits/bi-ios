import SwiftUI

/// Shown while an account exists but its email is not verified yet.
struct VerifyEmailView: View {
    @Environment(SessionModel.self) private var session
    let email: String?

    var body: some View {
        AuthScreen(eyebrow: "Email", title: "Verify your email.", subtitle: Text("Open the email link before using your account.")) {
            if let email {
                Text(verbatim: email)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
            }
            Text("Check your inbox and spam folder.")
                .font(.body)
                .foregroundStyle(Theme.textSecondary)
            NoticeText(notice: session.notice)
            PrimaryButton(title: "I verified, continue", isBusy: session.isBusy) {
                Task { await session.confirmVerification() }
            }
            VStack(spacing: Theme.Space.xSmall) {
                TextButton(title: "Resend email", color: Theme.textAccent) {
                    Task { await session.resendVerification() }
                }
                .disabled(session.isBusy)
                TextButton(title: "Sign out", color: Theme.textSecondary) {
                    session.signOut()
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

#Preview {
    VerifyEmailView(email: "you@example.com")
        .environment(SessionModel(client: PreviewAuthClient()))
}
