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
    }

    static let floor = 1200

    /// Nil when an input is outside what the equation is meant for (adults only).
    static func target(age: Int, heightCm: Int, weightKg: Int, activity: ActivityLevel, goal: WeightGoal) -> Result? {
        guard (18...80).contains(age), (130...210).contains(heightCm), (35...200).contains(weightKg) else { return nil }
        let weight = Double(weightKg), height = Double(heightCm)
        let resting = 10 * weight + 6.25 * height - 5 * Double(age) - 161
        let maintenance = resting * activity.factor
        let bmi = weight / pow(height / 100, 2)

        var adjustment = goal.adjustment
        var note: String?
        if goal == .ver, bmi < 18.5 {
            adjustment = 0
            note = "Kilon boyuna göre düşük aralıkta. Hedefi kilonu korumaya göre hesapladık."
        }
        var kcal = Int(((maintenance + adjustment) / 50).rounded()) * 50
        if kcal < floor {
            kcal = floor
            note = "Günlük hedef \(floor) kcal altına inmez."
        }
        return Result(kcal: kcal, note: note)
    }
}
