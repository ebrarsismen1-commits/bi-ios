import Foundation

/// The last seven days against the seven before, and what the person's own logs say about
/// sleep and mood. Read by the "Son 7 gün" card in `ProfileView` and the insight on "Bugün".
nonisolated struct WeekSummary: Equatable, Sendable {
    struct Row: Equatable, Sendable {
        let title: String
        let value: String
        /// The same figure a week earlier, nil when that week has nothing logged.
        let previous: String?
    }

    let rows: [Row]

    static func make(_ state: UserState, today: String) -> WeekSummary {
        let keys = days(endingOn: today, count: 14)
        let thisWeek = keys.suffix(7).map { state.log(on: $0) }
        let lastWeek = keys.prefix(7).map { state.log(on: $0) }
        let earlier = lastWeek.contains(where: \.hasAnything)

        var rows: [Row] = []
        if let sleep = averageSleep(thisWeek) {
            rows.append(Row(title: "Ortalama uyku", value: "\(decimal(sleep)) sa",
                            previous: earlier ? averageSleep(lastWeek).map { "\(decimal($0)) sa" } : nil))
        }
        if thisWeek.contains(where: { $0.mood != nil }) {
            rows.append(Row(title: "İyi hissettiğin gün", value: "\(goodDays(thisWeek))",
                            previous: earlier ? "\(goodDays(lastWeek))" : nil))
        }
        if thisWeek.contains(where: { $0.stress != nil }) {
            rows.append(Row(title: "Stresin çok olduğu gün", value: "\(stressedDays(thisWeek))",
                            previous: earlier ? "\(stressedDays(lastWeek))" : nil))
        }
        if thisWeek.contains(where: { $0.water > 0 }) {
            rows.append(Row(title: "Günde ortalama su", value: "\(decimal(averageWater(thisWeek))) bardak",
                            previous: earlier ? "\(decimal(averageWater(lastWeek))) bardak" : nil))
        }
        return WeekSummary(rows: rows)
    }

    /// Each side needs this many days with both sleep and mood before anything is said.
    static let minimumPairs = 3

    /// Mood after short (6 h or less) and longer nights over the last four weeks, in the
    /// person's own logs. Nil until both sides have `minimumPairs` days.
    static func sleepAndMood(_ state: UserState, today: String) -> String? {
        let pairs = days(endingOn: today, count: 28).compactMap { key -> (Int, Double)? in
            let log = state.log(on: key)
            guard let hours = log.sleepHours, let mood = log.mood else { return nil }
            return (hours, mood.score)
        }
        let short = pairs.filter { $0.0 <= 6 }.map(\.1)
        let long = pairs.filter { $0.0 >= 7 }.map(\.1)
        guard short.count >= minimumPairs, long.count >= minimumPairs else { return nil }
        let difference = average(long) - average(short)
        if difference >= 0.5 {
            return "Son 4 haftada 7 saat ve üstü uyuduğun günlerde kendini daha iyi hissetmişsin."
        }
        if difference <= -0.5 {
            return "Son 4 haftada kısa uyuduğun günlerde kendini daha iyi hissetmişsin. Uyku tek etken değil."
        }
        return "Son 4 haftada uyku süren ile ruh halin arasında belirgin bir fark görünmüyor."
    }

    // MARK: Helpers

    /// `count` day keys ending today, oldest first.
    private static func days(endingOn today: String, count: Int) -> [String] {
        var keys = [today]
        while keys.count < count { keys.append(DayKey.previous(keys[keys.count - 1])) }
        return keys.reversed()
    }

    private static func average(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    private static func averageSleep(_ logs: [DayLog]) -> Double? {
        let hours = logs.compactMap(\.sleepHours).map(Double.init)
        return hours.isEmpty ? nil : average(hours)
    }

    /// Over days with anything logged, so a day the app was not opened does not count as 0.
    private static func averageWater(_ logs: [DayLog]) -> Double {
        average(logs.filter(\.hasAnything).map { Double($0.water) })
    }

    private static func goodDays(_ logs: [DayLog]) -> Int {
        logs.filter { $0.mood == .harika || $0.mood == .iyi }.count
    }

    private static func stressedDays(_ logs: [DayLog]) -> Int { logs.filter { $0.stress == .high }.count }

    private static func decimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)).locale(Locale(identifier: "tr_TR")))
    }
}

nonisolated extension DayLog {
    /// Whether the person logged anything at all on this day.
    var hasAnything: Bool {
        !done.isEmpty || mood != nil || !note.isEmpty || !meals.isEmpty || !workouts.isEmpty || water > 0
            || sleepHours != nil || energy != nil || stress != nil
    }
}

nonisolated extension Mood {
    /// For comparing days: 5 is the best.
    var score: Double {
        switch self {
        case .harika: 5
        case .iyi: 4
        case .eh: 3
        case .yorgun: 2
        case .kotu: 1
        }
    }
}
