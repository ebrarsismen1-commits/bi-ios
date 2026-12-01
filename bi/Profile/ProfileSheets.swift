import SwiftUI

/// The shared frame of the sheets opened from the You tab: a title, a way out,
/// the content, and the action pinned to the bottom with what went wrong above it.
private struct ProfileSheetFrame<Content: View, Footer: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    @Environment(AccountModel.self) private var account
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                HStack(alignment: .top, spacing: Theme.Space.medium) {
                    Text(title)
                        .font(Theme.Typeface.title)
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(minWidth: 44, minHeight: 44)
                            .background(Theme.surface, in: Circle())
                            .overlay { Circle().strokeBorder(Theme.hairline) }
                    }
                    .accessibilityLabel("Close")
                    .disabled(account.isBusy)
                }
                content
            }
            .padding(Theme.Space.large)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Space.small) {
                if account.saveFailed {
                    MessageBox(text: "Could not save. Check your connection and try again.")
                }
                footer
            }
            .padding(.horizontal, Theme.Space.large)
            .padding(.vertical, Theme.Space.medium)
            .background(Theme.background)
        }
        .background(Theme.background)
        .presentationBackground(Theme.background)
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(account.isBusy)
        .onAppear { account.saveFailed = false }
    }
}

/// The save button of a sheet, dimmed while there is nothing valid to save.
private struct SaveButton: View {
    let isEnabled: Bool
    let action: () -> Void
    @Environment(AccountModel.self) private var account

    var body: some View {
        PrimaryButton(title: "Save", isBusy: account.isBusy, action: action)
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.4)
    }
}

/// Changes the name. An empty name cannot be saved.
struct NameSheet: View {
    @Environment(AccountModel.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @FocusState private var isFocused: Bool

    private var canSave: Bool { ProfileRules.name(name) != nil }

    var body: some View {
        ProfileSheetFrame(title: "Edit your name") {
            VStack(alignment: .leading, spacing: Theme.Space.small) {
                Text("Name")
                    .font(Theme.Typeface.eyebrow)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
                TextField("Your name", text: $name)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .focused($isFocused)
                    .onSubmit(save)
                    .font(Theme.Typeface.heading)
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, Theme.Space.medium)
                    .frame(minHeight: Theme.Size.control)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Radius.control)
                            .strokeBorder(isFocused ? Theme.textSecondary : Theme.hairline)
                    }
                    .accessibilityLabel("Name")
                if !canSave {
                    Text("Enter a name to save.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        } footer: {
            SaveButton(isEnabled: canSave, action: save)
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            name = account.profile.displayName ?? ""
            isFocused = true
        }
        .onChange(of: name) { _, new in
            if new.count > ProfileRules.maxNameLength { name = String(new.prefix(ProfileRules.maxNameLength)) }
        }
    }

    private func save() {
        guard canSave, !account.isBusy else { return }
        isFocused = false
        Task {
            if await account.saveName(name) { dismiss() }
        }
    }
}

/// Changes what to focus on (any number, at least one) and the one goal.
struct GoalsSheet: View {
    @Environment(AccountModel.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var draft = PreferencesDraft()

    var body: some View {
        ProfileSheetFrame(title: "My goals") {
            section(eyebrow: "Interests", hint: "Choose at least one.") {
                ForEach(Interest.allCases, id: \.self) { interest in
                    OptionRow(title: interest.title, isSelected: draft.interests.contains(interest)) {
                        draft.toggle(interest)
                    }
                }
            }
            section(eyebrow: "Your goal", hint: "Pick one. You can change it anytime.") {
                ForEach(PrimaryGoal.allCases, id: \.self) { goal in
                    OptionRow(title: goal.title, isSelected: draft.goal == goal) {
                        draft.goal = goal
                    }
                }
            }
        } footer: {
            SaveButton(isEnabled: draft.isValid, action: save)
        }
        .onAppear { draft = PreferencesDraft(profile: account.profile) }
    }

    private func section(eyebrow: LocalizedStringKey, hint: LocalizedStringKey, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Eyebrow(text: eyebrow)
                .accessibilityAddTraits(.isHeader)
            Text(hint)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .padding(.bottom, Theme.Space.xSmall)
            rows()
        }
    }

    private func save() {
        guard draft.isValid, !account.isBusy else { return }
        Task {
            if await account.savePreferences(draft) { dismiss() }
        }
    }
}

/// Shows the consent that was given and lets the person take it back.
struct ConsentSheet: View {
    @Environment(AccountModel.self) private var account
    @State private var isConfirmingWithdrawal = false

    var body: some View {
        ProfileSheetFrame(title: "Consent") {
            VStack(alignment: .leading, spacing: Theme.Space.small) {
                Label("Consent given", systemImage: "checkmark.circle.fill")
                    .font(Theme.Typeface.label)
                    .foregroundStyle(Theme.success)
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
            Text("You agreed to bi’ processing your health data. Withdrawing closes the app until you agree again; nothing is deleted.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
        } footer: {
            Button {
                isConfirmingWithdrawal = true
            } label: {
                ZStack {
                    Text("Withdraw consent")
                        .foregroundStyle(Theme.error)
                        .opacity(account.isBusy ? 0 : 1)
                    if account.isBusy {
                        ProgressView()
                    }
                }
            }
            .buttonStyle(.pill(.secondary))
            .disabled(account.isBusy)
            .confirmationDialog("Withdraw consent?", isPresented: $isConfirmingWithdrawal, titleVisibility: .visible) {
                Button("Withdraw consent", role: .destructive) {
                    Task { await account.withdrawConsent() }
                }
            }
        }
    }
}
