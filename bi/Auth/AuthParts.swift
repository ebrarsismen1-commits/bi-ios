import SwiftUI

/// The shared frame of the three auth screens: a title, a line under it, then the form.
struct AuthScreen<Content: View>: View {
    let title: LocalizedStringKey
    let subtitle: Text
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                VStack(alignment: .leading, spacing: Theme.Space.small) {
                    Text(title)
                        .font(.largeTitle.bold())
                        .foregroundStyle(Theme.textPrimary)
                    subtitle
                        .font(.body)
                        .foregroundStyle(Theme.textSecondary)
                }
                content
            }
            .padding(Theme.Space.large)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
    }
}

/// A labelled text field. A new password can be shown while typing.
struct AuthField: View {
    enum Kind {
        case email
        case password
        case newPassword
    }

    let title: LocalizedStringKey
    var prompt: Text?
    @Binding var text: String
    let kind: Kind
    @State private var isRevealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: Theme.Space.small) {
                field
                    .foregroundStyle(Theme.textPrimary)
                if kind == .newPassword {
                    Button {
                        isRevealed.toggle()
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityLabel(isRevealed ? "Hide password" : "Show password")
                }
            }
            .padding(.horizontal, Theme.Space.medium)
            .frame(height: Theme.Size.control)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        }
    }

    @ViewBuilder private var field: some View {
        switch kind {
        case .email:
            TextField(title, text: $text, prompt: prompt)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .password:
            SecureField(title, text: $text, prompt: prompt)
                .textContentType(.password)
        case .newPassword:
            if isRevealed {
                TextField(title, text: $text, prompt: prompt)
                    .textContentType(.newPassword)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } else {
                SecureField(title, text: $text, prompt: prompt)
                    .textContentType(.newPassword)
            }
        }
    }
}

/// The message under a form. Takes no space when there is nothing to say.
struct NoticeText: View {
    let notice: AuthNotice?

    var body: some View {
        if let notice {
            Text(notice.text)
                .font(.subheadline)
                .foregroundStyle(notice.isError ? Theme.error : Theme.success)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The one filled button on a screen. Shows a spinner while `isBusy`.
struct PrimaryButton: View {
    let title: LocalizedStringKey
    let isBusy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title)
                    .font(.headline)
                    .opacity(isBusy ? 0 : 1)
                if isBusy {
                    ProgressView()
                        .tint(Theme.onPrimary)
                }
            }
            .foregroundStyle(Theme.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: Theme.Size.control)
            .background(Theme.primary, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        }
        .disabled(isBusy)
    }
}
