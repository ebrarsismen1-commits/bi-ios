import SwiftUI

/// The "Bugün" tab: how the day feels and a line of journal.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var note = ""
    @FocusState private var noteFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.muted)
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
                VStack(alignment: .leading, spacing: 6) {
                    Text("Günlük").font(.system(size: 15, weight: .semibold))
                    TextField("Bugünden bi' cümle yaz…", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($noteFocused)
                        .padding(14)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1.5))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bugün \(model.doneToday) / \(model.state.habits.count) bi' şey")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Hedefin günde \(model.state.pace.dailyTarget). Serin \(model.streak) gün.")
                        .font(.system(size: 13)).foregroundStyle(Theme.muted)
                }
                .card()
                Text("Beslenme, hareket ve rehberli seanslar bir sonraki sürümde buraya gelecek.")
                    .font(.system(size: 13)).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
        .onAppear { note = model.today.note }
        .onChange(of: noteFocused) { _, focused in
            if !focused { saveNote() }
        }
        .onDisappear(perform: saveNote)
    }

    private func saveNote() {
        guard note != model.today.note else { return }
        var log = model.today
        log.note = String(note.prefix(500))
        model.today = log
    }
}
