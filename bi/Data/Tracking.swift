import Foundation

// Meals, workouts and guided sessions. Calorie numbers here are rough estimates for display,
// not nutrition or medical data.

nonisolated enum MealKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case kahvalti, ogle, aksam, ara

    var id: String { rawValue }

    var title: String {
        switch self {
        case .kahvalti: "Kahvaltı"
        case .ogle: "Öğle"
        case .aksam: "Akşam"
        case .ara: "Ara öğün"
        }
    }
}

nonisolated struct Meal: Codable, Identifiable, Equatable, Sendable {
    var id: String = UUID().uuidString
    var kind: MealKind
    var title: String
    /// Nil when the person logged the meal without calories.
    var kcal: Int?
}

nonisolated struct Food: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let portion: String
    let kcal: Int
}

nonisolated enum Tempo: String, Codable, CaseIterable, Identifiable, Sendable {
    case hafif, orta, yogun

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hafif: "Hafif"
        case .orta: "Orta"
        case .yogun: "Yoğun"
        }
    }

    var factor: Double {
        switch self {
        case .hafif: 0.8
        case .orta: 1.0
        case .yogun: 1.3
        }
    }
}

nonisolated enum WorkoutKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case yuruyus, kosu, pilates, yoga, agirlik, dans

    var id: String { rawValue }

    var title: String {
        switch self {
        case .yuruyus: "Yürüyüş"
        case .kosu: "Koşu"
        case .pilates: "Pilates"
        case .yoga: "Yoga"
        case .agirlik: "Ağırlık"
        case .dans: "Dans"
        }
    }

    /// Rough calories per minute at a medium tempo.
    var kcalPerMinute: Double {
        switch self {
        case .yuruyus: 4
        case .kosu: 10
        case .pilates: 5
        case .yoga: 3
        case .agirlik: 6
        case .dans: 6
        }
    }

    func estimate(minutes: Int, tempo: Tempo) -> Int {
        Int((kcalPerMinute * tempo.factor * Double(minutes)).rounded())
    }
}

nonisolated struct Workout: Codable, Identifiable, Equatable, Sendable {
    var id: String = UUID().uuidString
    var kind: WorkoutKind
    var minutes: Int
    var tempo: Tempo
    var kcal: Int
}

nonisolated struct SessionStep: Hashable, Sendable {
    let text: String
    let seconds: Int
}

/// A guided session: its steps repeat until `totalSeconds` have passed.
nonisolated struct GuidedSession: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let steps: [SessionStep]
    let totalSeconds: Int
}

nonisolated extension Catalog {
    static let foods = [
        Food(name: "Menemen", portion: "1 porsiyon", kcal: 250),
        Food(name: "Haşlanmış yumurta", portion: "1 adet", kcal: 75),
        Food(name: "Tam buğday ekmeği", portion: "1 dilim", kcal: 70),
        Food(name: "Simit", portion: "1 adet", kcal: 280),
        Food(name: "Mercimek çorbası", portion: "1 kase", kcal: 180),
        Food(name: "Izgara tavuk", portion: "120 g", kcal: 200),
        Food(name: "Pilav", portion: "1 porsiyon", kcal: 240),
        Food(name: "Bulgur pilavı", portion: "1 porsiyon", kcal: 200),
        Food(name: "Zeytinyağlı fasulye", portion: "1 porsiyon", kcal: 180),
        Food(name: "Cacık", portion: "1 kase", kcal: 90),
        Food(name: "Yoğurt", portion: "1 kase", kcal: 120),
        Food(name: "Elma", portion: "1 adet", kcal: 80),
        Food(name: "Ceviz", portion: "1 avuç", kcal: 190),
    ]

    static let sessions = [
        GuidedSession(
            id: "nefes", title: "3 dakika nefes", subtitle: "Zihin · sakinleş",
            steps: [
                SessionStep(text: "Burnundan nefes al", seconds: 4),
                SessionStep(text: "Tut", seconds: 4),
                SessionStep(text: "Ağzından yavaşça ver", seconds: 6),
            ],
            totalSeconds: 180
        ),
        GuidedSession(
            id: "esneme", title: "Akşam esnemesi", subtitle: "Hareket · 8 dakika",
            steps: [
                SessionStep(text: "Boynunu yavaşça iki yana eğ", seconds: 60),
                SessionStep(text: "Omuzlarını geriye doğru çevir", seconds: 60),
                SessionStep(text: "Öne eğil, kollarını serbest bırak", seconds: 60),
                SessionStep(text: "Sırtüstü uzan, dizlerini göğsüne çek", seconds: 60),
            ],
            totalSeconds: 480
        ),
    ]
}

nonisolated extension DayKey {
    /// Whole days from one key to another; 0 for the same day, nil for a malformed key.
    static func days(from start: String, to end: String) -> Int? {
        func date(_ key: String) -> Date? {
            let numbers = key.split(separator: "-").compactMap { Int($0) }
            guard numbers.count == 3 else { return nil }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .current
            return calendar.date(from: DateComponents(year: numbers[0], month: numbers[1], day: numbers[2]))
        }
        guard let first = date(start), let second = date(end) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.dateComponents([.day], from: first, to: second).day
    }
}
