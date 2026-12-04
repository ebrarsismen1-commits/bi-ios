import SwiftUI

/// The last seven days against the seven before, and what the server suggests.
struct InsightsView: View {
    @Environment(InsightsModel.self) private var insights

    private let columns = [
        GridItem(.flexible(), spacing: Theme.Space.medium, alignment: .top),
        GridItem(.flexible(), spacing: Theme.Space.medium, alignment: .top),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.large) {
                TodayHeading(
                    eyebrow: "Insights",
                    title: "Your last 7 days",
                    hint: "Averages of what you logged. The arrow compares with the 7 days before."
                )
                switch insights.phase {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: Theme.Size.hero)
                case .failed:
                    MessageBox(text: "We can’t show this right now.")
                    TextButton(title: "Try again") {
                        Task { await insights.load() }
                    }
                case .ready:
                    // Pairs go side by side; an odd one out takes the whole row.
                    let paired = insights.trends.dropLast(insights.trends.count % 2)
                    LazyVGrid(columns: columns, spacing: Theme.Space.medium) {
                        ForEach(paired, id: \.metric) { trend in
                            TrendCard(trend: trend)
                        }
                    }
                    ForEach(insights.trends.dropFirst(paired.count), id: \.metric) { trend in
                        TrendCard(trend: trend)
                    }
                    suggestions
                }
            }
            .padding(Theme.Space.large)
        }
        .background(Theme.background)
        .navigationTitle("Insights")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { await insights.load() }
    }

    @ViewBuilder
    private var suggestions: some View {
        Eyebrow(text: "Small suggestions", color: Theme.textSecondary)
        if insights.suggestions.isEmpty {
            VStack(spacing: Theme.Space.medium) {
                Illustration(name: "Illustration-calm", label: "", height: Theme.Size.hero * 0.6)
                    .accessibilityHidden(true)
                Text("Nothing to suggest right now.")
                    .font(.body)
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .todayCard()
        }
        ForEach(insights.suggestions, id: \.self) { suggestion in
            HStack(alignment: .top, spacing: Theme.Space.medium) {
                SymbolBadge(systemImage: suggestion.symbol)
                VStack(alignment: .leading, spacing: Theme.Space.small) {
                    Text(suggestion.title)
                        .font(Theme.Typeface.heading)
                        .foregroundStyle(Theme.textPrimary)
                    Text(suggestion.body)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .todayCard()
        }
        Text("Ideas, not instructions. Take what fits your day.")
            .font(Theme.Typeface.quote)
            .foregroundStyle(Theme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .multilineTextAlignment(.center)
    }
}

/// A symbol on a soft round ground.
private struct SymbolBadge: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.textAccent)
            .frame(width: Theme.Size.compactControl, height: Theme.Size.compactControl)
            .background(Theme.accentSoft, in: Circle())
            .accessibilityHidden(true)
    }
}

/// One metric: its average, which way it moved, and how many of the seven days have a value.
private struct TrendCard: View {
    let trend: Trend

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            HStack {
                SymbolBadge(systemImage: trend.metric.symbol)
                Spacer()
                if let change = trend.change, abs(change) >= 0.05 {
                    Image(systemName: change > 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityLabel(change > 0 ? "Higher than before" : "Lower than before")
                }
            }
            Text(trend.metric.title)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            Text(verbatim: trend.value.map(trend.metric.format) ?? "–")
                .font(Theme.Typeface.heading)
                .foregroundStyle(trend.value == nil ? Theme.textMuted : Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            HStack(spacing: Theme.Space.xSmall) {
                ForEach(0..<7, id: \.self) { day in
                    Capsule()
                        .fill(day < trend.loggedDays ? Theme.sage : Theme.hairline)
                        .frame(height: Theme.Space.xSmall)
                }
            }
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .todayCard()
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(trend.loggedDays) of 7 days logged")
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

    var symbol: String {
        switch self {
        case .sleep: "moon"
        case .energy: "bolt"
        case .mood: "face.smiling"
        case .stress: "wind"
        case .water: "drop"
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
    var symbol: String {
        switch self {
        case .rest: "moon"
        case .gentleRoutine: "leaf"
        case .shortPause: "pause"
        case .lightMovement: "figure.walk"
        case .water: "drop"
        case .checkIn: "face.smiling"
        }
    }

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
