import Foundation

/// The four wellness areas a person can pick in onboarding.
nonisolated enum Area: String, Codable, CaseIterable, Identifiable, Sendable {
    case hareket, beslenme, zihin, bakim

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hareket: "Hareket"
        case .beslenme: "Beslenme"
        case .zihin: "Uyku ve zihin"
        case .bakim: "Bakım"
        }
    }

    var subtitle: String {
        switch self {
        case .hareket: "adım, antrenman"
        case .beslenme: "su, öğün, kalori"
        case .zihin: "nefes, ekran molası"
        case .bakim: "cilt, kendine vakit"
        }
    }

    var symbol: String {
        switch self {
        case .hareket: "figure.walk"
        case .beslenme: "leaf.fill"
        case .zihin: "moon.fill"
        case .bakim: "sparkles"
        }
    }
}

/// How many "bi' şey" a person aims for each day.
nonisolated enum Pace: String, Codable, CaseIterable, Identifiable, Sendable {
    case nazik, dengeli, kararli

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nazik: "Nazik"
        case .dengeli: "Dengeli"
        case .kararli: "Kararlı"
        }
    }

    var dailyTarget: Int {
        switch self {
        case .nazik: 1
        case .dengeli: 3
        case .kararli: 5
        }
    }

    var subtitle: String {
        switch self {
        case .nazik: "Günde 1 bi' şey. Yeni başlayanlar için."
        case .dengeli: "Günde 3 bi' şey. Çoğu kişi bunu seçiyor."
        case .kararli: "Günde 5 bi' şey. Rutinin varsa."
        }
    }
}

nonisolated enum Mood: String, Codable, CaseIterable, Identifiable, Sendable {
    case harika, iyi, eh, yorgun, kotu

    var id: String { rawValue }

    var title: String {
        switch self {
        case .harika: "Harika"
        case .iyi: "İyi"
        case .eh: "Eh"
        case .yorgun: "Yorgun"
        case .kotu: "Kötü"
        }
    }
}

/// Hours slept last night, as the check-in offers them: 5 means "5 or less", 9 "9 or more".
nonisolated enum SleepHours {
    static let choices = [5, 6, 7, 8, 9]

    static func title(_ hours: Int) -> String {
        switch hours {
        case ...5: "≤5 sa"
        case 9...: "9+ sa"
        default: "\(hours) sa"
        }
    }
}

/// A three-step answer for energy and stress in the daily check-in.
nonisolated enum Level: Int, Codable, CaseIterable, Identifiable, Sendable {
    case low = 1, middle = 2, high = 3

    var id: Int { rawValue }

    var energyTitle: String {
        switch self {
        case .low: "Düşük"
        case .middle: "Orta"
        case .high: "Yüksek"
        }
    }

    var stressTitle: String {
        switch self {
        case .low: "Az"
        case .middle: "Biraz"
        case .high: "Çok"
        }
    }
}

nonisolated struct Habit: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var title: String
    var area: Area
}

/// What a person did on one day. Keyed by `DayKey` in `UserState.days`.
nonisolated struct DayLog: Codable, Equatable, Sendable {
    var done: [String] = []
    var mood: Mood?
    var note: String = ""
    var meals: [Meal] = []
    var workouts: [Workout] = []
    /// Glasses of water.
    var water = 0
    /// Hours slept the night before, see `SleepHours`.
    var sleepHours: Int?
    var energy: Level?
    var stress: Level?

    var kcalEaten: Int { meals.reduce(0) { $0 + ($1.kcal ?? 0) } }
    var kcalBurned: Int { workouts.reduce(0) { $0 + $1.kcal } }
    var activeMinutes: Int { workouts.reduce(0) { $0 + $1.minutes } }
}

extension DayLog {
    /// Fields added after the first version may be missing in stored data.
    nonisolated init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        done = try values.decodeIfPresent([String].self, forKey: .done) ?? []
        mood = try values.decodeIfPresent(Mood.self, forKey: .mood)
        note = try values.decodeIfPresent(String.self, forKey: .note) ?? ""
        meals = try values.decodeIfPresent([Meal].self, forKey: .meals) ?? []
        workouts = try values.decodeIfPresent([Workout].self, forKey: .workouts) ?? []
        water = try values.decodeIfPresent(Int.self, forKey: .water) ?? 0
        sleepHours = try values.decodeIfPresent(Int.self, forKey: .sleepHours)
        energy = try values.decodeIfPresent(Level.self, forKey: .energy)
        stress = try values.decodeIfPresent(Level.self, forKey: .stress)
    }
}

extension DayLog {
    /// Glasses of water that complete the "su" habit.
    nonisolated static let waterGoal = 8
    /// Minutes of walking or running that complete the "yuru" habit.
    nonisolated static let walkGoal = 20

