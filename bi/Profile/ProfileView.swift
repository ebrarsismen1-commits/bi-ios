import SwiftUI

/// The "You" tab: name, consent, sign out and deleting the account.
struct ProfileView: View {
    @Environment(SessionModel.self) private var session
    @Environment(AccountModel.self) private var account
    @State private var name = ""
    @State private var password = ""
    @State private var isConfirmingWithdrawal = false
    @State private var isConfirmingDeletion = false

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Your name", text: $name)
                        .textContentType(.name)
                        .submitLabel(.done)
                        .onSubmit(saveName)
                    if name.trimmingCharacters(in: .whitespacesAndNewlines) != (account.profile.displayName ?? "") {
                        Button("Save", action: saveName)
                            .disabled(account.isBusy)
                    }
                    LabeledContent("Email", value: account.user.email ?? "")
                    LabeledContent("Version", value: version)
                }
                .listRowBackground(Theme.surface)

                Section {
                    Button("Withdraw consent") {
                        isConfirmingWithdrawal = true
                    }
                } header: {
                    Text("Consent")
                } footer: {
                    Text("You agreed to bi’ processing your health data. Withdrawing closes the app until you agree again; nothing is deleted.")
                }
                .listRowBackground(Theme.surface)

                Section {
                    Button("Sign out") {
                        session.signOut()
                    }
                    Button("Delete account", role: .destructive) {
                        password = ""
                        isConfirmingDeletion = true
                    }
                    .foregroundStyle(Theme.error)
                } footer: {
                    if account.deleteFailed {
                        Text("Your account could not be deleted. It is safe to try again.")
                            .foregroundStyle(Theme.error)
                    } else if account.saveFailed {
                        Text("Could not save. Check your connection and try again.")
                            .foregroundStyle(Theme.error)
                    } else if let notice = session.notice {
                        Text(notice.text)
                            .foregroundStyle(Theme.error)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .tint(Theme.accent)
            .navigationTitle("You")
            .onAppear { name = account.profile.displayName ?? "" }
            .confirmationDialog("Withdraw consent?", isPresented: $isConfirmingWithdrawal, titleVisibility: .visible) {
                Button("Withdraw consent", role: .destructive) {
                    Task { await account.withdrawConsent() }
                }
            }
            .alert("Delete account", isPresented: $isConfirmingDeletion) {
                SecureField("Password", text: $password)
                Button("Delete", role: .destructive, action: deleteAccount)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes your account and everything you logged. Enter your password to confirm.")
            }
        }
    }

    private func saveName() {
        Task { await account.saveName(name) }
    }

    private func deleteAccount() {
        Task {
            guard await session.confirmPassword(password) else { return }
            if await account.deleteAccount() {
                session.signOut()
            }
        }
    }
}
