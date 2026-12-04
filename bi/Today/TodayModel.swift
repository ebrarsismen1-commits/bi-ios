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
    /// The day's document has arrived at least once (it may still be empty).
    private(set) var isLoaded = false
    /// Amounts of water added on this device today, newest last, so the last one can be taken back.
    private(set) var waterLog: [Int] = []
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

    var greeting: Greeting { Greeting.at(now(), in: timeZone) }

    /// The seven days of this week, for the strip at the top of Today.
    func week(firstWeekday: Int = Calendar.current.firstWeekday) -> [WeekDay] {
        WeekStrip.days(around: displayDate, in: timeZone, firstWeekday: firstWeekday)
    }

    var waterMl: Int { day?.waterMl ?? 0 }

    var progress: DayProgress { DayProgress(day: day, mealCount: meals.count) }

    /// Whether this much water can still be logged today.
    func canAddWater(_ ml: Int) -> Bool {
        ml > 0 && DayPatch.water(currentMl: day?.waterMl, deltaMl: ml) != nil
    }

    /// What "undo" takes back: the last amount added here, otherwise one glass (or what is left of it).
    var undoWaterMl: Int? {
        if let last = waterLog.last, last <= waterMl { return last }
        return waterMl > 0 ? min(Self.glassMl, waterMl) : nil
    }

    /// Follows today's documents. Calling it again after midnight moves to the new day.
    func start() {
        let today = DayKey.string(for: now(), in: timeZone)
        guard cancels.isEmpty || today != date else { return }
        stop()
        if today != date {
            date = today
            day = nil
            meals = []
            isLoaded = false
            waterLog = []
        }
        // A snapshot of the day before can still arrive after the switch; it is not today's.
        let key = date
        cancels = [
            backend.observeDay(uid: uid, date: key) { [weak self] day in
                guard let self, self.date == key else { return }
                self.day = day
                self.isLoaded = true
            },
            backend.observeMeals(uid: uid, date: key) { [weak self] meals in
                guard let self, self.date == key else { return }
                self.meals = meals
            },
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

    /// Saves last night's sleep on its own, without a check-in.
    func saveSleep(minutes: Int, quality: Int) async -> Bool {
        guard let patch = DayPatch.sleep(minutes: minutes, quality: quality) else { return false }
        return await save { try await backend.save(patch, uid: uid, date: date, timeZone: timeZone.identifier) }
    }

    /// Adds water, or takes it back with a negative amount.
    @discardableResult
    func addWater(_ ml: Int) async -> Bool {
        guard let patch = DayPatch.water(currentMl: day?.waterMl, deltaMl: ml) else { return false }
        let saved = await save { try await backend.save(patch, uid: uid, date: date, timeZone: timeZone.identifier) }
        if saved, ml > 0 { waterLog.append(ml) }
        return saved
    }

    /// Takes back the last water that was added.
    @discardableResult
    func undoWater() async -> Bool {
        guard let ml = undoWaterMl else { return false }
        let saved = await addWater(-ml)
        if saved, waterLog.last == ml { waterLog.removeLast() } else if saved { waterLog = [] }
        return saved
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

    /// One save at a time: a second one would be checked against a total that is about to change.
    private func save(_ work: () async throws -> Void) async -> Bool {
        guard !isSaving else { return false }
        // The app may have stayed open past midnight; what is logged now belongs to the new day.
        if !cancels.isEmpty { start() }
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
