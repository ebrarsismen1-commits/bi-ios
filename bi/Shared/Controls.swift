import SwiftUI

/// The shape of every button that fills a row: a pill, filled or outlined.
struct PillButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
    }

    let kind: Kind
    /// A shorter pill, for a button inside a card.
    var isCompact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Typeface.label)
            .multilineTextAlignment(.center)
            .foregroundStyle(kind == .primary ? Theme.onPrimary : Theme.textPrimary)
            .padding(.horizontal, Theme.Space.large)
            .padding(.vertical, Theme.Space.small)
            .frame(maxWidth: .infinity, minHeight: isCompact ? Theme.Size.compactControl : Theme.Size.control)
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
    static func pill(_ kind: PillButtonStyle.Kind, compact: Bool = false) -> PillButtonStyle {
        PillButtonStyle(kind: kind, isCompact: compact)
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

/// A symbol on a round ground in its record's color. Filled once the thing is done.
struct SymbolBadge: View {
    let systemImage: String
    var tint = Theme.Tint.accent
    var isFilled = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.body.weight(.medium))
            .foregroundStyle(isFilled ? Theme.surface : tint.ink)
            .frame(width: Theme.Size.compactControl, height: Theme.Size.compactControl)
            .background(isFilled ? tint.ink : tint.soft, in: Circle())
            .accessibilityHidden(true)
    }
}

/// Lays its views out left to right and starts a new line when one is full, like words in a paragraph.
struct FlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = rows(of: subviews, in: width)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? (rows.map(\.width).max() ?? 0), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(of: subviews, in: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private func rows(of subviews: Subviews, in width: CGFloat) -> [(indices: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(indices: [Int], width: CGFloat, height: CGFloat)] = []
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            if let last = rows.last, last.width + spacing + size.width <= width {
                rows[rows.count - 1] = (last.indices + [index], last.width + spacing + size.width, max(last.height, size.height))
            } else {
                rows.append(([index], size.width, size.height))
            }
        }
        return rows
    }
}

extension View {
    /// Keeps scrolled content from showing through the status bar on a screen without a navigation bar.
    func statusBarBackdrop() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Color.clear
                .frame(height: 0)
                .background(Theme.background, ignoresSafeAreaEdges: .top)
        }
    }
}
