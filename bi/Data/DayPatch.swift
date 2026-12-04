import Foundation

/// A partial update of one day, as dotted field paths. Logging water never touches
/// the check-ins, and saving a check-in never touches sleep or water.
/// The limits here are the ones `backend/firestore.rules` enforces.
nonisolated struct DayPatch: Equatable, Sendable {
    enum Value: Equatable, Sendable {
        case int(Int)
        case bool(Bool)
        case map([String: Int])
    }

    /// Field path to value.
    var set: [String: Value] = [:]
    /// Field path to an amount the server adds atomically.
    var add: [String: Int] = [:]
    /// Field paths the server stamps with its own time.
    var stamp: [String] = []

    static let scores = 1...10
    static let maxDailyWaterMl = 20_000

    /// Energy, mood and stress for the morning or the evening. The completion time is
    /// stamped only the first time; the backend refuses to change it afterwards.
    static func checkIn(_ part: DayPart, energy: Int, mood: Int, stress: Int, alreadyCompleted: Bool) -> DayPatch? {
        guard [energy, mood, stress].allSatisfy(scores.contains) else { return nil }
        let flag = part == .morning ? "morningCompleted" : "eveningCompleted"
        return DayPatch(
            set: [
                "\(part.rawValue).energy": .int(energy),
                "\(part.rawValue).mood": .int(mood),
                "\(part.rawValue).stress": .int(stress),
                "checkins.\(flag)": .bool(true),
            ],
            stamp: alreadyCompleted ? [] : ["\(part.rawValue).completedAt"]
        )
    }

    /// Replaces only the sleep of the night that ended this morning.
    static func sleep(minutes: Int, quality: Int) -> DayPatch? {
        guard (1...24 * 60).contains(minutes), scores.contains(quality) else { return nil }
        return DayPatch(set: ["sleep": .map(["durationMinutes": minutes, "quality": quality])])
    }

    /// Adds water (or takes it back with a negative amount) without reading the total first.
    static func water(currentMl: Int?, deltaMl: Int) -> DayPatch? {
        let total = (currentMl ?? 0) + deltaMl
        guard deltaMl != 0, abs(deltaMl) <= 5_000, (0...maxDailyWaterMl).contains(total) else { return nil }
        return DayPatch(add: ["hydration.amountMl": deltaMl])
    }

    /// Two patches as one write.
    func merging(_ other: DayPatch) -> DayPatch {
        DayPatch(
            set: set.merging(other.set) { _, new in new },
            add: add.merging(other.add) { _, new in new },
            stamp: stamp + other.stamp
        )
    }
}
