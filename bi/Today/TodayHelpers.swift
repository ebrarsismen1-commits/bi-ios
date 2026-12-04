import Foundation

/// Which greeting fits the clock: 05:00–11:59 morning, 12:00–16:59 afternoon, otherwise evening.
nonisolated enum Greeting: Equatable, Sendable {
    case morning
    case afternoon
    case evening

    static func at(hour: Int) -> Greeting {
        switch hour {
        case 5..<12: .morning
        case 12..<17: .afternoon
        default: .evening
        }
    }

    static func at(_ date: Date, in timeZone: TimeZone) -> Greeting {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return at(hour: calendar.component(.hour, from: date))
    }
}

/// How much of today is logged. The check-in, sleep, water and meals each count once.
nonisolated struct DayProgress: Equatable, Sendable {
    static let steps = 4
    let done: Int

    init(day: Day?, mealCount: Int) {
        let checkedIn = day?.morning?.isCompleted == true || day?.evening?.isCompleted == true
        let logged = [checkedIn, day?.sleepMinutes != nil, (day?.waterMl ?? 0) > 0, mealCount > 0]
        done = logged.count { $0 }
    }

    var fraction: Double { Double(done) / Double(Self.steps) }
    var isComplete: Bool { done == Self.steps }
}

/// One day in the week strip.
nonisolated struct WeekDay: Equatable, Identifiable, Sendable {
    /// The day's key, `YYYY-MM-DD`.
    let id: String
    /// Noon on that day.
    let date: Date
    let isToday: Bool
}

/// The calendar week that holds a day, in the person's own time zone.
nonisolated enum WeekStrip {
    /// Seven days starting on `firstWeekday` (1 is Sunday, 2 is Monday), with `date` among them.
    static func days(around date: Date, in timeZone: TimeZone, firstWeekday: Int) -> [WeekDay] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = DayKey.string(for: date, in: timeZone)
        let back = (calendar.component(.weekday, from: date) - firstWeekday + 7) % 7
        return (0..<7).compactMap { index in
            guard let day = calendar.date(byAdding: .day, value: index - back, to: date) else { return nil }
            let key = DayKey.string(for: day, in: timeZone)
            return WeekDay(id: key, date: DayKey.date(for: key, in: timeZone) ?? day, isToday: key == today)
        }
    }
}

/// A custom amount of water as the person types it.
nonisolated enum WaterAmount {
    static let quick = [250, 500]
    static let custom = 10...3000

    /// Whole millilitres within `custom`, or nil. Spaces around the number are fine; anything else is not.
    static func parse(_ text: String) -> Int? {
        let digits = text.trimmingCharacters(in: .whitespaces)
        guard !digits.isEmpty, digits.count <= 4, digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber),
              let ml = Int(digits), custom.contains(ml) else { return nil }
        return ml
    }
}

/// Sleep is chosen in half hours between 30 minutes and 16 hours.
nonisolated enum SleepLength {
    static let step = 30
    static let range = 30...(16 * 60)

    /// The nearest allowed length, `steps` half hours away.
    static func moved(_ minutes: Int, by steps: Int) -> Int {
        let snapped = Int((Double(minutes) / Double(step)).rounded()) * step
        return min(max(snapped + steps * step, range.lowerBound), range.upperBound)
    }
}
