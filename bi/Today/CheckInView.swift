import SwiftUI

/// The morning or evening check-in. The morning one also asks about last night's sleep.
struct CheckInView: View {
    /// The part to open on. Nil follows the clock.
    var opening: DayPart?

    @Environment(TodayModel.self) private var today
    @Environment(\.dismiss) private var dismiss
    @State private var part = DayPart.morning
    @State private var energy = 5
    @State private var mood = 5
    @State private var stress = 5
    @State private var sleepMinutes = 450
    @State private var sleepQuality = 5

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                TodayHeading(eyebrow: "Check-in", title: "How do you feel?", hint: "1 is the lowest, 10 the highest.")
                partChoice
                if part == .morning {
                    VStack(alignment: .leading, spacing: Theme.Space.medium) {
                        Eyebrow(text: "Last night", color: Theme.textSecondary)
                        sleepLength
                        ScoreInput(title: "Sleep quality", systemImage: "moon.stars", value: $sleepQuality)
                    }
                }
                VStack(alignment: .leading, spacing: Theme.Space.medium) {
                    Eyebrow(text: part == .morning ? "This morning" : "This evening", color: Theme.textSecondary)
                    ScoreInput(title: "Energy", systemImage: "bolt", value: $energy)
                    ScoreInput(title: "Mood", systemImage: "face.smiling", value: $mood)
                    ScoreInput(title: "Stress", systemImage: "wind", value: $stress)
                }
            }
            .padding(Theme.Space.large)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Theme.Space.small) {
                if today.saveFailed {
                    MessageBox(text: "Could not save. Check your connection and try again.")
                }
                PrimaryButton(title: "Save", isBusy: today.isSaving, action: save)
            }
            .padding(.horizontal, Theme.Space.large)
            .padding(.vertical, Theme.Space.medium)
            .background(Theme.background)
        }
        .background(Theme.background)
        .navigationTitle("Check-in")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .animation(.default, value: part)
        .onAppear {
            today.saveFailed = false
            part = opening ?? today.suggestedPart
            fill()
        }
        .onChange(of: part) { fill() }
    }

    /// Morning or evening, side by side. A check mark shows the one already saved today.
    private var partChoice: some View {
        HStack(spacing: Theme.Space.medium) {
            partButton(.morning, title: "Morning", systemImage: "sunrise")
            partButton(.evening, title: "Evening", systemImage: "moon")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Time of day")
    }

    private func partButton(_ choice: DayPart, title: LocalizedStringKey, systemImage: String) -> some View {
        let isDone = today.day?.checkIn(choice)?.isCompleted == true
        return Button {
            part = choice
        } label: {
            VStack(alignment: .leading, spacing: Theme.Space.small) {
                HStack {
                    Image(systemName: systemImage)
                        .font(.title3)
                        .foregroundStyle(Theme.textAccent)
                    Spacer(minLength: 0)
                    if isDone {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Theme.success)
                    }
                }
                .accessibilityHidden(true)
                Text(title)
                    .font(Theme.Typeface.label)
                    .foregroundStyle(Theme.textPrimary)
                Group {
                    if isDone { Text("Saved") } else { Text("Not logged yet") }
                }
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .todayCard(isSelected: part == choice)
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(part == choice ? .isSelected : [])
    }

    /// How long the night was, in half hours. VoiceOver reads it as one adjustable value.
    private var sleepLength: some View {
        HStack(spacing: Theme.Space.medium) {
            RoundIconButton(systemImage: "minus", label: "Less sleep") {
                sleepMinutes = SleepLength.moved(sleepMinutes, by: -1)
            }
            .disabled(sleepMinutes <= SleepLength.range.lowerBound)
            VStack(spacing: Theme.Space.xSmall) {
                Text("Sleep")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                Text(verbatim: TodayFormat.sleep(minutes: sleepMinutes))
                    .font(Theme.Typeface.heading)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity)
            RoundIconButton(systemImage: "plus", label: "More sleep") {
                sleepMinutes = SleepLength.moved(sleepMinutes, by: 1)
            }
            .disabled(sleepMinutes >= SleepLength.range.upperBound)
        }
        .todayCard()
        .sensoryFeedback(.selection, trigger: sleepMinutes)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep")
        .accessibilityValue(Text(verbatim: TodayFormat.sleep(minutes: sleepMinutes)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: sleepMinutes = SleepLength.moved(sleepMinutes, by: 1)
            case .decrement: sleepMinutes = SleepLength.moved(sleepMinutes, by: -1)
            @unknown default: break
            }
        }
    }

    /// Starts from what was already saved, so opening the form again edits it.
    private func fill() {
        if let saved = today.day?.checkIn(part) {
            energy = saved.energy ?? 5
            mood = saved.mood ?? 5
            stress = saved.stress ?? 5
        }
        if let minutes = today.day?.sleepMinutes { sleepMinutes = minutes }
        if let quality = today.day?.sleepQuality { sleepQuality = quality }
    }

    private func save() {
        let sleep = part == .morning ? (minutes: sleepMinutes, quality: sleepQuality) : nil
        Task {
            if await today.saveCheckIn(part, energy: energy, mood: mood, stress: stress, sleep: sleep) {
                dismiss()
            }
        }
    }
}
