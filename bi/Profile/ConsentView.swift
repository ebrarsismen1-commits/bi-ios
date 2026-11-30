import SwiftUI

/// Explicit consent to processing health data. Shown before anything can be logged.
struct ConsentView: View {
    @Environment(AccountModel.self) private var account
    @Environment(SessionModel.self) private var session

    var body: some View {
        AuthScreen(title: "Your consent", subtitle: Text("bi’ works with your own records. Know what you agree to.")) {
            VStack(alignment: .leading, spacing: Theme.Space.small) {
                Text("Processing my health data (required)")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Text("I explicitly consent to bi’ processing my sleep, mood, energy, stress, water and meal data to show me summaries and suggestions.")
                    .font(.body)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(Theme.Space.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
            .overlay { RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Theme.hairline) }
            Text("You can withdraw it at any time in the You tab.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
            if account.saveFailed {
                MessageBox(text: "Could not save. Check your connection and try again.")
            }
            PrimaryButton(title: "I agree, continue", isBusy: account.isBusy) {
                Task { await account.giveConsent() }
            }
            TextButton(title: "Sign out", color: Theme.textSecondary) {
                session.signOut()
            }
            .frame(maxWidth: .infinity)
        }
    }
}
