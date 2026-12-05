import SwiftUI

/// The "Ben" tab: the week at a glance, settings, and deleting one's data.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var showsPaywall = false
    @State private var confirmsDelete = false

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Circle().fill(Theme.avatars[min(max(model.state.avatar, 0), Theme.avatars.count - 1)])
                        .frame(width: 60, height: 60)
                        .overlay(Text(model.state.nickname.prefix(1).uppercased())
                            .font(Theme.display(26)).foregroundStyle(Color.white))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.state.nickname).font(Theme.display(26))
                        Text("\(model.streak) gün seri · \(model.state.drops) damla")
                            .font(.system(size: 13)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    if !model.premium {
                        Button { showsPaywall = true } label: {
                            Text("bi'+").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.white)
                                .padding(.horizontal, 14).frame(height: 44)
                                .background(Theme.fuchsia, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                week
                VStack(spacing: 0) {
                    Toggle("Kalori takibi", isOn: $model.state.calorieTracking).frame(minHeight: 54)
                    Divider()
                    Toggle("Döngü takibi", isOn: $model.state.cycleTracking).frame(minHeight: 54)
                    Divider()
                    HStack {
                        Text("Hatırlatma")
                        Spacer()
                        Text(model.state.reminderHour.map { String(format: "%02d.00", $0) } ?? "Kapalı")
                            .foregroundStyle(Theme.teal)
                    }
                    .frame(minHeight: 54)
                    if model.premium {
                        Divider()
                        Button("bi'+ üyeliğini kapat (deneme)") { model.setPremium(false) }
                            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                    }
                }
                .font(.system(size: 15, weight: .semibold))
                .tint(Theme.teal)
                .padding(.horizontal, 12)
                .card(padding: 4)
                Button("Hesabımı ve verilerimi sil", role: .destructive) { confirmsDelete = true }
                    .font(.system(size: 14, weight: .medium))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
        .onChange(of: model.state.calorieTracking) { model.commit() }
        .onChange(of: model.state.cycleTracking) { model.commit() }
        .sheet(isPresented: $showsPaywall) {
            PaywallView(onClose: { showsPaywall = false }, onSubscribe: {
                model.setPremium(true)
                showsPaywall = false
            })
        }
        .confirmationDialog("Bütün verilerin silinsin mi?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Sil", role: .destructive) { Task { await model.deleteEverything() } }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Alışkanlıkların, günlüklerin ve adan kalıcı olarak silinir. Geri alınamaz.")
        }
    }

    private var week: some View {
        let days = model.state.lastWeek(today: model.todayKey)
        let active = days.filter { !$0.done.isEmpty }.count
        let total = days.reduce(0) { $0 + $1.done.count }
        let moods = days.compactMap(\.mood)
        let common = Mood.allCases.max { first, second in
            moods.filter { $0 == first }.count < moods.filter { $0 == second }.count
        }
        return VStack(alignment: .leading, spacing: 10) {
            Text("Son 7 gün").font(.system(size: 15, weight: .semibold))
            HStack(spacing: 8) {
                stat("\(active) / 7", "aktif gün")
                stat("\(total)", "bi' şey")
                stat(moods.isEmpty ? "–" : (common?.title ?? "–"), "en sık ruh hali")
            }
        }
        .card()
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.display(20))
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.ground, in: RoundedRectangle(cornerRadius: 14))
    }
}
