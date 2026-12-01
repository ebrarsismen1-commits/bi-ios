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
    private var isOpen = false
    private var pendingRequestIDs: [String: String] = [:]

    init(uid: String, backend: Backend) {
        self.uid = uid
        self.backend = backend
    }

    var shop: [AdaItem] { catalog.filter(\.isForSale) }

    /// What the person owns, with how many of each.
    var owned: [(item: AdaItem, count: Int)] {
        catalog.map { ($0, island.count(of: $0)) }.filter { $0.1 > 0 }
    }

    /// Opens Ada and reads the catalog once; later calls only refresh coins and what is owned.
    func load() async {
        if phase == .failed { phase = .loading }
        do {
            if !isOpen {
                try await backend.openAda()
                catalog = try await backend.catalog()
                isOpen = true
            }
            island = try await backend.island(uid: uid)
            phase = .ready
        } catch {
            // A failed refresh keeps what is already on screen.
            if phase != .ready { phase = .failed }
        }
    }

    func buy(_ item: AdaItem) async {
        guard island.canBuy(item), !isBuying else { return }
        isBuying = true
        buyFailed = false
        defer { isBuying = false }
        // A retry after a lost answer reuses the id, so the server does not buy twice.
        let requestID = pendingRequestIDs[item.id] ?? UUID().uuidString
        pendingRequestIDs[item.id] = requestID
        do {
            try await backend.buy(item, requestID: requestID)
            pendingRequestIDs[item.id] = nil
        } catch {
            buyFailed = true
        }
        island = (try? await backend.island(uid: uid)) ?? island
    }
}
