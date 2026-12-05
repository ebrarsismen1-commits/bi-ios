import SwiftUI

/// The bi'+ offer. Prices are not set yet and no purchase happens: `onSubscribe` only opens
/// the island on this device. StoreKit goes here before release.
struct PaywallView: View {
    let onClose: () -> Void
    let onSubscribe: () -> Void

    @State private var yearly = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("bi'+").font(Theme.display(32)).foregroundStyle(Theme.pink)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .bold))
                        .frame(width: 44, height: 44).background(Theme.tealDark, in: Circle())
                }
                .accessibilityLabel("Kapat")
            }
            IslandView(items: 4, height: 110, showsSky: false)
            Text("Wellness adan\nseni bekliyor.").font(Theme.display(30))
            VStack(alignment: .leading, spacing: 10) {
                benefit("Her alışkanlık adana yeni bir köşe ekler: kaynak, spa, hamak.")
                benefit("Komşu adaları gez, arkadaşlarınla ortak ada kur.")
                benefit("Bütün nefes, esneme ve uyku seansları açılır.")
            }
            VStack(spacing: 10) {
                plan("Yıllık", detail: "Fiyat yakında", badge: "En avantajlı", isSelected: yearly) { yearly = true }
                plan("Aylık", detail: "Fiyat yakında", badge: nil, isSelected: !yearly) { yearly = false }
            }
            Spacer(minLength: 0)
            PrimaryButton(title: "bi'+ ile adamı aç", kind: .pink, action: onSubscribe)
            VStack(spacing: 2) {
                Text("İstediğin zaman iptal et. Alışkanlık takibi her zaman ücretsiz.")
                    .font(.system(size: 13)).foregroundStyle(Theme.onTeal).multilineTextAlignment(.center)
                Button("Ücretsiz devam et", action: onClose)
                    .font(.system(size: 14, weight: .semibold)).frame(minHeight: 44)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .foregroundStyle(Color.white)
        .tint(Color.white)
        .background(Theme.teal.ignoresSafeArea())
    }

    private func benefit(_ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.pink)
            Text(text).font(.system(size: 15))
        }
    }

    private func plan(_ title: String, detail: String, badge: String?, isSelected: Bool,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 16, weight: .semibold))
                    Text(detail).font(.system(size: 13)).foregroundStyle(Theme.onTeal)
                }
                Spacer()
                if let badge {
                    Text(badge).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.ink)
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
