import SwiftUI

/// A neighbor's island as the archipelago shows it. Only the count of today's habits is
/// shared, never which ones.
nonisolated struct Neighbor: Identifiable, Hashable, Sendable {
    let id: String
    let nickname: String
    let level: Int
    let streak: Int
    let drops: Int
    let done: Int
    let total: Int
}

/// Friends and shared islands need a backend that does not exist yet. Until then the
/// screens run on these sample neighbors, and the UI says so.
nonisolated enum SampleCircle {
    static let name = "Sabah Koyu"
    static let neighbors = [
        Neighbor(id: "ay", nickname: "ay", level: 4, streak: 21, drops: 88, done: 3, total: 4),
        Neighbor(id: "limon", nickname: "limon", level: 2, streak: 5, drops: 19, done: 2, total: 3),
        Neighbor(id: "deniz", nickname: "deniz", level: 5, streak: 34, drops: 140, done: 4, total: 4),
        Neighbor(id: "nar", nickname: "nar", level: 3, streak: 0, drops: 41, done: 0, total: 3),
    ]
}

/// The "Takımada" tab: the shared island and the neighbors. A bi'+ feature.
struct CircleView: View {
    @Environment(AppModel.self) private var model
    @State private var showsPaywall = false
    @State private var nudged: Set<String> = []

    private var neighbors: [Neighbor] { SampleCircle.neighbors }
    private var activeCount: Int { neighbors.filter { $0.done > 0 }.count + (model.doneToday > 0 ? 1 : 0) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Takımadan").font(Theme.display(30))
                        Spacer()
                        ShareLink(item: "bi' ile wellness adamı büyütüyorum. Takımadama katıl!") {
                            Text("Davet et").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.teal)
                                .padding(.horizontal, 16).frame(height: 44)
                                .overlay(Capsule().stroke(Theme.teal, lineWidth: 1.5))
                        }
                    }
                    if model.premium {
                        shared
                        Text("Komşu adalar").font(.system(size: 15, weight: .semibold))
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                            ForEach(neighbors) { neighbor in tile(neighbor) }
                        }
                        Text("Örnek veriler. Gerçek arkadaşlar, bağlantı kurulunca burada görünecek.")
                            .font(.system(size: 13)).foregroundStyle(Theme.muted)
                    } else {
                        locked
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .foregroundStyle(Theme.ink)
            .background(Theme.ground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Neighbor.self) { VisitView(neighbor: $0) }
        }
        .sheet(isPresented: $showsPaywall) {
            PaywallView(onClose: { showsPaywall = false }, onSubscribe: {
                model.setPremium(true)
                showsPaywall = false
            })
        }
    }

    private var shared: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                IslandView(items: 2, height: 64, showsSky: false).frame(width: 84)
                VStack(alignment: .leading, spacing: 2) {
                    Text("ORTAK ADA").font(.system(size: 13, weight: .semibold))
                    Text(SampleCircle.name).font(Theme.display(22))
                    Text("\(neighbors.count + 1) kişi").font(.system(size: 13)).foregroundStyle(Theme.onTeal)
                }
            }
            HStack(spacing: 6) {
                ForEach(0..<(neighbors.count + 1), id: \.self) { index in
                    Capsule().fill(index < activeCount ? Theme.pink : Theme.tealDark).frame(height: 8)
                }
            }
            Text("Bugün \(activeCount) / \(neighbors.count + 1) kişi adasını suladı.").font(.system(size: 14))
        }
        .foregroundStyle(Color.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.teal, in: RoundedRectangle(cornerRadius: 24))
    }

    private func tile(_ neighbor: Neighbor) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            IslandView(items: neighbor.done, height: 56, showsSky: false).frame(width: 80)
                .saturation(neighbor.done == 0 ? 0.2 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(neighbor.nickname).font(.system(size: 15, weight: .semibold))
                Text("Seviye \(neighbor.level) · \(neighbor.done == 0 ? "bugün kuru" : "bugün suladı")")
                    .font(.system(size: 13)).foregroundStyle(Theme.muted)
            }
            if neighbor.done == 0 {
                Button { nudged.insert(neighbor.id) } label: {
                    Text(nudged.contains(neighbor.id) ? "Dürtüldü" : "Dürt")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.teal)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .overlay(Capsule().stroke(Theme.teal, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .disabled(nudged.contains(neighbor.id))
            } else {
                NavigationLink(value: neighbor) {
                    Text("Ziyaret et").font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.tealSoft, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .card(padding: 14, radius: 20)
    }

    private var locked: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.fill").font(.system(size: 26)).foregroundStyle(Theme.pink)
            Text("Takımada bi'+ ile açılır").font(Theme.display(22)).multilineTextAlignment(.center)
            Text("Arkadaşlarının adalarını gez, ortak adanızı beraber büyütün.")
                .font(.system(size: 14)).foregroundStyle(Theme.onTeal).multilineTextAlignment(.center)
            PrimaryButton(title: "bi'+ ile aç", kind: .pink) { showsPaywall = true }
        }
        .foregroundStyle(Color.white)
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Theme.teal, in: RoundedRectangle(cornerRadius: 24))
    }
}

/// A neighbor's island: look, leave a drop, applaud. No messages.
struct VisitView: View {
    let neighbor: Neighbor
    @State private var leftDrop = false
    @State private var applauded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ZStack(alignment: .topLeading) {
                    IslandView(items: neighbor.done)
                    HStack(spacing: 6) {
                        chip("\(neighbor.streak) gün seri")
                        chip("\(neighbor.drops + (leftDrop ? 1 : 0)) damla")
                    }
                    .padding(14)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Bugün \(neighbor.done) / \(neighbor.total) bi' şey yaptı")
                            .font(.system(size: 15, weight: .semibold))
                        Spacer()
                        Text("Detaylar ona özel").font(.system(size: 13)).foregroundStyle(Theme.muted)
                    }
                    HStack(spacing: 6) {
                        ForEach(0..<neighbor.total, id: \.self) { index in
                            Capsule().fill(index < neighbor.done ? Theme.teal : Theme.hairline).frame(height: 8)
                        }
                    }
                }
                .card()
                HStack(spacing: 10) {
                    PrimaryButton(title: leftDrop ? "Damla bırakıldı" : "Damla bırak", kind: .fuchsia, isEnabled: !leftDrop) {
                        leftDrop = true
                    }
                    Button { applauded = true } label: {
                        Text(applauded ? "Alkışlandı" : "Alkışla")
                            .font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.teal)
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .overlay(Capsule().stroke(Theme.teal, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .disabled(applauded)
                }
                Text("Günde her adaya bi' damla bırakabilirsin. Mesaj ve yorum yok.")
                    .font(.system(size: 13)).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("\(neighbor.nickname) adası")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func chip(_ text: String) -> some View {
        Text(text).font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 12).frame(height: 30)
            .background(Color.white, in: Capsule())
    }
}
