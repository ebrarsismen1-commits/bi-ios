import SwiftUI

/// A titled row on a soft surface, used for each part of the day.
struct Card<Trailing: View>: View {
    let title: LocalizedStringKey
    let detail: Text
    let systemImage: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Theme.Space.medium) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(Theme.accent)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                detail
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            trailing
        }
        .padding(Theme.Space.medium)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Theme.hairline) }
    }
}

extension Card where Trailing == EmptyView {
    init(title: LocalizedStringKey, detail: Text, systemImage: String) {
        self.init(title: title, detail: detail, systemImage: systemImage) { EmptyView() }
    }
}
