import SwiftUI

struct InsightsView: View {
    @Environment(InsightsModel.self) private var insights

    var body: some View {
        List {
            switch insights.phase {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Theme.surface)
            case .failed:
                Section {
                    Text("We can’t show this right now.")
                        .foregroundStyle(Theme.textSecondary)
                    Button("Try again") {
                        Task { await insights.load() }
                    }
                }
                .listRowBackground(Theme.surface)
            case .ready:
                Section {
                    ForEach(insights.trends, id: \.metric) { trend in
                        TrendRow(trend: trend)
                    }
                } header: {
                    Text("Last 7 days")
                } footer: {
                    Text("Averages of what you logged. The arrow compares with the 7 days before.")
                }
                .listRowBackground(Theme.surface)

                Section {
                    if insights.suggestions.isEmpty {
                        Text("Nothing to suggest right now.")
                            .foregroundStyle(Theme.textSecondary)
                    }
                    ForEach(insights.suggestions, id: \.self) { suggestion in
                        VStack(alignment: .leading, spacing: Theme.Space.small) {
                            Text(suggestion.title)
                                .font(.headline)
                                .foregroundStyle(Theme.textPrimary)
                            Text(suggestion.body)
                                .font(.subheadline)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .padding(.vertical, Theme.Space.small)
                    }
                } header: {
                    Text("Small suggestions")
                } footer: {
                    Text("Ideas, not instructions. Take what fits your day.")
                }
                .listRowBackground(Theme.surface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Insights")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { await insights.load() }
    }
}

private struct TrendRow: View {
    let trend: Trend

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(trend.metric.title)
                    .foregroundStyle(Theme.textPrimary)
                Text("\(trend.loggedDays) of 7 days logged")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            if let value = trend.value {
                if let change = trend.change, abs(change) >= 0.05 {
                    Image(systemName: change > 0 ? "arrow.up" : "arrow.down")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityLabel(change > 0 ? "Higher than before" : "Lower than before")
                }
                Text(verbatim: trend.metric.format(value))
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
            } else {
                Text(verbatim: "–")
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

extension Metric {
    var title: LocalizedStringResource {
        switch self {
        case .sleep: "Sleep"
        case .energy: "Energy"
        case .mood: "Mood"
        case .stress: "Stress"
        case .water: "Water"
        }
    }

    /// Hours, a score out of ten, or litres, in the device's own number format.
    func format(_ value: Double) -> String {
        let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(1))
        switch self {
        case .sleep:
            return Measurement(value: value, unit: UnitDuration.hours)
                .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: number))
        case .water:
            return Measurement(value: value, unit: UnitVolume.liters)
                .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: number))
        case .energy, .mood, .stress:
            return "\(value.formatted(number)) / 10"
        }
    }
}

extension Suggestion {
    var title: LocalizedStringResource {
        switch self {
        case .rest: "Make room for rest"
        case .gentleRoutine: "Keep the day gentle"
        case .shortPause: "Take a short pause"
        case .lightMovement: "Add a little movement"
        case .water: "Keep water nearby"
        case .checkIn: "bi’ needs a bit more data"
        }
    }

    var body: LocalizedStringResource {
        switch self {
        case .rest: "Your recent sleep looks a bit lighter than your usual. If it fits your day, you could leave some space for rest."
        case .gentleRoutine: "Your recent energy check-ins sit a little below your usual. If it suits you, you could keep parts of your routine light."
        case .shortPause: "Your recent stress check-ins are a bit above your usual. A short pause during the day is one option."
        case .lightMovement: "Your recent movement is a bit below your usual. Some light movement, in whatever way you like, is one option."
        case .water: "Your recent water logs are a bit below your usual. Keeping a drink within reach is a simple option."
        case .checkIn: "bi’ doesn’t have enough check-ins yet to see your rhythm clearly. Whenever it suits you, a check-in helps bi’ get to know you."
        }
    }
}
