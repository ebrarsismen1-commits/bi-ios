import SwiftUI

/// Explicit consent to processing health records and sending them abroad (KVKK art. 6 and 9).
/// Shown after the welcome, and once to anyone who finished onboarding before it existed.
/// Both boxes must be ticked: without them bi' cannot keep any record.
struct HealthConsentView: View {
    /// Nil where there is nowhere to go back to.
    var onBack: (() -> Void)? = nil
    let onAgree: () -> Void

    @State private var health = false
    @State private var abroad = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(Theme.text(.headline, .semibold))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Geri")
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Verilerin sana ait").font(Theme.display(32))
                Text("Başlamadan önce onayın gerekiyor.").font(Theme.text(.body)).foregroundStyle(Theme.muted)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Ruh halin, uykun, enerjin, stresin, öğünlerin, suyun, antrenmanların ve döngün sağlık verisi sayılır. bi' bunları yalnızca sana özet ve karşılaştırma göstermek için saklar; satmaz, reklam için kullanmaz.")
                        .font(Theme.text(.body))
                        .fixedSize(horizontal: false, vertical: true)
                    box(isOn: $health, "Sağlık verilerimin bi' tarafından bu amaçlarla işlenmesine açık rıza veriyorum.")
                    box(isOn: $abroad, "Bu verilerin saklanması ve yapay zekâ özellikleri için Türkiye dışındaki Google (Firebase, Gemini) sunucularına aktarılmasına açık rıza veriyorum.")
                    Text("Onayını istediğin zaman Ben sekmesindeki \"Hesabımı ve verilerimi sil\" ile geri alabilirsin.")
                        .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Link("Açık Rıza Metni'nin tamamı", destination: Legal.consent)
                        .font(Theme.text(.label, .semibold))
                        .foregroundStyle(Theme.teal)
                        .frame(minHeight: 44)
                }
                .padding(4)
            }
            .padding(.horizontal, -4)
            .scrollIndicators(.hidden)
            VStack(spacing: 10) {
                PrimaryButton(title: "Onaylıyorum", isEnabled: health && abroad, action: onAgree)
                Text("İkisini de onaylamazsan bi' kayıt tutamaz.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
    }

    private func box(isOn: Binding<Bool>, _ text: String) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isOn.wrappedValue ? "checkmark.square.fill" : "square")
                    .font(Theme.text(.title))
                    .foregroundStyle(isOn.wrappedValue ? Theme.teal : Theme.muted)
                Text(text).font(Theme.text(.body))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .card(padding: 14, radius: 18)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
    }
}
