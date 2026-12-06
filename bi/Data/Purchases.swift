import Foundation
import Observation
import StoreKit

/// bi'+ through StoreKit 2: the two subscriptions, buying or restoring one, and whether the
/// person has one right now. Apple is the only source of truth; nothing is stored here.
@Observable
final class Purchases {
    /// The App Store Connect product ids, in one subscription group.
    enum Plan: String, CaseIterable {
        case yearly = "app.bi.wellness.plus.yearly"
        case monthly = "app.bi.wellness.plus.monthly"
    }

    enum Outcome { case purchased, pending, cancelled, failed }

    /// What a verified transaction says, kept apart from StoreKit so the rule can be tested.
    struct Entitlement: Equatable {
        let productID: String
        let isRevoked: Bool
        let expires: Date?
    }

    private(set) var products: [Plan: Product] = [:]
    private(set) var isPremium = false
    private(set) var isWorking = false
    /// True while the App Store is asked for the plans and their prices.
    private(set) var isLoadingProducts = false
    private var updates: Task<Void, Never>?

    /// Loads the products and the current entitlement, and follows renewals, refunds and
    /// purchases made on another device for as long as the app runs.
    func start() async {
        if updates == nil {
            updates = Task { [weak self] in
                for await update in Transaction.updates {
                    if case .verified(let transaction) = update { await transaction.finish() }
                    await self?.refresh()
                }
            }
        }
        await loadProducts()
        await refresh()
    }

    func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        guard let found = try? await Product.products(for: Plan.allCases.map(\.rawValue)) else { return }
        var byPlan: [Plan: Product] = [:]
        for product in found {
            if let plan = Plan(rawValue: product.id) { byPlan[plan] = product }
        }
        products = byPlan
    }

    func refresh() async {
        #if DEBUG
        // For trying bi'+ screens in the simulator without a purchase. Never in a release build.
        if ProcessInfo.processInfo.arguments.contains("-unlockBiPlus") {
            isPremium = true
            return
        }
        #endif
        var active: [Entitlement] = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            active.append(Entitlement(productID: transaction.productID,
                                      isRevoked: transaction.revocationDate != nil,
                                      expires: transaction.expirationDate))
        }
        isPremium = Self.isEntitled(active, now: .now)
    }

    func purchase(_ plan: Plan) async -> Outcome {
        guard let product = products[plan] else { return .failed }
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await refresh()
                return .purchased
            case .success(.unverified):
                return .failed
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .failed
            }
        } catch {
            return .failed
        }
    }

    /// Asks the App Store for this Apple Account's purchases again.
    func restore() async {
        isWorking = true
        defer { isWorking = false }
        try? await AppStore.sync()
        await refresh()
    }

    /// "₺899,99 / yıl" once the App Store has answered; what is happening until then.
    static func priceText(_ displayPrice: String?, period: String, isLoading: Bool) -> String {
        if let displayPrice { return "\(displayPrice) / \(period)" }
        return isLoading ? "Fiyat yükleniyor" : "Fiyat şu an alınamadı"
    }

    /// bi'+ is open when a bi'+ subscription is verified, not refunded and not run out.
    static func isEntitled(_ entitlements: [Entitlement], now: Date) -> Bool {
        let ids = Set(Plan.allCases.map(\.rawValue))
        return entitlements.contains { entitlement in
            ids.contains(entitlement.productID)
                && !entitlement.isRevoked
                && (entitlement.expires.map { $0 > now } ?? true)
        }
    }
}
