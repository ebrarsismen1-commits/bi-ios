import SwiftUI

/// The day at a glance, and the way into everything that can be logged.
struct TodayView: View {
    private enum Route: Hashable {
        case checkIn
        case sleep
        case water
        case meals
        case insights
    }

    @Environment(TodayModel.self) private var today
    @Environment(AccountModel.self) private var account
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.large) {
                    header
                    WeekStripView(days: today.week())
                    tiles
                    banner
                    NavigationLink(value: Route.insights) {
                        Card(title: "Insights", detail: Text("How your last 7 days look"), systemImage: "chart.line.uptrend.xyaxis") {
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.textMuted)
                                .accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(Theme.Space.large)
            }
            .background(Theme.background)
            .statusBarBackdrop()
            .navigationTitle("Today")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .checkIn: CheckInView()
                case .sleep: CheckInView(opening: .morning)
                case .water: WaterView()
                case .meals: MealsView()
                case .insights: InsightsView()
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Text(today.displayDate, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(Theme.Typeface.eyebrow)
                .tracking(Theme.Typeface.eyebrowTracking)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textAccent)
            Text(greeting)
                .font(Theme.Typeface.title)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Choose one small step. The rest can wait.")
                .font(.body)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var greeting: LocalizedStringKey {
        let name = account.profile.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        switch (today.greeting, name.isEmpty) {
        case (.morning, true): return "Good morning"
        case (.afternoon, true): return "Good afternoon"
        case (.evening, true): return "Good evening"
        case (.morning, false): return "Good morning, \(name)"
        case (.afternoon, false): return "Good afternoon, \(name)"
        case (.evening, false): return "Good evening, \(name)"
        }
    }

    /// Two tiles in a row; one when the text is very large.
    private var tiles: some View {
        let count = typeSize.isAccessibilitySize ? 1 : 2
        let columns = Array(repeating: GridItem(.flexible(), spacing: Theme.Space.medium, alignment: .top), count: count)
        return LazyVGrid(columns: columns, spacing: Theme.Space.medium) {
            tile(.checkIn, title: "Check-in", systemImage: "face.smiling", state: checkInState, isLogged: checkInLogged)
            tile(.sleep, title: "Sleep", systemImage: "moon", state: sleepState, isLogged: today.day?.sleepMinutes != nil)
            tile(.water, title: "Water", systemImage: "drop", state: waterState, isLogged: today.waterMl > 0)
            tile(.meals, title: "Meals", systemImage: "fork.knife", state: mealsState, isLogged: !today.meals.isEmpty)
        }
    }

    private func tile(_ route: Route, title: LocalizedStringKey, systemImage: String, state: Text, isLogged: Bool) -> some View {
        NavigationLink(value: route) {
            ActionTile(title: title, systemImage: systemImage, state: today.isLoaded ? state : Text("Loading your day…"), isLogged: isLogged)
        }
        .buttonStyle(.plain)
    }

    private var banner: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            Illustration(name: "Illustration-calm", label: "", height: Theme.Size.hero * 0.6)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.small) {
                Text("Progress, not perfection.")
                    .font(Theme.Typeface.heading)
                    .foregroundStyle(Theme.textPrimary)
                Text("A small act of care, repeated, becomes a way of living.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, Theme.Space.small)
            .padding(.bottom, Theme.Space.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .todayCard(padding: Theme.Space.small)
        .accessibilityElement(children: .combine)
    }

    private var checkInLogged: Bool {
        today.day?.morning?.isCompleted == true || today.day?.evening?.isCompleted == true
    }

    private var checkInState: Text {
        switch (today.day?.morning?.isCompleted == true, today.day?.evening?.isCompleted == true) {
        case (true, true): Text("Morning and evening done")
        case (true, false): Text("Morning done")
        case (false, true): Text("Evening done")
        case (false, false): Text("Not logged yet")
        }
    }

    private var sleepState: Text {
        guard let minutes = today.day?.sleepMinutes else { return Text("Not logged yet") }
        return Text(verbatim: TodayFormat.sleep(minutes: minutes))
    }

    private var waterState: Text {
        today.waterMl > 0 ? Text(verbatim: TodayFormat.water(today.waterMl)) : Text("Not logged yet")
    }

    private var mealsState: Text {
        today.meals.isEmpty ? Text("Not logged yet") : Text("\(today.meals.count) logged")
    }
}

/// The week that holds today, with today filled in. For looking at, not for tapping.
private struct WeekStripView: View {
    let days: [WeekDay]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                VStack(spacing: Theme.Space.small) {
                    Text(day.date, format: .dateTime.weekday(.abbreviated))
                        .font(Theme.Typeface.eyebrow)
                        .textCase(.uppercase)
                        .foregroundStyle(day.isToday ? Theme.textPrimary : Theme.textMuted)
                    Text(day.date, format: .dateTime.day())
                        .font(Theme.Typeface.label)
                        .foregroundStyle(day.isToday ? Theme.onPrimary : Theme.textSecondary)
                        .padding(Theme.Space.small)
                        .frame(minWidth: 40, minHeight: 40)
                        .background {
                            if day.isToday { Circle().fill(Theme.primary) }
                        }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        // The date is already read out above the greeting.
        .accessibilityHidden(true)
    }
}

/// One thing that can be logged: a symbol, its name and where it stands today.
private struct ActionTile: View {
    let title: LocalizedStringKey
    let systemImage: String
    let state: Text
    let isLogged: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            HStack(alignment: .top) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(isLogged ? Theme.onPrimary : Theme.textAccent)
                    .padding(Theme.Space.medium - Theme.Space.xSmall)
                    .background(isLogged ? Theme.primary : Theme.accentSoft, in: Circle())
                Spacer(minLength: 0)
                Image(systemName: isLogged ? "checkmark" : "arrow.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(isLogged ? Theme.success : Theme.textMuted)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xSmall) {
                Text(title)
                    .font(Theme.Typeface.heading)
                    .foregroundStyle(Theme.textPrimary)
                state
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .todayCard()
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        .accessibilityElement(children: .combine)
    }
}
