import SwiftUI

/// The "Takımada" tab: the shared island and the neighbors. A bi'+ feature.
struct CircleView: View {
    @Environment(AppModel.self) private var model
    @State private var showsPaywall = false
    @State private var newName = ""
    @State private var code = ""
    @State private var confirmsLeave = false

    private var circle: CircleModel { model.circle }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Takımadanız").font(Theme.display(30))
                        Spacer()
                        if model.premium, case .member(let archipelago) = circle.status {
                            ShareLink(item: archipelago.invitation) {
                                Text("Davet et").font(Theme.text(.label, .semibold)).foregroundStyle(Theme.teal)
                                    .padding(.horizontal, 16).frame(height: 44)
                                    .overlay(Capsule().stroke(Theme.teal, lineWidth: 1.5))
                            }
                        }
                    }
                    if model.premium { content } else { locked }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .foregroundStyle(Theme.ink)
            .background(Theme.ground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Neighbor.self) { VisitView(neighborID: $0.id) }
        }
        .sheet(isPresented: $showsPaywall) {
            PaywallView(onClose: { showsPaywall = false }, onUnlocked: { showsPaywall = false })
        }
        .confirmationDialog("Takımadadan ayrılsın mı?", isPresented: $confirmsLeave, titleVisibility: .visible) {
            Button("Ayrıl", role: .destructive) { Task { await circle.leave() } }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Komşuların seni artık görmez. Davet koduyla yeniden katılabilirsin.")
        }
    }

    @ViewBuilder private var content: some View {
        switch circle.status {
        case .unavailable:
            note("Takımada şu an kullanılamıyor. Hazır olunca burada açılacak.")
        case .loading:
            ProgressView().frame(maxWidth: .infinity, minHeight: 120)
        case .none:
            setup
        case .member(let archipelago):
            shared(archipelago)
            if archipelago.neighbors.isEmpty {
                note("Henüz komşun yok. \"Davet et\" ile kodunu paylaş: \(archipelago.code)")
            } else {
                Text("Komşu adalar").font(Theme.text(.body, .semibold))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                    ForEach(archipelago.neighbors) { neighbor in tile(neighbor, in: archipelago) }
                }
            }
            if let error = circle.error { errorText(error) }
            Button("Takımadadan ayrıl") { confirmsLeave = true }
                .font(Theme.text(.label, .medium)).foregroundStyle(Theme.fuchsia)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    /// No archipelago yet: start one or join a friend's with their code.
    private var setup: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Ortak ada kur").font(Theme.text(.body, .semibold))
                field("Takımadanın adı, örn. Sabah Koyu", text: $newName)
                PrimaryButton(title: "Kur", isEnabled: !newName.trimmingCharacters(in: .whitespaces).isEmpty && !circle.isWorking) {
                    Task { await circle.create(name: newName) }
                }
            }
            .card()
            VStack(alignment: .leading, spacing: 8) {
                Text("Davet koduyla katıl").font(Theme.text(.body, .semibold))
                field("6 haneli kod", text: $code)
                    .onChange(of: code) { _, value in
                        let clean = String(value.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(6))
                        if clean != value { code = clean }
                    }
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                PrimaryButton(title: "Katıl", kind: .fuchsia, isEnabled: code.count == 6 && !circle.isWorking) {
                    Task { await circle.join(code: code) }
                }
            }
            .card()
            if let error = circle.error { errorText(error) }
            Text("En fazla 8 kişi. Komşuların yalnızca takma adını ve kaç bi' şey yaptığını görür.")
                .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
        }
    }

    private func shared(_ archipelago: Archipelago) -> some View {
        let active = archipelago.activeCount(selfDoneToday: model.doneToday)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                IslandView(items: min(active, 4), height: 64, showsSky: false).frame(width: 84)
                VStack(alignment: .leading, spacing: 2) {
                    Text("ORTAK ADA").font(Theme.text(.footnote, .semibold))
                    Text(archipelago.name).font(Theme.display(22))
                    Text("\(archipelago.memberCount) kişi · kod \(archipelago.code)")
                        .font(Theme.text(.footnote)).foregroundStyle(Theme.onTeal)
                }
            }
            HStack(spacing: 6) {
                ForEach(0..<archipelago.memberCount, id: \.self) { index in
                    Capsule().fill(index < active ? Theme.pink : Theme.tealDark).frame(height: 8)
                }
            }
            Text("Bugün \(active) / \(archipelago.memberCount) kişi adasını suladı.").font(Theme.text(.label))
            if let received = receivedLine(archipelago) {
                Text(received).font(Theme.text(.footnote, .semibold)).foregroundStyle(Color.white)
            }
        }
        .foregroundStyle(Color.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.teal, in: RoundedRectangle(cornerRadius: 24))
    }

    private func receivedLine(_ archipelago: Archipelago) -> String? {
        let parts = [
            archipelago.received[.drop].map { "\($0) damla" },
            archipelago.received[.applause].map { "\($0) alkış" },
            archipelago.received[.nudge].map { "\($0) selam" },
        ].compactMap { $0 }
        return parts.isEmpty ? nil : "Bugün sana: " + parts.joined(separator: " · ")
    }

    private func tile(_ neighbor: Neighbor, in archipelago: Archipelago) -> some View {
        let nudged = archipelago.hasSent(.nudge, to: neighbor.id)
        return VStack(alignment: .leading, spacing: 8) {
            IslandView(items: neighbor.done, height: 56, showsSky: false).frame(width: 80)
                .saturation(neighbor.done == 0 ? 0.2 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(neighbor.nickname).font(Theme.text(.body, .semibold))
                Text("Seviye \(neighbor.level) · \(neighbor.done == 0 ? "bugün henüz sulamadı" : "bugün suladı")")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
            }
            if neighbor.done == 0 {
                Button { Task { await circle.send(.nudge, to: neighbor.id) } } label: {
                    Text(nudged ? "Selam gönderildi" : "Selam gönder")
                        .font(Theme.text(.label, .semibold)).foregroundStyle(Theme.teal)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .overlay(Capsule().stroke(Theme.teal, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .disabled(nudged || circle.isWorking)
            } else {
                NavigationLink(value: neighbor) {
                    Text("Ziyaret et").font(Theme.text(.label, .semibold))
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
            Image(systemName: "lock.fill").font(Theme.text(.symbolXL)).foregroundStyle(Theme.pink)
            Text("Takımada bi'+ ile açılır").font(Theme.display(22)).multilineTextAlignment(.center)
            Text("Arkadaşlarının adalarını gez, ortak adanızı beraber büyütün.")
                .font(Theme.text(.label)).foregroundStyle(Theme.onTeal).multilineTextAlignment(.center)
            PrimaryButton(title: "bi'+ ile aç", kind: .pink) { showsPaywall = true }
        }
        .foregroundStyle(Color.white)
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Theme.teal, in: RoundedRectangle(cornerRadius: 24))
    }

    private func field(_ prompt: String, text: Binding<String>) -> some View {
        TextField(prompt, text: text)
            .padding(.horizontal, 16)
            .frame(height: 54)
            .background(Theme.ground, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1.5))
    }

    private func note(_ text: String) -> some View {
        Text(text).font(Theme.text(.label)).foregroundStyle(Theme.muted).card()
    }

    private func errorText(_ error: CircleError) -> some View {
        Text(error.message).font(Theme.text(.footnote, .semibold)).foregroundStyle(Theme.fuchsia)
    }
}

/// A neighbor's island: look, leave a drop, applaud. No messages.
struct VisitView: View {
    let neighborID: String
    @Environment(AppModel.self) private var model

    private var archipelago: Archipelago? {
        if case .member(let archipelago) = model.circle.status { return archipelago }
        return nil
    }

    var body: some View {
        Group {
            if let archipelago, let neighbor = archipelago.neighbors.first(where: { $0.id == neighborID }) {
                visit(neighbor, in: archipelago)
            } else {
                Text("Bu ada artık takımadanda değil.").font(Theme.text(.label)).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private func visit(_ neighbor: Neighbor, in archipelago: Archipelago) -> some View {
        let leftDrop = archipelago.hasSent(.drop, to: neighbor.id)
        let applauded = archipelago.hasSent(.applause, to: neighbor.id)
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ZStack(alignment: .topLeading) {
                    IslandView(items: neighbor.done)
                    HStack(spacing: 6) {
                        chip("\(neighbor.streak) gün seri")
                        chip("\(neighbor.drops) damla")
                    }
                    .padding(14)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Bugün \(neighbor.done) / \(neighbor.total) bi' şey yaptı")
                            .font(Theme.text(.body, .semibold))
                        Spacer()
                        Text("Detaylar ona özel").font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    }
                    HStack(spacing: 6) {
                        ForEach(0..<max(neighbor.total, 1), id: \.self) { index in
                            Capsule().fill(index < neighbor.done ? Theme.teal : Theme.hairline).frame(height: 8)
                        }
                    }
                }
                .card()
                HStack(spacing: 10) {
                    PrimaryButton(title: leftDrop ? "Damla bırakıldı" : "Damla bırak", kind: .fuchsia,
                                  isEnabled: !leftDrop && !model.circle.isWorking) {
                        Task { await model.circle.send(.drop, to: neighbor.id) }
                    }
                    Button { Task { await model.circle.send(.applause, to: neighbor.id) } } label: {
                        Text(applauded ? "Alkışlandı" : "Alkışla")
                            .font(Theme.text(.headline, .semibold)).foregroundStyle(Theme.teal)
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .overlay(Capsule().stroke(Theme.teal, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .disabled(applauded || model.circle.isWorking)
                }
                if let error = model.circle.error {
                    Text(error.message).font(Theme.text(.footnote, .semibold)).foregroundStyle(Theme.fuchsia)
                }
                Text("Günde her adaya bi' damla bırakabilirsin. Mesaj ve yorum yok.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .navigationTitle("\(neighbor.nickname) adası")
    }

    private func chip(_ text: String) -> some View {
        Text(text).font(Theme.text(.footnote, .semibold))
            .padding(.horizontal, 12).frame(height: 30)
            .background(Color.white, in: Capsule())
    }
}
