import SwiftUI

/// The "You" tab: who the person is, what they chose, consent, and leaving.
struct ProfileView: View {
    private enum Sheet: String, Identifiable {
        case goals
        case name
        case consent

        var id: String { rawValue }
    }

    @Environment(SessionModel.self) private var session
    @Environment(AccountModel.self) private var account
    @Environment(AdaModel.self) private var ada
    @State private var sheet: Sheet?
    @State private var password = ""
    @State private var isConfirmingDeletion = false

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                VStack(alignment: .leading, spacing: Theme.Space.small) {
                    Text("You")
                        .font(Theme.Typeface.title)
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("Your space in bi’.")
                        .font(.body)
                        .foregroundStyle(Theme.textSecondary)
                }
                ProfileCard(
                    name: account.profile.displayName, email: account.user.email,
                    goal: account.profile.primaryGoal, interests: account.profile.interests
                )
                if ada.phase == .ready {
                    islandSummary
                }
                group("Profile") {
                    ProfileRow(
                        title: "My goals", systemImage: "flag",
                        detail: Text("\(account.profile.interests.count) selected")
                    ) { sheet = .goals }
                    RowDivider()
                    ProfileRow(
                        title: "Name", systemImage: "person",
                        detail: account.profile.displayName.map { Text(verbatim: $0) } ?? Text("Add your name")
                    ) { sheet = .name }
                }
                group("Settings") {
                    ProfileRow(
                        title: "Consent", systemImage: "checkmark.shield",
                        detail: Text("Given")
                    ) { sheet = .consent }
                    RowDivider()
                    ProfileRow(title: "About", systemImage: "info.circle", detail: Text("Version \(version)"))
                }
                leaving
            }
            .padding(Theme.Space.large)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.background)
        .statusBarBackdrop()
        .task { await ada.load() }
        .sheet(item: $sheet, onDismiss: { account.saveFailed = false }) { sheet in
            switch sheet {
            case .goals: GoalsSheet()
            case .name: NameSheet()
            case .consent: ConsentSheet()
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

    private func group(_ title: LocalizedStringKey, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Eyebrow(text: title, color: Theme.textSecondary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0, content: rows)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
                .overlay { RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Theme.hairline) }
        }
    }

    /// Where the island stands: coins to spend and pieces already on it.
    private var islandSummary: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Eyebrow(text: "Your island", color: Theme.textSecondary)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: Theme.Space.medium) {
                StatTile(value: ada.island.coins, label: "Coins", systemImage: "circle.fill", tint: .sun)
                StatTile(value: ada.island.ownedItemIDs.count, label: "Pieces", systemImage: "leaf", tint: .sage)
            }
        }
    }

    /// Signing out and deleting sit apart from everything else, with what went wrong above them.
    private var leaving: some View {
        VStack(spacing: Theme.Space.small) {
            if account.deleteFailed {
                MessageBox(text: "Your account could not be deleted. It is safe to try again.")
            } else if let notice = session.notice {
                MessageBox(text: notice.text)
            }
            Button("Sign out") {
                session.signOut()
            }
            .buttonStyle(.pill(.secondary))
            .disabled(account.isBusy)
            if account.isBusy, sheet == nil {
                ProgressView()
                    .frame(minHeight: 44)
                    .accessibilityLabel("Deleting account")
            } else {
                TextButton(title: "Delete account", color: Theme.error) {
                    password = ""
                    account.deleteFailed = false
                    isConfirmingDeletion = true
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Theme.Space.medium)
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

/// Initials, the name, the email and the chosen goal as a quiet line.
private struct ProfileCard: View {
    let name: String?
    let email: String?
    let goal: PrimaryGoal?
    let interests: [Interest]
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            identity
            if !interests.isEmpty {
                FlowLayout(spacing: Theme.Space.small) {
                    ForEach(interests, id: \.self) { interest in
                        Text(interest.title)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Theme.textPrimary)
                            .padding(.horizontal, Theme.Space.medium - Theme.Space.xSmall)
                            .padding(.vertical, Theme.Space.small - Theme.Space.xSmall / 2)
                            .background(Theme.surface, in: Capsule())
                    }
                }
            }
        }
        .padding(Theme.Space.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: Theme.Radius.large))
        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.large).strokeBorder(Theme.hairline) }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var identity: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.medium))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Space.medium))
        layout {
            InitialsAvatar(initials: ProfileRules.initials(of: name, locale: locale))
            VStack(alignment: .leading, spacing: Theme.Space.xSmall) {
                Group {
                    if let name {
                        Text(verbatim: name)
                    } else {
                        Text("Add your name")
                    }
                }
                .font(Theme.Typeface.heading)
                .foregroundStyle(Theme.textPrimary)
                if let email, !email.isEmpty {
                    Text(verbatim: email)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
                if let goal {
                    Text(goal.title)
                        .font(Theme.Typeface.quote)
                        .foregroundStyle(Theme.textAccent)
                        .padding(.top, Theme.Space.xSmall)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// One number about the person with what it counts.
private struct StatTile: View {
    let value: Int
    let label: LocalizedStringKey
    let systemImage: String
    let tint: Theme.Tint

    var body: some View {
        HStack(spacing: Theme.Space.medium) {
            SymbolBadge(systemImage: systemImage, tint: tint)
            VStack(alignment: .leading, spacing: 0) {
                Text(value, format: .number)
                    .font(Theme.Typeface.heading)
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText())
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .todayCard()
        .accessibilityElement(children: .combine)
    }
}

/// A filled circle with up to two letters; a person when there is no name yet.
private struct InitialsAvatar: View {
    let initials: String
    /// Grows with the text so two letters always fit.
    @ScaledMetric(relativeTo: .title2) private var size = Theme.Size.control + Theme.Space.medium

    var body: some View {
        Group {
            if initials.isEmpty {
                Image(systemName: "person")
            } else {
                Text(verbatim: initials)
            }
        }
        .font(Theme.Typeface.heading)
        .foregroundStyle(Theme.onPrimary)
        .frame(width: size, height: size)
        .background(Theme.primary, in: Circle())
        .accessibilityHidden(true)
    }
}

/// One line in a group: an icon, a title and what is set now. Opens something when it has an action.
private struct ProfileRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let detail: Text
    var action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) { label(showsChevron: true) }
                .buttonStyle(.plain)
        } else {
            label(showsChevron: false)
                .accessibilityElement(children: .combine)
        }
    }

    private func label(showsChevron: Bool) -> some View {
        HStack(spacing: Theme.Space.medium) {
            Image(systemName: systemImage)
                .font(.body)
                .foregroundStyle(Theme.textPrimary)
                .frame(minWidth: 40, minHeight: 40)
                .background(Theme.accentSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xSmall / 2) {
                Text(title)
                    .font(Theme.Typeface.label)
                    .foregroundStyle(Theme.textPrimary)
                detail
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.textMuted)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, Theme.Space.medium)
        .padding(.vertical, Theme.Space.small)
        .frame(maxWidth: .infinity, minHeight: Theme.Size.control, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// The hairline between two rows of a group, starting under the text.
private struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
            .padding(.horizontal, Theme.Space.medium)
    }
}
