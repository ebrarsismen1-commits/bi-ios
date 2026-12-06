import Foundation

nonisolated enum WeightGoal: String, Codable, CaseIterable, Identifiable, Sendable {
    case ver, koru, al

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ver: "Kilo vermek"
        case .koru: "Korumak"
        case .al: "Kilo almak"
        }
    }

    /// Daily calories added to or taken from maintenance.
    var adjustment: Double {
        switch self {
        case .ver: -400
        case .koru: 0
        case .al: 300
        }
    }
}

nonisolated enum ActivityLevel: String, CaseIterable, Identifiable, Sendable {
    case az, orta, cok

    var id: String { rawValue }

    var title: String {
        switch self {
        case .az: "Az hareketli"
        case .orta: "Orta"
        case .cok: "Çok hareketli"
        }
    }

    /// One line so people pick the level that fits them.
    var detail: String {
        switch self {
        case .az: "Günün çoğu oturarak geçiyor."
        case .orta: "Haftada 1–3 gün egzersiz ya da bolca yürüyüş."
        case .cok: "Haftada 3–5 gün egzersiz."
        }
    }

    var factor: Double {
        switch self {
        case .az: 1.2
        case .orta: 1.375
        case .cok: 1.55
        }
    }
}

/// A daily calorie goal from age, height, weight, activity and aim. It uses the
/// Mifflin-St Jeor equation for women, because the app is built for women. The result is an
/// estimate, not medical advice. The inputs are used once and never stored.
nonisolated enum CalorieEstimate {
    struct Result: Equatable, Sendable {
        let kcal: Int
        /// Set when the goal was adjusted to stay safe; shown to the person.
        let note: String?
        /// The aim the number was worked out for: keeping weight when losing was not advised.
        var goal: WeightGoal
    }

    /// Below this age no target is worked out; growing bodies need different amounts.
    static let minimumAge = 18

    static let floor = 1200

    /// Nil when an input is outside what the equation is meant for (adults only).
    static func target(age: Int, heightCm: Int, weightKg: Int, activity: ActivityLevel, goal: WeightGoal) -> Result? {
        guard (minimumAge...80).contains(age), (130...210).contains(heightCm), (35...200).contains(weightKg) else { return nil }
        let weight = Double(weightKg), height = Double(heightCm)
        let resting = 10 * weight + 6.25 * height - 5 * Double(age) - 161
        let maintenance = resting * activity.factor
        let bmi = weight / pow(height / 100, 2)

        var aim = goal
        var notes: [String] = []
        if goal == .ver, bmi < 18.5 {
            aim = .koru
            notes.append("Boyuna göre kilon düşük aralıkta görünüyor, bu yüzden kilo vermeyi önermiyoruz. Hedefini kilonu korumaya göre hesapladık. İstersen bir diyetisyenle konuşabilirsin.")
        }
        var kcal = Int(((maintenance + aim.adjustment) / 50).rounded()) * 50
        if kcal < floor {
            kcal = floor
            notes.append("Hedefini \(floor) kcal'nin altına indirmiyoruz; daha azı uzman takibi olmadan önerilmez.")
        }
        return Result(kcal: kcal, note: notes.isEmpty ? nil : notes.joined(separator: " "), goal: aim)
    }
}
