import Foundation
import Observation

/// Today's day document and meals, kept live, and the few things that can be logged.
@Observable
final class TodayModel {
    static let glassMl = 250

    private let uid: String
    private let backend: Backend
    private let timeZone: TimeZone
    private let now: () -> Date
    private var cancels: [Cancel] = []

    private(set) var date: String
    private(set) var day: Day?
    private(set) var meals: [Meal] = []
    private(set) var isSaving = false
    /// The last save did not reach the server.
    var saveFailed = false

    init(uid: String, backend: Backend, timeZone: TimeZone = .current, now: @escaping () -> Date = Date.init) {
        self.uid = uid
        self.backend = backend
        self.timeZone = timeZone
        self.now = now
        date = DayKey.string(for: now(), in: timeZone)
    }

    var suggestedPart: DayPart { DayPart.suggested(at: now(), in: timeZone) }

    var suggestedMealType: MealType {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return MealType.suggested(hour: calendar.component(.hour, from: now()))
    }

    var displayDate: Date { DayKey.date(for: date, in: timeZone) ?? now() }

    /// Follows today's documents. Calling it again after midnight moves to the new day.
    func start() {
        let today = DayKey.string(for: now(), in: timeZone)
        guard cancels.isEmpty || today != date else { return }
        stop()
        if today != date {
            date = today
            day = nil
            meals = []
        }
        cancels = [
            backend.observeDay(uid: uid, date: date) { [weak self] day in self?.day = day },
            backend.observeMeals(uid: uid, date: date) { [weak self] meals in self?.meals = meals },
        ]
    }

    func stop() {
        cancels.forEach { $0() }
        cancels = []
    }

    /// Saves one check-in. The morning one may carry last night's sleep.
    func saveCheckIn(_ part: DayPart, energy: Int, mood: Int, stress: Int, sleep: (minutes: Int, quality: Int)? = nil) async -> Bool {
        let done = day?.checkIn(part)?.isCompleted == true
        guard var patch = DayPatch.checkIn(part, energy: energy, mood: mood, stress: stress, alreadyCompleted: done) else { return false }
        if let sleep {
            guard let sleepPatch = DayPatch.sleep(minutes: sleep.minutes, quality: sleep.quality) else { return false }
            patch = patch.merging(sleepPatch)
        }
        return await save { try await backend.save(patch, uid: uid, date: date, timeZone: timeZone.identifier) }
    }

    /// Adds water, or takes it back with a negative amount.
    func addWater(_ ml: Int) async {
        guard let patch = DayPatch.water(currentMl: day?.waterMl, deltaMl: ml) else { return }
        _ = await save { try await backend.save(patch, uid: uid, date: date, timeZone: timeZone.identifier) }
    }

    func addMeal(type: MealType, description: String) async -> Bool {
        let description = String(description.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2000))
        guard !description.isEmpty else { return false }
        let id = backend.newMealID(uid: uid, date: date)
        return await save {
            try await backend.saveMeal(uid: uid, date: date, timeZone: timeZone.identifier, id: id, type: type, description: description)
        }
    }

    func delete(_ meal: Meal) async {
        _ = await save { try await backend.deleteMeal(uid: uid, date: date, id: meal.id) }
    }

    private func save(_ work: () async throws -> Void) async -> Bool {
        isSaving = true
        saveFailed = false
        defer { isSaving = false }
        do {
            try await work()
            return true
        } catch {
            saveFailed = true
            return false
        }
    }
}
