import SwiftUI

struct AdaView: View {
    @Environment(AdaModel.self) private var ada
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            List {
                switch ada.phase {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Theme.surface)
                case .failed:
                    Section {
                        Text("We can’t show this right now.")
                            .foregroundStyle(Theme.textSecondary)
                        Button("Try again") {
                            Task { await ada.load() }
                        }
                    }
                    .listRowBackground(Theme.surface)
                case .ready:
                    island
                    owned
                    shop
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Ada")
            .task { await ada.load() }
        }
    }

    private var island: some View {
        Section {
            Label {
                Text(ada.island.vitality?.title ?? "Your island is waiting")
                    .foregroundStyle(Theme.textPrimary)
            } icon: {
                Image(systemName: "leaf")
                    .foregroundStyle(Theme.success)
            }
            LabeledContent("Coins") {
                Text(ada.island.coins, format: .number)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
            }
        } footer: {
            Text("Coins come from your check-ins, water and meals.")
        }
        .listRowBackground(Theme.surface)
    }

    private var owned: some View {
        Section("On your island") {
            if ada.owned.isEmpty {
                Text("Nothing here yet.")
                    .foregroundStyle(Theme.textSecondary)
            }
            ForEach(ada.owned, id: \.item.id) { entry in
                LabeledContent(entry.item.name(for: locale)) {
                    Text(verbatim: "×\(entry.count)")
                }
            }
        }
        .listRowBackground(Theme.surface)
    }

    private var shop: some View {
        Section {
            if ada.shop.isEmpty {
                Text("The shop is empty for now.")
                    .foregroundStyle(Theme.textSecondary)
            }
            ForEach(ada.shop) { item in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.name(for: locale))
                            .foregroundStyle(Theme.textPrimary)
                        Text("\(item.price) coins")
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer()
                    Button("Buy") {
                        Task { await ada.buy(item) }
                    }
                    .buttonStyle(.bordered)
                    .tint(Theme.accent)
                    .disabled(!ada.island.canBuy(item) || ada.isBuying)
                }
            }
        } header: {
            Text("Shop")
        } footer: {
            if ada.buyFailed {
                Text("That didn’t go through. Please try again.")
                    .foregroundStyle(Theme.error)
            }
        }
        .listRowBackground(Theme.surface)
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
