import Foundation
@testable import bi

/// The backend in memory. Applies day patches the way Firestore would, and lets a test make every call fail.
final class FakeBackend: Backend {
    var fails = false
    var profiles: [String: Profile] = [:]
    var consents: [String: Consent] = [:]
    var days: [String: Day] = [:]
    var completedStamps: [String] = []
    var meals: [Meal] = []
    var suggestionList: [Suggestion] = []
    var islandState = Island()
    var shopItems: [AdaItem] = []
    var deletedAccount = false
    var profileReads = 0
    var adaOpens = 0
    var catalogReads = 0
    var purchaseRequestIDs: [String] = []
    /// The purchase goes through but its answer is lost.
    var losesPurchaseAnswer = false
    private var dayListeners: [String: (Day?) -> Void] = [:]
    private var mealListener: (([Meal]) -> Void)?
    private var nextID = 0

    private func check() throws {
        if fails { throw BackendError.failed }
    }

    func ensureProfile(uid: String, email: String) async throws -> Profile {
        try check()
        profileReads += 1
        let profile = profiles[uid] ?? Profile()
        profiles[uid] = profile
        return profile
    }

    func saveDisplayName(uid: String, name: String) async throws {
        try check()
        profiles[uid, default: Profile()].displayName = name
    }

    func savePreferences(uid: String, interests: [Interest], goal: PrimaryGoal) async throws {
        try check()
        profiles[uid, default: Profile()].interests = interests
        profiles[uid, default: Profile()].primaryGoal = goal
    }

    func completeOnboarding(uid: String, name: String, interests: [Interest], goal: PrimaryGoal) async throws {
        try check()
        profiles[uid] = Profile(displayName: name, interests: interests, primaryGoal: goal, onboardingCompleted: true)
    }

    func consent(uid: String) async throws -> Consent? {
        try check()
        return consents[uid]
    }

    func saveConsent(uid: String, _ consent: Consent) async throws {
        try check()
        consents[uid] = consent
    }

    func observeDay(uid: String, date: String, onChange: @escaping @MainActor (Day?) -> Void) -> Cancel {
        dayListeners[date] = onChange
        onChange(days[date])
        return { [weak self] in self?.dayListeners[date] = nil }
    }

    func save(_ patch: DayPatch, uid: String, date: String, timeZone: String) async throws {
        try check()
        var day = days[date] ?? Day(date: date)
        for (path, value) in patch.set {
            switch (path, value) {
            case ("morning.energy", .int(let score)): day.morning = (day.morning ?? CheckIn()).with(\.energy, score)
            case ("morning.mood", .int(let score)): day.morning = (day.morning ?? CheckIn()).with(\.mood, score)
            case ("morning.stress", .int(let score)): day.morning = (day.morning ?? CheckIn()).with(\.stress, score)
            case ("evening.energy", .int(let score)): day.evening = (day.evening ?? CheckIn()).with(\.energy, score)
            case ("evening.mood", .int(let score)): day.evening = (day.evening ?? CheckIn()).with(\.mood, score)
            case ("evening.stress", .int(let score)): day.evening = (day.evening ?? CheckIn()).with(\.stress, score)
            case ("sleep", .map(let sleep)):
                day.sleepMinutes = sleep["durationMinutes"]
                day.sleepQuality = sleep["quality"]
            default: break
            }
        }
        for path in patch.stamp {
            completedStamps.append(path)
            if path == "morning.completedAt" { day.morning?.isCompleted = true }
            if path == "evening.completedAt" { day.evening?.isCompleted = true }
        }
        if let water = patch.add["hydration.amountMl"] { day.waterMl = (day.waterMl ?? 0) + water }
        days[date] = day
        dayListeners[date]?(day)
    }

    func days(uid: String, from: String, through: String) async throws -> [Day] {
        try check()
        return days.values.filter { $0.date >= from && $0.date <= through }
    }

    func observeMeals(uid: String, date: String, onChange: @escaping @MainActor ([Meal]) -> Void) -> Cancel {
        mealListener = onChange
        onChange(meals)
        return { [weak self] in self?.mealListener = nil }
    }

    func newMealID(uid: String, date: String) -> String {
        nextID += 1
        return "meal-\(nextID)"
    }

    func saveMeal(uid: String, date: String, timeZone: String, id: String, type: MealType, description: String) async throws {
        try check()
        meals.append(Meal(id: id, type: type, description: description, loggedAt: nil))
        mealListener?(meals)
    }

    func deleteMeal(uid: String, date: String, id: String) async throws {
        try check()
        meals.removeAll { $0.id == id }
        mealListener?(meals)
    }

    func suggestions(uid: String) async throws -> [Suggestion] {
        try check()
        return suggestionList
    }

    func openAda() async throws {
        try check()
        adaOpens += 1
    }

    func island(uid: String) async throws -> Island {
        try check()
        return islandState
    }

    func catalog() async throws -> [AdaItem] {
        try check()
        catalogReads += 1
        return shopItems
    }

    func buy(_ item: AdaItem, requestID: String) async throws {
        try check()
        // The same request never buys twice.
        if !purchaseRequestIDs.contains(requestID) {
            purchaseRequestIDs.append(requestID)
            islandState.coins -= item.price
            islandState.ownedItemIDs.append(item.id)
        }
        if losesPurchaseAnswer { throw BackendError.failed }
    }

    func deleteAccount() async throws {
        try check()
        deletedAccount = true
    }
}

private extension CheckIn {
    func with(_ path: WritableKeyPath<CheckIn, Int?>, _ score: Int) -> CheckIn {
        var copy = self
        copy[keyPath: path] = score
        return copy
    }
}
