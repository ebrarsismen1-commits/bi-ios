import Foundation

/// What Insights compares week to week.
nonisolated enum Metric: String, CaseIterable, Sendable {
    case sleep
    case energy
    case mood
    case stress
    case water
}

/// One metric over the latest days, against the days before them.
nonisolated struct Trend: Equatable, Sendable {
    let metric: Metric
    /// Average over the days that have a value: hours of sleep, a 1–10 score, or litres of water. Nil when nothing was logged.
    var value: Double?
    /// `value` minus the same average for the days before. Nil unless both exist.
    var change: Double?
    /// Days with a value in the latest window.
    var loggedDays: Int
}

/// Plain averages over the person's own days. No score is invented: a day without a value is left out, never counted as 0.
nonisolated enum Trends {
    static func value(of metric: Metric, on day: Day) -> Double? {
        switch metric {
        case .sleep: day.sleepMinutes.map { Double($0) / 60 }
        case .energy: average([day.morning?.energy, day.evening?.energy])
        case .mood: average([day.morning?.mood, day.evening?.mood])
        case .stress: average([day.morning?.stress, day.evening?.stress])
        case .water: day.waterMl.flatMap { $0 > 0 ? Double($0) / 1000 : nil }
        }
    }

    /// `latest` and `previous` are the day keys of the two windows.
    static func compute(days: [Day], latest: [String], previous: [String]) -> [Trend] {
        let byDate = Dictionary(days.map { ($0.date, $0) }) { _, newest in newest }
        return Metric.allCases.map { metric in
            let now = latest.compactMap { byDate[$0].flatMap { value(of: metric, on: $0) } }
            let before = previous.compactMap { byDate[$0].flatMap { value(of: metric, on: $0) } }
            let value = mean(now)
            let earlier = mean(before)
            return Trend(
                metric: metric,
                value: value,
                change: value.flatMap { value in earlier.map { value - $0 } },
                loggedDays: now.count
            )
        }
    }

    private static func average(_ scores: [Int?]) -> Double? {
        mean(scores.compactMap { $0 }.map(Double.init))
    }

    private static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}
