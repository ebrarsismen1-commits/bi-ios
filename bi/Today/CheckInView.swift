import SwiftUI

/// The morning or evening check-in. The morning one also asks about last night's sleep.
struct CheckInView: View {
    @Environment(TodayModel.self) private var today
    @Environment(\.dismiss) private var dismiss
    @State private var part = DayPart.morning
    @State private var energy = 5.0
    @State private var mood = 5.0
    @State private var stress = 5.0
    @State private var sleepHours = 7.5
    @State private var sleepQuality = 5.0

    var body: some View {
        Form {
            Picker("Time of day", selection: $part) {
                Text("Morning").tag(DayPart.morning)
                Text("Evening").tag(DayPart.evening)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            if part == .morning {
                Section("Last night") {
                    Stepper(value: $sleepHours, in: 0.5...16, step: 0.5) {
                        LabeledContent("Sleep", value: Metric.sleep.format(sleepHours))
                    }
                    ScoreRow(title: "Sleep quality", value: $sleepQuality)
                }
                .listRowBackground(Theme.surface)
            }

            Section {
                ScoreRow(title: "Energy", value: $energy)
                ScoreRow(title: "Mood", value: $mood)
                ScoreRow(title: "Stress", value: $stress)
            } header: {
                Text("How do you feel?")
            } footer: {
                Text("1 is the lowest, 10 the highest.")
            }
            .listRowBackground(Theme.surface)

            Section {
                PrimaryButton(title: "Save", isBusy: today.isSaving, action: save)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                if today.saveFailed {
                    Text("Could not save. Check your connection and try again.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.error)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .tint(Theme.accent)
        .navigationTitle("Check-in")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            part = today.suggestedPart
            fill()
        }
        .onChange(of: part) { fill() }
    }

    /// Starts from what was already saved, so opening the form again edits it.
    private func fill() {
        if let saved = today.day?.checkIn(part) {
            energy = Double(saved.energy ?? 5)
            mood = Double(saved.mood ?? 5)
            stress = Double(saved.stress ?? 5)
        }
        if let minutes = today.day?.sleepMinutes { sleepHours = Double(minutes) / 60 }
        if let quality = today.day?.sleepQuality { sleepQuality = Double(quality) }
    }

    private func save() {
        let sleep = part == .morning ? (minutes: Int(sleepHours * 60), quality: Int(sleepQuality)) : nil
        Task {
            if await today.saveCheckIn(part, energy: Int(energy), mood: Int(mood), stress: Int(stress), sleep: sleep) {
                dismiss()
            }
        }
    }
}

/// A 1–10 slider with its number.
private struct ScoreRow: View {
    let title: LocalizedStringKey
    @Binding var value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            LabeledContent(title) {
                Text(Int(value), format: .number)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
            }
            Slider(value: $value, in: 1...10, step: 1)
                .accessibilityLabel(title)
        }
        .padding(.vertical, Theme.Space.small / 2)
    }
}
