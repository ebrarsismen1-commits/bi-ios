import Foundation
import Observation

/// The island: coins earned by logging, what is owned, and the shop.
@Observable
final class AdaModel {
    enum Phase: Equatable {
        case loading
        case ready
        case failed
    }

    private let uid: String
    private let backend: Backend

    private(set) var phase: Phase = .loading
    private(set) var island = Island()
    private(set) var catalog: [AdaItem] = []
    private(set) var isBuying = false
    /// The last purchase did not go through.
    var buyFailed = false

    init(uid: String, backend: Backend) {
        self.uid = uid
        self.backend = backend
    }

    var shop: [AdaItem] { catalog.filter(\.isForSale) }

    /// What the person owns, with how many of each.
    var owned: [(item: AdaItem, count: Int)] {
        catalog.map { ($0, island.count(of: $0)) }.filter { $0.1 > 0 }
    }

    func load() async {
        do {
            try await backend.openAda()
            island = try await backend.island(uid: uid)
            catalog = try await backend.catalog()
            phase = .ready
        } catch {
            phase = .failed
        }
    }

    func buy(_ item: AdaItem) async {
        guard island.canBuy(item), !isBuying else { return }
        isBuying = true
        buyFailed = false
        do {
            try await backend.buy(item, requestID: UUID().uuidString)
            island = try await backend.island(uid: uid)
        } catch {
            buyFailed = true
        }
        isBuying = false
    }
}
