import SwiftUI

/// Today's workouts and the last seven days of active minutes.
struct FitnessView: View {
    @Environment(AppModel.self) private var model
    @State private var showsAdd = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    stepsStat
                    stat("Aktif süre", "\(model.today.activeMinutes) dk", "bugün")
                    stat("Yakılan", "\(model.today.kcalBurned)", "kcal, tahmini")
                }
                week
                workouts
                PrimaryButton(title: "Antrenman ekle", kind: .fuchsia) { showsAdd = true }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("Hareket")
        .sheet(isPresented: $showsAdd) { AddWorkoutView() }
        .task(id: model.todayKey) { await model.steps.refresh() }
    }

    /// Steps from Health. Until the person connects it, tapping the card asks.
    @ViewBuilder private var stepsStat: some View {
        let steps = model.steps
        switch steps.access {
        case .unavailable:
            stat("Adım", "–", "Sağlık yok")
        case .notAsked:
            Button { Task { await steps.connect() } } label: {
                stat("Adım", "–", "Sağlık'a bağla")
            }
            .buttonStyle(.plain)
            .accessibilityHint("Sağlık'tan adım sayını okumak için izin ister")
        case .asked:
            stat("Adım", steps.today.map(StepCounter.format) ?? "–", "Sağlık'tan")
        }
    }

    private func stat(_ label: String, _ value: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(Theme.text(.caption, .medium)).foregroundStyle(Theme.muted)
            Text(value).font(Theme.display(22)).minimumScaleFactor(0.7).lineLimit(1)
            Text(note).font(Theme.text(.caption)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .card(padding: 12, radius: 18)
    }

    private var week: some View {
        let days = model.state.lastWeek(today: model.todayKey)
        let minutes = days.map(\.activeMinutes)
        let top = max(minutes.max() ?? 0, 1)
        let active = minutes.filter { $0 > 0 }.count
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Son 7 gün").font(Theme.text(.body, .semibold))
                Spacer()
                Text("\(active) hareketli gün").font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
            }
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(minutes.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 8)
                        .fill(minutes[index] == 0 ? Theme.hairline : (index == 6 ? Theme.teal : Theme.turquoise))
                        .frame(height: max(CGFloat(minutes[index]) / CGFloat(top) * 90, 6))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 90, alignment: .bottom)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Son 7 günde \(active) hareketli gün")
        }
        .card()
    }

    private var workouts: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.today.workouts.isEmpty {
                Text("Bugün henüz antrenman eklemedin.")
                    .font(Theme.text(.label)).foregroundStyle(Theme.muted).frame(minHeight: 56)
            }
            ForEach(model.today.workouts) { workout in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(workout.kind.title).font(Theme.text(.body, .semibold))
                        Text("\(workout.minutes) dakika · \(workout.tempo.title.lowercased()) tempo")
                            .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Text("\(workout.kcal) kcal").font(Theme.text(.body, .semibold))
                    Button { model.removeWorkout(workout) } label: {
                        Image(systemName: "xmark.circle.fill").font(Theme.text(.title))
                            .foregroundStyle(Theme.muted).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("\(workout.kind.title) sil")
                }
                .frame(minHeight: 58)
                if workout != model.today.workouts.last { Divider() }
            }
        }
        .padding(.horizontal, 12)
        .card(padding: 4)
    }
}

/// The sheet for logging a workout.
struct AddWorkoutView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var kind: WorkoutKind = .yuruyus
    @State private var minutes = 20
    @State private var tempo: Tempo = .orta

    private let durations = [10, 20, 30, 45]
    private var estimate: Int { kind.estimate(minutes: minutes, tempo: tempo) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Ne yaptın?").font(Theme.text(.body, .semibold))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(WorkoutKind.allCases) { option in
                            Button { kind = option } label: {
                                Text(option.title)
                                    .font(Theme.text(.body, kind == option ? .semibold : .medium))
                                    .frame(maxWidth: .infinity, minHeight: 68)
                                    .background(kind == option ? Theme.tealSoft : Color.white,
                                                in: RoundedRectangle(cornerRadius: 18))
                                    .overlay(RoundedRectangle(cornerRadius: 18)
                                        .stroke(kind == option ? Theme.teal : Theme.line, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(kind == option ? .isSelected : [])
                        }
                    }
                    Text("Ne kadar sürdü?").font(Theme.text(.body, .semibold))
                    HStack(spacing: 8) {
                        ForEach(durations, id: \.self) { value in
                            Pill(title: "\(value) dk", isSelected: minutes == value) { minutes = value }
                        }
                    }
                    Text("Tempo").font(Theme.text(.body, .semibold))
                    HStack(spacing: 8) {
                        ForEach(Tempo.allCases) { option in
                            Pill(title: option.title, isSelected: tempo == option) { tempo = option }
                        }
                    }
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tahmini \(estimate) kcal").font(Theme.text(.body, .semibold))
                            Text("Türe, süreye ve tempoya göre kaba bir tahmin.")
                                .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                    }
                    .card(padding: 14, radius: 18)
                    PrimaryButton(title: "Kaydet") {
                        model.addWorkout(Workout(kind: kind, minutes: minutes, tempo: tempo, kcal: estimate))
                        dismiss()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .foregroundStyle(Theme.ink)
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle("Antrenman ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } }
            }
        }
    }
}
