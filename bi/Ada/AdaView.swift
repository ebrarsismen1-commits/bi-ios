import SwiftUI

/// The island: how it feels, the coins, what stands on it, and the shop.
struct AdaView: View {
    @Environment(AdaModel.self) private var ada
    @Environment(\.locale) private var locale

    private let columns = [
        GridItem(.flexible(), spacing: Theme.Space.medium, alignment: .top),
        GridItem(.flexible(), spacing: Theme.Space.medium, alignment: .top),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.large) {
                    heading
                    switch ada.phase {
                    case .loading:
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: Theme.Size.hero)
                    case .failed:
                        MessageBox(text: "We can’t show this right now.")
                        TextButton(title: "Try again") {
                            Task { await ada.load() }
                        }
                    case .ready:
                        island
                        owned
                        shop
                    }
                }
                .padding(Theme.Space.large)
            }
            .background(Theme.background)
            .statusBarBackdrop()
            .toolbar(.hidden, for: .navigationBar)
            .task { await ada.load() }
            .sensoryFeedback(.success, trigger: ada.island.ownedItemIDs.count)
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Eyebrow(text: "Ada")
            Text(ada.island.vitality?.title ?? "Your island is waiting")
                .font(Theme.Typeface.title)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Coins come from your check-ins, water and meals.")
                .font(.body)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var island: some View {
        IslandView(placements: IslandLayout.placements(owned: ada.owned))
            .overlay(alignment: .topTrailing) {
                CoinLabel(amount: ada.island.coins)
                    .font(Theme.Typeface.label)
                    .padding(.horizontal, Theme.Space.medium)
                    .padding(.vertical, Theme.Space.small)
                    .background(Theme.surface, in: Capsule())
                    .padding(Theme.Space.medium)
                    .contentTransition(.numericText())
                    .animation(.default, value: ada.island.coins)
            }
    }

    @ViewBuilder
    private var owned: some View {
        Eyebrow(text: "On your island", color: Theme.textSecondary)
        if ada.owned.isEmpty {
            Text("Nothing here yet.")
                .font(.body)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .todayCard()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Theme.Space.medium) {
                    ForEach(ada.owned, id: \.item.id) { entry in
                        OwnedPiece(name: entry.item.name(for: locale), itemID: entry.item.id, count: entry.count)
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    @ViewBuilder
    private var shop: some View {
        Eyebrow(text: "Shop", color: Theme.textSecondary)
        if ada.buyFailed {
            MessageBox(text: "That didn’t go through. Please try again.")
        }
        if ada.shop.isEmpty {
            Text("The shop is empty for now.")
                .font(.body)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .todayCard()
        } else {
            LazyVGrid(columns: columns, spacing: Theme.Space.medium) {
                ForEach(ada.shop) { item in
                    ShopCard(
                        item: item,
                        name: item.name(for: locale),
                        isOwned: item.isUnique && ada.island.count(of: item) > 0,
                        missingCoins: max(item.price - ada.island.coins, 0),
                        isBusy: ada.isBuying
                    ) {
                        Task { await ada.buy(item) }
                    }
                }
            }
        }
    }
}

/// A number of coins with the coin in front of it.
private struct CoinLabel: View {
    let amount: Int

    var body: some View {
        HStack(spacing: Theme.Space.xSmall) {
            Image(systemName: "circle.fill")
                .imageScale(.small)
                .foregroundStyle(Theme.sun)
                .accessibilityHidden(true)
            Text(amount, format: .number)
                .foregroundStyle(Theme.textPrimary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(amount) coins")
    }
}

/// One kind of piece the person owns, with how many.
private struct OwnedPiece: View {
    let name: String
    let itemID: String
    let count: Int

    var body: some View {
        VStack(spacing: Theme.Space.small) {
            AdaArt(itemID: itemID)
                .padding(Theme.Space.small)
                .frame(width: Theme.Size.thumbnail, height: Theme.Size.thumbnail)
                .background(Theme.illustration, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                .overlay(alignment: .topTrailing) {
                    if count > 1 {
                        Text(verbatim: "×\(count)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.onPrimary)
                            .padding(.horizontal, Theme.Space.small)
                            .padding(.vertical, Theme.Space.xSmall / 2)
                            .background(Theme.primary, in: Capsule())
                            .offset(x: Theme.Space.small, y: -Theme.Space.small)
                    }
                }
            Text(verbatim: name)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(width: Theme.Size.thumbnail)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(name) ×\(count)"))
    }
}

/// A piece in the shop: its drawing, name and price, and the way to buy it.
private struct ShopCard: View {
    let item: AdaItem
    let name: String
    let isOwned: Bool
    let missingCoins: Int
    let isBusy: Bool
    let buy: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            AdaArt(itemID: item.id)
                .padding(Theme.Space.small)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.Size.artwork)
                .background(Theme.illustration, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            Text(verbatim: name)
                .font(Theme.Typeface.label)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(spacing: Theme.Space.small) {
                CoinLabel(amount: item.price)
                    .font(.subheadline)
                Spacer(minLength: 0)
                action
            }
            .frame(minHeight: Theme.Size.compactControl)
        }
        .todayCard(padding: Theme.Space.small + Theme.Space.xSmall)
    }

    /// Buy it, already have it, or not enough coins yet.
    @ViewBuilder
    private var action: some View {
        if isOwned {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(Theme.success)
                .accessibilityLabel("On your island")
        } else if missingCoins > 0 {
            Image(systemName: "lock")
                .font(.subheadline)
                .foregroundStyle(Theme.textMuted)
                .accessibilityLabel("\(missingCoins) more coins")
        } else {
            Button("Buy", action: buy)
                .buttonStyle(.pill(.primary, compact: true))
                .fixedSize()
                .disabled(isBusy)
        }
    }
}

extension Vitality {
    var title: LocalizedStringResource {
        switch self {
        case .active: "Island feeling lively"
        case .calm: "Island feeling calm"
        case .dormant: "Island resting"
        }
    }
}
