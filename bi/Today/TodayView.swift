import SwiftUI

/// The "Bugün" tab: mood, journal, the cycle card, shortcuts to nutrition and fitness,
/// and guided sessions.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var note = ""
    @State private var session: GuidedSession?
    @State private var showsPaywall = false
    @FocusState private var noteFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "tr_TR"))))
                            .font(Theme.text(.label, .medium)).foregroundStyle(Theme.muted)
                        Text("Bugün nasılsın?").font(Theme.display(30))
                    }
                    HStack(spacing: 6) {
                        ForEach(Mood.allCases) { mood in
                            Pill(title: mood.title, isSelected: model.today.mood == mood) {
                                var log = model.today
                                log.mood = log.mood == mood ? nil : mood
                                model.today = log
                            }
                        }
                    }
                    checkIn
                    if let insight = WeekSummary.sleepAndMood(model.state, today: model.todayKey) {
                        insightCard(insight)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Günlük").font(Theme.text(.body, .semibold))
                        TextField("Bugünden bi' cümle yaz…", text: $note, axis: .vertical)
                            .lineLimit(3...6)
                            .focused($noteFocused)
                            .padding(14)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1.5))
                    }
                    if model.state.cycleTracking { cycle }
                    HStack(spacing: 10) {
                        NavigationLink { NutritionView() } label: {
                            shortcut("Beslenme", nutritionLine)
                        }
                        NavigationLink { FitnessView() } label: {
                            shortcut("Hareket", "\(model.today.activeMinutes) dk · \(model.today.workouts.count) antrenman")
                        }
                    }
                    .buttonStyle(.plain)
                    if let assistant = model.assistant {
                        NavigationLink { ChatView(assistant: assistant) } label: { chatCard }
                            .buttonStyle(.plain)
                    }
                    Text("Bugün için bi' seans").font(Theme.text(.body, .semibold))
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(Array(Catalog.sessions.enumerated()), id: \.element.id) { index, item in
                            sessionCard(item, isFree: index == 0)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .foregroundStyle(Theme.ink)
            .background(Theme.ground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .onAppear { note = model.today.note }
        .onChange(of: noteFocused) { _, focused in
            if !focused { saveNote() }
        }
        .onDisappear(perform: saveNote)
        .fullScreenCover(item: $session) { item in
            SessionView(session: item) { model.finish(item) }
        }
        .sheet(isPresented: $showsPaywall) {
            PaywallView(onClose: { showsPaywall = false }, onUnlocked: { showsPaywall = false })
        }
    }

    /// Sleep, energy and stress: one tap each, tapped again to clear.
    private var checkIn: some View {
        VStack(alignment: .leading, spacing: 12) {
            checkInRow("Dün gece kaç saat uyudun?") {
                ForEach(SleepHours.choices, id: \.self) { hours in
                    Pill(title: SleepHours.title(hours), isSelected: model.today.sleepHours == hours) {
                        model.setSleep(hours)
                    }
                }
            }
            checkInRow("Enerjin") {
                ForEach(Level.allCases) { level in
                    Pill(title: level.energyTitle, isSelected: model.today.energy == level) { model.setEnergy(level) }
                }
            }
            checkInRow("Stresin") {
                ForEach(Level.allCases) { level in
                    Pill(title: level.stressTitle, isSelected: model.today.stress == level) { model.setStress(level) }
                }
            }
        }
        .card(padding: 14, radius: 18)
    }

    private func checkInRow(_ title: String, @ViewBuilder pills: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Theme.text(.label, .semibold))
            HStack(spacing: 6) { pills() }
        }
    }

    private func insightCard(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "moon.stars.fill")
                .font(Theme.text(.title))
                .foregroundStyle(Theme.teal)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Senin kayıtlarından").font(Theme.text(.label, .semibold)).foregroundStyle(Theme.muted)
                Text(text).font(Theme.text(.callout)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.tealSoft, in: RoundedRectangle(cornerRadius: 18))
    }

    private var nutritionLine: String {
        if model.state.calorieTracking { return "\(model.today.kcalEaten) kcal · \(model.today.water) bardak su" }
        return "\(model.today.meals.count) öğün · \(model.today.water) bardak su"
    }

    private func shortcut(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Theme.text(.body, .semibold))
            Text(detail).font(Theme.text(.footnote)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .card(padding: 14, radius: 18)
    }

    private var chatCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "bubble.left.and.text.bubble.right.fill")
                .font(Theme.text(.title))
                .foregroundStyle(Theme.fuchsia)
                .frame(width: 48, height: 48)
                .background(Theme.pinkSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("bi' ile konuş").font(Theme.text(.body, .semibold))
                Text("Uyku, stres, beslenme… aklına takılanı sor.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(Theme.text(.label, .semibold)).foregroundStyle(Theme.muted)
                .accessibilityHidden(true)
        }
        .card(padding: 14, radius: 18)
    }

    /// Shows only what the person entered: the day count since they marked a start.
    private var cycle: some View {
        let day = model.state.cycleStart.flatMap { DayKey.days(from: $0, to: model.todayKey) }.map { $0 + 1 }
        return HStack(spacing: 14) {
            Text(day.map { "\($0)" } ?? "–")
                .font(Theme.display(22))
                .frame(width: 64, height: 64)
                .overlay(Circle().stroke(Theme.pinkSoft, lineWidth: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(day.map { "Döngünün \($0). günü" } ?? "Döngü takibi").font(Theme.text(.body, .semibold))
                Text("Reglin başladığı gün işaretle; günleri biz sayarız.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
            Button { model.startCycleToday() } label: {
                Image(systemName: "plus").font(Theme.text(.headline, .bold))
                    .frame(width: 44, height: 44).background(Theme.pinkSoft, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Regl bugün başladı")
        }
        .card()
    }

    private func sessionCard(_ item: GuidedSession, isFree: Bool) -> some View {
        let locked = !isFree && !model.premium
        return Button {
            if locked { showsPaywall = true } else { session = item }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: locked ? "lock.fill" : "play.fill")
                    .font(Theme.text(.body, .bold))
                    .foregroundStyle(isFree ? Theme.ink : Theme.fuchsia)
                    .frame(width: 36, height: 36)
                    .background(isFree ? Theme.pink : Color.white, in: Circle())
                Spacer(minLength: 12)
                Text(item.title).font(Theme.text(.callout, .semibold))
                Text(locked ? "bi'+ ile açılır" : item.subtitle).font(Theme.text(.footnote)).opacity(0.9)
            }
            .foregroundStyle(Color.white)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .leading)
            .background(isFree ? Theme.teal : Theme.fuchsia, in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }

    private func saveNote() {
        guard note != model.today.note else { return }
        var log = model.today
        log.note = String(note.prefix(500))
        model.today = log
    }
}
