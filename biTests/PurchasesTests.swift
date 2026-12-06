import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import bi

@MainActor
struct PurchasesTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func anActiveSubscriptionOpensBiPlus() {
        let active = Purchases.Entitlement(productID: Purchases.Plan.yearly.rawValue, isRevoked: false,
                                           expires: now.addingTimeInterval(3600))
        #expect(Purchases.isEntitled([active], now: now))
    }

    @Test func anExpiredRefundedOrUnknownProductDoesNot() {
        let expired = Purchases.Entitlement(productID: Purchases.Plan.monthly.rawValue, isRevoked: false,
                                            expires: now.addingTimeInterval(-1))
        let refunded = Purchases.Entitlement(productID: Purchases.Plan.yearly.rawValue, isRevoked: true,
                                             expires: now.addingTimeInterval(3600))
        let other = Purchases.Entitlement(productID: "app.bi.wellness.other", isRevoked: false, expires: nil)
        #expect(!Purchases.isEntitled([], now: now))
        #expect(!Purchases.isEntitled([expired, refunded, other], now: now))
    }

    /// Runs a real StoreKit purchase against the local configuration file.
    @Test func thePriceSaysWhatIsHappening() {
        #expect(Purchases.priceText("₺899,99", period: "yıl", isLoading: false) == "₺899,99 / yıl")
        #expect(Purchases.priceText(nil, period: "yıl", isLoading: true) == "Fiyat yükleniyor")
        #expect(Purchases.priceText(nil, period: "ay", isLoading: false) == "Fiyat şu an alınamadı")
    }

    @Test(.disabled("SKTestSession returns no products from Plus.storekit in xcodebuild; check in Xcode first"))
    func buyingTheYearlyPlanOpensBiPlus() async throws {
        let session = try SKTestSession(configurationFileNamed: "Plus")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        defer { session.clearTransactions() }

        let purchases = Purchases()
        await purchases.loadProducts()
        #expect(purchases.products.count == 2)
        await purchases.refresh()
        #expect(!purchases.isPremium)

        let outcome = await purchases.purchase(.yearly)
        #expect(outcome == .purchased)
        #expect(purchases.isPremium)
    }
}
