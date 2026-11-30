import SwiftUI

/// The shape of every button that fills a row: a pill, filled or outlined.
struct PillButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
    }

    let kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Typeface.label)
            .multilineTextAlignment(.center)
            .foregroundStyle(kind == .primary ? Theme.onPrimary : Theme.textPrimary)
            .padding(.horizontal, Theme.Space.large)
            .padding(.vertical, Theme.Space.small)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.control)
            .background(kind == .primary ? Theme.primary : Theme.surface, in: Capsule())
            .overlay {
                if kind == .secondary {
                    Capsule().strokeBorder(Theme.hairline)
                }
            }
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static func pill(_ kind: PillButtonStyle.Kind) -> PillButtonStyle { PillButtonStyle(kind: kind) }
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
                    .opacity(isBusy ? 0 : 1)
                if isBusy {
                    ProgressView()
                        .tint(Theme.onPrimary)
                }
            }
        }
        .buttonStyle(.pill(.primary))
        .disabled(isBusy)
    }
}

/// A quiet button under the filled one: text only.
struct TextButton: View {
    let title: LocalizedStringKey
    var color = Theme.textPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.Typeface.label)
                .foregroundStyle(color)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The small spaced-out line above a title or a group.
struct Eyebrow: View {
    let text: LocalizedStringKey
    var color = Theme.textAccent

    var body: some View {
        Text(text)
            .font(Theme.Typeface.eyebrow)
            .tracking(Theme.Typeface.eyebrowTracking)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }
}

/// A drawing on its own cream ground, with rounded corners.
struct Illustration: View {
    let name: String
    let label: LocalizedStringKey
    var height = Theme.Size.hero

    var body: some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(Theme.illustration)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large))
            .accessibilityLabel(label)
    }
}

/// A message in a soft box: what went wrong, or what just happened.
struct MessageBox: View {
    let text: LocalizedStringResource
    var isError = true

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(isError ? Theme.error : Theme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Space.medium)
            .background(isError ? Theme.errorSoft : Theme.surfaceSelected, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}
