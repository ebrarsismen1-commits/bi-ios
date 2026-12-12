import StoreKit
import SwiftUI

/// The "Ben" tab: the week at a glance, settings, and deleting one's data.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var showsPaywall = false
    @State private var confirmsDelete = false
    @State private var isDeleting = false
    @State private var deleteFailed = false
    @State private var showsRename = false
    @State private var newNickname = ""
    @State private var managesSubscription = false

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Circle().fill(Theme.avatars[min(max(model.state.avatar, 0), Theme.avatars.count - 1)])
                        .frame(width: 60, height: 60)
                        .overlay(Text(model.state.nickname.prefix(1).uppercased())
                            .font(Theme.display(26)).foregroundStyle(Theme.onAvatar(model.state.avatar)))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Button {
                            newNickname = model.state.nickname
                            showsRename = true
                        } label: {
                            HStack(spacing: 6) {
                                Text(model.state.nickname).font(Theme.display(26))
                                Image(systemName: "pencil").font(Theme.text(.label, .semibold))
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Takma adını değiştir")
                        Text("\(model.streak) gün seri · \(model.state.drops) damla")
                            .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    if !model.premium {
                        Button { showsPaywall = true } label: {
                            Text("bi'+").font(Theme.text(.label, .semibold)).foregroundStyle(Color.white)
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
                        Menu {
                            ForEach([8, 9, 13, 18, 21], id: \.self) { hour in
                                Button(String(format: "%02d.00", hour)) { model.setReminder(hour: hour) }
                            }
                            Button("Kapalı") { model.setReminder(hour: nil) }
                        } label: {
                            Text(model.state.reminderHour.map { String(format: "%02d.00", $0) } ?? "Kapalı")
                                .foregroundStyle(Theme.teal).frame(minWidth: 64, minHeight: 44, alignment: .trailing)
                        }
                    }
                    .frame(minHeight: 54)
                    if model.reminders.isDenied, model.state.reminderHour != nil {
                        // The hour stays saved; iOS only lets the person turn notifications back on.
                        Button("Bildirimler kapalı. Ayarlar'dan açabilirsin.") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(Theme.text(.footnote, .medium))
                        .foregroundStyle(Theme.fuchsia)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    if model.premium {
                        Divider()
                        Button("Aboneliği yönet") { managesSubscription = true }
                            .foregroundStyle(Theme.teal)
                            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                    }
                }
                .font(Theme.text(.body, .semibold))
                .tint(Theme.teal)
                .padding(.horizontal, 12)
                .card(padding: 4)
                AppleHealthCard(steps: model.steps)
                Link("Gizlilik politikası", destination: Legal.privacy)
                    .font(Theme.text(.label, .medium))
                    .foregroundStyle(Theme.teal)
                    .frame(maxWidth: .infinity, minHeight: 44)
                Button(role: .destructive) { confirmsDelete = true } label: {
                    HStack(spacing: 8) {
                        if isDeleting { ProgressView() }
                        Text(isDeleting ? "Siliniyor…" : "Hesabımı ve verilerimi sil")
                    }
                }
                .disabled(isDeleting)
                    .font(Theme.text(.label, .medium))
                    .foregroundStyle(Theme.fuchsia)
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
            PaywallView(onClose: { showsPaywall = false }, onUnlocked: { showsPaywall = false })
        }
        .manageSubscriptionsSheet(isPresented: $managesSubscription)
        .onChange(of: managesSubscription) { _, open in
            if !open { Task { await model.purchases.refresh() } }
        }
        .alert("Takma adın", isPresented: $showsRename) {
            TextField("Takma ad", text: $newNickname)
            Button("Kaydet") { model.rename(newNickname) }
            Button("Vazgeç", role: .cancel) {}
        }
        .confirmationDialog("Hesabın ve bütün verilerin silinsin mi?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                Task {
                    isDeleting = true
                    defer { isDeleting = false }
                    do { try await model.deleteEverything() } catch { deleteFailed = true }
                }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Alışkanlıkların, günlüklerin, adan ve takımada üyeliğin kalıcı olarak silinir. Abonelik Apple Hesabından ayrıca iptal edilir. Geri alınamaz.")
        }
        .alert("Silinemedi", isPresented: $deleteFailed) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Sunucuya ulaşılamadı, hiçbir şey silinmedi. İnternet bağlantını kontrol edip tekrar dene.")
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
            Text("Son 7 gün").font(Theme.text(.body, .semibold))
            HStack(spacing: 8) {
                stat("\(active) / 7", "aktif gün")
                stat("\(total)", "bi' şey")
                stat(moods.isEmpty ? "–" : (common?.title ?? "–"), "en sık ruh hali")
            }
            let summary = WeekSummary.make(model.state, today: model.todayKey)
            if !summary.rows.isEmpty {
                VStack(spacing: 8) {
                    ForEach(summary.rows, id: \.title) { row in
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.title).font(Theme.text(.label))
                            Spacer()
                            Text(row.value).font(Theme.text(.label, .semibold))
                            if let previous = row.previous {
                                Text("geçen hafta \(previous)").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            ShareLink(item: "bi' ile bu hafta \(active) gün aktiftim ve \(total) bi' şey yaptım.") {
                Text("Haftamı paylaş").font(Theme.text(.label, .semibold)).foregroundStyle(Theme.teal)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .overlay(Capsule().stroke(Theme.teal, lineWidth: 1.5))
            }
        }
        .card()
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.display(20))
            Text(label).font(Theme.text(.caption)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.ground, in: RoundedRectangle(cornerRadius: 14))
    }
}
