import SwiftUI

/// The "Seanslar" tab: every guided session, grouped as meditation, breath, stretching,
/// strength and cardio, with a filter on the group.
struct SessionsView: View {
    @Environment(AppModel.self) private var model
    @State private var category: SessionCategory?
    @State private var session: GuidedSession?
    @State private var showsPaywall = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Seanslar").font(Theme.display(30))
                        Text("Meditasyon, nefes ve hareket. Hepsi evde, ekipmansız.")
                            .font(Theme.text(.label)).foregroundStyle(Theme.muted)
                    }
                    filter
                    ForEach(SessionCategory.allCases.filter { category == nil || $0 == category }) { group in
                        let items = Catalog.sessions.filter { $0.category == group }
                        if !items.isEmpty {
                            Label(group.title, systemImage: group.symbol)
                                .font(Theme.text(.body, .semibold))
                                .foregroundStyle(Theme.teal)
                                .padding(.top, 4)
                            ForEach(items) { item in row(item) }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .foregroundStyle(Theme.ink)
            .background(Theme.ground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .fullScreenCover(item: $session) { item in
            SessionView(session: item) { model.finish(item) }
        }
        .sheet(isPresented: $showsPaywall) {
            PaywallView(onClose: { showsPaywall = false }, onUnlocked: { showsPaywall = false })
        }
    }

    private var filter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Tümü", isSelected: category == nil) { category = nil }
                ForEach(SessionCategory.allCases) { option in
                    chip(option.title, isSelected: category == option) { category = category == option ? nil : option }
                }
            }
        }
    }

    private func chip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.text(.label, isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? Color.white : Theme.ink)
                .padding(.horizontal, 16).frame(minHeight: 44)
                .background(isSelected ? Theme.teal : Color.white, in: Capsule())
                .overlay(Capsule().stroke(isSelected ? Theme.teal : Theme.line, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func row(_ item: GuidedSession) -> some View {
        let locked = !item.isFree && !model.premium
        let moving = item.category == .guc || item.category == .kardiyo || item.category == .esneme
        return Button {
            if locked { showsPaywall = true } else { session = item }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: item.category.symbol)
                    .font(Theme.text(.symbolLarge))
                    .foregroundStyle(moving ? Color.white : Theme.ink)
                    .frame(width: 56, height: 56)
                    .background(moving ? Theme.fuchsia : Theme.pink, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(Theme.text(.body, .semibold))
                    Text("\(item.minutes) dakika · \(item.category.title)")
                        .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
                if locked {
                    Text("bi'+").font(Theme.text(.caption, .bold)).foregroundStyle(Theme.fuchsia)
                        .padding(.horizontal, 10).frame(height: 26)
                        .background(Theme.pinkSoft, in: Capsule())
                } else {
                    Image(systemName: "play.circle.fill").font(Theme.text(.symbolXL)).foregroundStyle(Theme.teal)
                        .accessibilityHidden(true)
                }
            }
            .card(padding: 12, radius: 20)
        }
        .buttonStyle(.plain)
        .accessibilityHint(locked ? "bi'+ ile açılır" : "Seansı başlatır")
    }
}
