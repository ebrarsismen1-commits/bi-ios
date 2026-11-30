import SwiftUI

/// Where the signed-out screens can go from the welcome page.
enum AuthRoute: Hashable {
    case signIn
    case createAccount
    case forgotPassword(email: String)
}

/// The shared frame of the auth screens: a small line, a title, a line under it, then the form.
struct AuthScreen<Content: View>: View {
    var eyebrow: LocalizedStringKey?
    let title: LocalizedStringKey
    let subtitle: Text
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                VStack(alignment: .leading, spacing: Theme.Space.small) {
                    if let eyebrow {
                        Eyebrow(text: eyebrow)
                    }
                    Text(title)
                        .font(Theme.Typeface.title)
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    subtitle
                        .font(.body)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.bottom, Theme.Space.small)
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
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Text(title)
                .font(Theme.Typeface.eyebrow)
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: Theme.Space.small) {
                field
                    .focused($isFocused)
                    .foregroundStyle(Theme.textPrimary)
                if kind == .newPassword {
                    Button {
                        isRevealed.toggle()
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .foregroundStyle(Theme.textSecondary)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel(isRevealed ? "Hide password" : "Show password")
                }
            }
            .padding(.horizontal, Theme.Space.medium)
            .frame(minHeight: Theme.Size.control)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(isFocused ? Theme.textSecondary : Theme.hairline)
            }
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

/// The message of a form. Takes no space when there is nothing to say.
struct NoticeText: View {
    let notice: AuthNotice?

    var body: some View {
        if let notice {
            MessageBox(text: notice.text, isError: notice.isError)
        }
    }
}
