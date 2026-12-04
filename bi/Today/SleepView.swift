import SwiftUI

/// Last night's sleep on its own: how long and how good. The morning check-in asks the same two things.
struct SleepView: View {
    @Environment(TodayModel.self) private var today
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 450
    @State private var quality = 5

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                TodayHeading(eyebrow: "Sleep", title: "How did you sleep?", hint: "Roughly is fine. Half hours are enough.")
                Illustration(name: "Illustration-sleep", label: "", height: Theme.Size.hero * 0.6)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Space.medium) {
                    Eyebrow(text: "Last night", color: Theme.textSecondary)
                    SleepLengthInput(minutes: $minutes, isLarge: true)
                    ScoreInput(title: "Sleep quality", systemImage: "moon.stars", tint: .sage, value: $quality)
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
        .navigationTitle("Sleep")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            today.saveFailed = false
            // Starts from what was already saved, so opening the screen again edits it.
            if let saved = today.day?.sleepMinutes { minutes = saved }
            if let saved = today.day?.sleepQuality { quality = saved }
        }
    }

    private func save() {
        Task {
            if await today.saveSleep(minutes: minutes, quality: quality) {
                dismiss()
            }
        }
    }
}