    /// Ticks "8 bardak su" and "20 dakika yürü" once the logs show them done, if the person has
    /// those habits. Never unticks: a habit ticked by hand stays ticked.
    nonisolated func tickingMetHabits(_ habits: [Habit]) -> DayLog {
        var log = self
        let ids = Set(habits.map(\.id))
        let walked = workouts.filter { $0.kind == .yuruyus || $0.kind == .kosu }.reduce(0) { $0 + $1.minutes }
        if ids.contains("su"), water >= Self.waterGoal, !done.contains("su") { log.done.append("su") }
        if ids.contains("yuru"), walked >= Self.walkGoal, !done.contains("yuru") { log.done.append("yuru") }
        return log
    }
}

/// Everything the app stores for one person.
nonisolated struct UserState: Codable, Equatable, Sendable {
    var nickname = ""
    var avatar = 0
    var goals: [String] = []
    var areas: [Area] = []
    var habits: [Habit] = []
    var pace: Pace = .dengeli
    var calorieTracking = false
    var cycleTracking = false
    /// Hour of the daily reminder, nil when the person wants none.
    var reminderHour: Int? = 9
    /// Daily calorie goal the person set themselves; nil shows the total alone.
    var calorieTarget: Int?
    /// What the person said they want from calorie tracking, if they said.
    var weightGoal: WeightGoal?
    /// The day the current cycle started, as a `DayKey`.
    var cycleStart: String?
    var onboarded = false
    var days: [String: DayLog] = [:]
    /// When the person agreed that meal photos and chat messages are sent to Gemini.
    var assistantConsent: Date?
    /// When the person gave explicit consent (KVKK art. 6 and 9) to processing their health
    /// records and sending them to Google's servers abroad. Nil: nothing is recorded yet.
    var healthConsent: Date?
    /// When this copy was last changed, so the newer of the device and server copies wins.
    var modified: Date?

    func log(on day: String) -> DayLog { days[day] ?? DayLog() }

    /// Total "bi' şey" done so far; the island counter.
    var drops: Int { days.values.reduce(0) { $0 + $1.done.count } }

    /// Days in a row with at least one habit done. A day without anything yet does not break
    /// the streak while it is still today.
    func streak(today: String) -> Int {
        var day = today
        if log(on: day).done.isEmpty { day = DayKey.previous(day) }
        var count = 0
        while !log(on: day).done.isEmpty {
            count += 1
            day = DayKey.previous(day)
        }
        return count
    }

    /// The seven days ending today, oldest first.
    func lastWeek(today: String) -> [DayLog] {
        var keys = [today]
        for _ in 0..<6 { keys.append(DayKey.previous(keys[keys.count - 1])) }
        return keys.reversed().map { log(on: $0) }
    }
}

/// Days as "yyyy-MM-dd" in the Gregorian calendar, so keys sort and compare as text.
nonisolated enum DayKey {
    /// Follows the device's time zone, also after it changes while the app runs.
    private static func calendar(_ zone: TimeZone = .autoupdatingCurrent) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    static func key(for date: Date, in zone: TimeZone = .autoupdatingCurrent) -> String {
        let parts = calendar(zone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static var today: String { key(for: Date()) }

    /// The Cloud Functions count drops, applause and greetings per day in Istanbul time.
    static let serverZone = TimeZone(identifier: "Europe/Istanbul") ?? .gmt
    static var serverToday: String { key(for: Date(), in: serverZone) }

    static func previous(_ key: String) -> String {
        let numbers = key.split(separator: "-").compactMap { Int($0) }
        guard numbers.count == 3 else { return key }
        let calendar = calendar()
        let parts = DateComponents(year: numbers[0], month: numbers[1], day: numbers[2])
        guard let date = calendar.date(from: parts),
              let before = calendar.date(byAdding: .day, value: -1, to: date) else { return key }
        return self.key(for: before)
    }
}

/// Fixed lists shown in onboarding.
nonisolated enum Catalog {
    static let goals = [
        "Daha enerjik hissetmek", "Düzenli uyumak", "Stresimi azaltmak",
        "Daha çok hareket etmek", "Kendime vakit ayırmak", "Beslenmemi toparlamak",
    ]

    static let habits = [
        Habit(id: "su", title: "8 bardak su", area: .beslenme),
        Habit(id: "yuru", title: "20 dakika yürü", area: .hareket),
        Habit(id: "esne", title: "5 dakika esne", area: .hareket),
        Habit(id: "uyku", title: "23.30’da yat", area: .zihin),
        Habit(id: "nefes", title: "3 dakika nefes", area: .zihin),
        Habit(id: "cilt", title: "Akşam cilt bakımı", area: .bakim),
    ]

    /// What the island gains for the 1st, 2nd, 3rd and 4th habit done on a day.
    static let rewards = ["kaynak", "çiçekler", "spa", "hamak"]
}
