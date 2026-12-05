import SwiftUI

/// The home tab: the island on top (locked without bi'+), today's habits below.
struct AdaView: View {
    @Environment(AppModel.self) private var model
    @State private var showsPaywall = false
    @State private var showsAddHabit = false
    @State private var newHabit = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(model.premium ? "\(model.state.nickname) Adası" : "Adam").font(Theme.display(30))
                    Spacer()
                    Text(model.premium ? "bi'+" : "Ücretsiz")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(model.premium ? Color.white : Theme.ink)
                        .padding(.horizontal, 12).frame(height: 32)
                        .background(model.premium ? Theme.fuchsia : Theme.hairline, in: Capsule())
                }
                island
                HStack(alignment: .firstTextBaseline) {
                    Text("Bugün \(model.doneToday) / \(model.state.habits.count)")
                        .font(.system(size: 16, weight: .semibold))
                    Spacer()
                    Text(hint).font(.system(size: 13)).foregroundStyle(Theme.muted)
                }
                VStack(spacing: 8) {
                    ForEach(Array(model.state.habits.enumerated()), id: \.element.id) { index, habit in
                        habitRow(habit, reward: index < Catalog.rewards.count ? Catalog.rewards[index] : nil)
                    }
                    Button { showsAddHabit = true } label: {
                        Text("+ Alışkanlık ekle")
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.teal)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .overlay(RoundedRectangle(cornerRadius: 16)
                                .stroke(Theme.teal, style: StrokeStyle(lineWidth: 1.5, dash: [5])))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
        .sheet(isPresented: $showsPaywall) {
            PaywallView(onClose: { showsPaywall = false }, onSubscribe: {
                model.setPremium(true)
                showsPaywall = false
            })
        }
        .alert("Yeni alışkanlık", isPresented: $showsAddHabit) {
            TextField("örn. 10 sayfa oku", text: $newHabit)
            Button("Ekle") {
                model.addHabit(title: newHabit)
                newHabit = ""
            }
            Button("Vazgeç", role: .cancel) { newHabit = "" }
        }
    }

    private var hint: String {
        let left = model.state.habits.count - model.doneToday
        if model.state.habits.isEmpty { return "Bir alışkanlık ekle" }
        if left == 0 { return "Adan bugün tamam" }
        return model.premium ? "\(left) tane daha, adan büyüsün" : "Alışkanlıklar ücretsiz"
    }

    private var island: some View {
        ZStack(alignment: .topLeading) {
            IslandView(items: model.premium ? model.doneToday : 2)
            if model.premium {
                HStack(spacing: 6) {
                    chip("\(model.streak) gün seri")
                    chip("\(model.state.drops) damla")
                }
                .padding(14)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "lock.fill").font(.system(size: 26)).foregroundStyle(Theme.pink)
                    Text("Wellness adan bi'+ ile açılır").font(Theme.display(22)).multilineTextAlignment(.center)
                    Text("Bugüne kadar \(model.state.drops) damla biriktirdin.")
                        .font(.system(size: 13)).foregroundStyle(Theme.onTeal)
                    Button { showsPaywall = true } label: {
                        Text("bi'+ ile adamı aç")
                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                            .padding(.horizontal, 24).frame(height: 46)
                            .background(Theme.pink, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(Color.white)
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.ink.opacity(0.78), in: RoundedRectangle(cornerRadius: 24))
            }
        }
        .frame(height: 236)
    }

    private func chip(_ text: String) -> some View {
        Text(text).font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 12).frame(height: 30)
            .background(Color.white, in: Capsule())
    }

    private func habitRow(_ habit: Habit, reward: String?) -> some View {
        let done = model.isDone(habit)
        return Button { model.toggle(habit) } label: {
            HStack(spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22)).foregroundStyle(done ? Theme.teal : Theme.line)
                Text(habit.title).font(.system(size: 15, weight: done ? .semibold : .medium))
                Spacer(minLength: 0)
                if model.premium, let reward {
                    Text(reward).font(.system(size: 13)).foregroundStyle(Theme.muted)
                }
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(done ? Theme.tealSoft : Color.white, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(done ? Theme.teal : Theme.line, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(done ? .isSelected : [])
    }
}
