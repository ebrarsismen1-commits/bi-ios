import SwiftUI

/// The full-width button at the bottom of a screen.
struct PrimaryButton: View {
    enum Kind { case teal, pink, fuchsia }

    let title: String
    var kind: Kind = .teal
    var isEnabled = true
    let action: () -> Void

    private var fill: Color {
        switch kind {
        case .teal: Theme.teal
        case .pink: Theme.pink
        case .fuchsia: Theme.fuchsia
        }
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.text(.headline, .semibold))
                .foregroundStyle(kind == .pink ? Theme.ink : Color.white)
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(fill.opacity(isEnabled ? 1 : 0.4), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

/// A selectable row with a check mark, used for goals, habits and pace.
struct OptionRow: View {
    let title: String
    var subtitle: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.text(.body, .semibold))
                    if let subtitle {
                        Text(subtitle).font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(Theme.text(.symbol))
                    .foregroundStyle(isSelected ? Theme.teal : Theme.muted)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(isSelected ? Theme.tealSoft : Color.white, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(isSelected ? Theme.teal : Theme.line, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A rounded choice chip: reminder hour, mood.
struct Pill: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.text(.label, isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? Color.white : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(isSelected ? Theme.teal : Color.white, in: Capsule())
                .overlay(Capsule().stroke(isSelected ? Theme.teal : Theme.line, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A light teal button that fills its share of a row: "Fotoğraf çek", "Galeriden seç".
struct SoftButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.text(.label, .semibold))
            .foregroundStyle(Theme.teal)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Theme.tealSoft, in: RoundedRectangle(cornerRadius: 16))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The step bar at the top of onboarding.
struct ProgressSegments: View {
    let step: Int
    let total: Int

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                ForEach(0..<total, id: \.self) { index in
                    Capsule().fill(index < step ? Theme.teal : Theme.line).frame(height: 6)
                }
            }
            Text("\(step) / \(total)").font(Theme.text(.footnote, .medium)).foregroundStyle(Theme.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Adım \(step) / \(total)")
    }
}

extension View {
    /// A "Bitti" button above the keyboard. Number pads have no return key, so without it the
    /// keyboard cannot be closed.
    func keyboardDoneButton() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Bitti") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
                .fontWeight(.semibold)
            }
        }
    }

    /// The white rounded panel most content sits in.
    func card(padding: CGFloat = 16, radius: CGFloat = 24) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: radius))
    }
}
