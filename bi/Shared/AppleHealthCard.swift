import SwiftUI

/// Says plainly that bi' reads steps from Apple Health through HealthKit, what it does with them,
/// and where the connection stands. Shown on the Hareket screen and in the Ben tab.
struct AppleHealthCard: View {
    let steps: StepCounter

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "heart.fill")
                    .font(Theme.text(.title, .semibold))
                    .foregroundStyle(Theme.fuchsia)
                    .frame(width: 44, height: 44)
                    .background(Theme.pinkSoft, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Apple Sağlık").font(Theme.text(.headline, .semibold))
                    Text(StepCounter.statusLine(steps.access, steps: steps.today))
                        .font(Theme.text(.footnote, .medium))
                        .foregroundStyle(steps.access == .asked ? Theme.teal : Theme.muted)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            Text("bi' HealthKit ile Apple Sağlık'tan yalnızca bugünkü adım sayını okur ve Hareket ekranında gösterir. Sağlık'a hiçbir şey yazmaz, adımlarını kaydetmez. İzni Ayarlar > Sağlık > Veri Erişimi'nden değiştirebilirsin.")
                .font(Theme.text(.footnote))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if steps.access == .notAsked {
                Button { Task { await steps.connect() } } label: {
                    Text("Apple Sağlık'a bağlan")
                        .font(Theme.text(.label, .semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.teal, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Apple Sağlık'tan adım sayını okumak için izin ister")
            }
        }
        .card()
        .task { await steps.refresh() }
    }
}
