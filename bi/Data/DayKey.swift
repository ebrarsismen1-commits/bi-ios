import Foundation

/// A day document is named after the person's local calendar date, `YYYY-MM-DD`.
/// Never derived from UTC. Sleep belongs to the day of waking up.
nonisolated enum DayKey {
    static func string(for date: Date, in timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The `count` day keys that end at `date`, oldest first.
    static func strings(endingAt date: Date, count: Int, in timeZone: TimeZone) -> [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return (0..<count).reversed().compactMap { back in
            calendar.date(byAdding: .day, value: -back, to: date).map { string(for: $0, in: timeZone) }
        }
    }

    /// Noon on that calendar day, for showing a key as a date.
    static func date(for key: String, in timeZone: TimeZone) -> Date? {
        let numbers = key.split(separator: "-").compactMap { Int($0) }
        guard numbers.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: numbers[0], month: numbers[1], day: numbers[2], hour: 12))
    }
}

/// The two check-ins of a day.
nonisolated enum DayPart: String, CaseIterable, Sendable {
    case morning
    case evening

    /// Before 15:00 the morning check-in is offered first.
    static func suggested(at date: Date, in timeZone: TimeZone) -> DayPart {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.hour, from: date) < 15 ? .morning : .evening
    }
}
