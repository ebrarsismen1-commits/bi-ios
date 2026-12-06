import SwiftUI

/// The bi'+ offer: the two plans with their App Store prices, buying one, and restoring.
/// `onUnlocked` runs once the subscription is active.
struct PaywallView: View {
    let onClose: () -> Void
    let onUnlocked: () -> Void

    @Environment(AppModel.self) private var model
    @State private var yearly = true
    @State private var message: String?

    private var purchases: Purchases { model.purchases }
    private var selectedPlan: Purchases.Plan { yearly ? .yearly : .monthly }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // The offer scrolls on short screens; buying, restoring and the legal links stay in view.
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("bi'+").font(Theme.display(32)).foregroundStyle(Theme.pink)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark").font(Theme.text(.body, .bold))
                        .frame(width: 44, height: 44).background(Theme.tealDark, in: Circle())
                }
                .accessibilityLabel("Kapat")
            }
            IslandView(items: 4, height: 110, showsSky: false)
            Text("Adan\nseni bekliyor.").font(Theme.display(30))
            VStack(alignment: .leading, spacing: 10) {
                benefit("Her alışkanlık adana yeni bir köşe ekler: kaynak, spa, hamak.")
                benefit("Komşu adaları gez, arkadaşlarınla ortak ada kur.")
                benefit("Sabah açılışı, akşam esnemesi ve uyku öncesi nefes açılır.")
            }
            VStack(spacing: 10) {
                plan("Yıllık", detail: price(.yearly, per: "yıl"), badge: "En avantajlı", isSelected: yearly) { yearly = true }
                plan("Aylık", detail: price(.monthly, per: "ay"), badge: nil, isSelected: !yearly) { yearly = false }
            }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            if let message {
                Text(message).font(Theme.text(.footnote, .semibold)).foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
            }
            if purchases.products.isEmpty && !purchases.isLoadingProducts {
                // The App Store did not answer, e.g. offline: offer to ask again instead of a dead button.
                PrimaryButton(title: "Fiyatları tekrar yükle", kind: .pink) {
                    Task { await purchases.loadProducts() }
                }
            } else {
                PrimaryButton(title: purchases.isWorking ? "Bekleniyor…" : "bi'+ ile adanı aç", kind: .pink,
                              isEnabled: purchases.products[selectedPlan] != nil && !purchases.isWorking, action: buy)
            }
            VStack(spacing: 2) {
                Text("İstediğin zaman iptal et. Alışkanlık takibi her zaman ücretsiz.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.onTeal).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 20) {
                    Button("Ücretsiz devam et", action: onClose)
                    Button("Satın alımı geri yükle", action: restore).disabled(purchases.isWorking)
                }
                .font(Theme.text(.label, .semibold)).frame(minHeight: 44)
                HStack(spacing: 16) {
                    Link("Kullanım Koşulları", destination: Legal.terms)
                    Link("Gizlilik", destination: Legal.privacy)
                }
                .font(Theme.text(.caption)).foregroundStyle(Theme.onTeal).frame(minHeight: 32)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .foregroundStyle(Color.white)
        .tint(Color.white)
        .background(Theme.teal.ignoresSafeArea())
        .task { if purchases.products.isEmpty { await purchases.loadProducts() } }
    }

    private func price(_ plan: Purchases.Plan, per period: String) -> String {
        Purchases.priceText(purchases.products[plan]?.displayPrice, period: period, isLoading: purchases.isLoadingProducts)
    }

    private func buy() {
        message = nil
        Task {
            switch await purchases.purchase(selectedPlan) {
            case .purchased: onUnlocked()
            case .pending: message = "Satın alma onay bekliyor. Onaylanınca adan açılır."
            case .cancelled: break
            case .failed: message = "Satın alma tamamlanamadı. Tekrar dener misin?"
            }
        }
    }

    private func restore() {
        message = nil
        Task {
            await purchases.restore()
            if purchases.isPremium { onUnlocked() } else { message = "Bu Apple Hesabında bi'+ üyeliği bulunamadı." }
        }
    }

    private func benefit(_ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark").font(Theme.text(.body, .bold)).foregroundStyle(Theme.pink)
            Text(text).font(Theme.text(.body)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func plan(_ title: String, detail: String, badge: String?, isSelected: Bool,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.text(.callout, .semibold))
                    Text(detail).font(Theme.text(.footnote)).foregroundStyle(Theme.onTeal)
                }
                Spacer()
                if let badge {
                    Text(badge).font(Theme.text(.caption, .semibold)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10).frame(height: 26).background(Theme.pink, in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 68)
            .background(isSelected ? Theme.tealDark : Theme.teal, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18)
                .stroke(isSelected ? Theme.pink : Theme.turquoise.opacity(0.6), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
