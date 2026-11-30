import SwiftUI

/// The day at a glance, and the way into everything that can be logged.
struct TodayView: View {
    @Environment(TodayModel.self) private var today

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.medium) {
                    Text(today.displayDate, format: .dateTime.weekday(.wide).day().month(.wide))
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                    summary
                    NavigationLink {
                        CheckInView()
                    } label: {
                        Card(title: "Check-in", detail: checkInDetail, systemImage: "face.smiling")
                    }
                    Card(title: "Water", detail: waterDetail, systemImage: "drop") {
                        HStack(spacing: Theme.Space.small) {
                            Button {
                                Task { await today.addWater(-TodayModel.glassMl) }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .accessibilityLabel("Remove a glass")
                            .disabled((today.day?.waterMl ?? 0) < TodayModel.glassMl)
                            Button {
                                Task { await today.addWater(TodayModel.glassMl) }
                            } label: {
                                Image(systemName: "plus.circle.fill")
                            }
                            .accessibilityLabel("Add a glass")
                        }
                        .font(.title)
                        .foregroundStyle(Theme.water)
                    }
                    NavigationLink {
                        MealsView()
                    } label: {
                        Card(title: "Meals", detail: mealsDetail, systemImage: "fork.knife")
                    }
                    NavigationLink {
                        InsightsView()
                    } label: {
                        Card(title: "Insights", detail: Text("How your last 7 days look"), systemImage: "chart.line.uptrend.xyaxis")
                    }
                    if today.saveFailed {
                        Text("Could not save. Check your connection and try again.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.error)
                    }
                }
                .buttonStyle(.plain)
                .padding(Theme.Space.large)
            }
            .background(Theme.background)
            .navigationTitle("Today")
        }
    }

    /// Sleep and the latest check-in, or dashes while nothing is logged.
    private var summary: some View {
        let latest = today.day?.latestCheckIn
        return HStack(spacing: Theme.Space.small) {
            SummaryTile(title: "Sleep", value: today.day?.sleepMinutes.map { Metric.sleep.format(Double($0) / 60) })
            SummaryTile(title: "Energy", value: latest?.energy.map(String.init))
            SummaryTile(title: "Mood", value: latest?.mood.map(String.init))
            SummaryTile(title: "Stress", value: latest?.stress.map(String.init))
        }
    }

    private var checkInDetail: Text {
        switch (today.day?.morning?.isCompleted == true, today.day?.evening?.isCompleted == true) {
        case (true, true): Text("Morning and evening done")
        case (true, false): Text("Morning done")
        case (false, true): Text("Evening done")
        case (false, false): Text("Not logged yet")
        }
    }

    private var waterDetail: Text {
        guard let ml = today.day?.waterMl, ml > 0 else { return Text("Not logged yet") }
        return Text(Measurement(value: Double(ml), unit: UnitVolume.milliliters), format: .measurement(width: .abbreviated, usage: .asProvided))
    }

    private var mealsDetail: Text {
        today.meals.isEmpty ? Text("Not logged yet") : Text("\(today.meals.count) logged")
    }
}

private struct SummaryTile: View {
    let title: LocalizedStringKey
    let value: String?

    var body: some View {
        VStack(spacing: 2) {
            Text(verbatim: value ?? "–")
                .font(.headline)
                .foregroundStyle(value == nil ? Theme.textSecondary : Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.medium)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        .accessibilityElement(children: .combine)
    }
}
