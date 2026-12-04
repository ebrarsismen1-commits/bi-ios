import Foundation

// What the app reads from Firestore, as plain values. The shapes are owned by the
// backend (`backend/` in this repo); a value that was not recorded stays nil, never 0.

/// One morning or evening check-in. Scores are 1 (lowest) to 10 (highest).
nonisolated struct CheckIn: Equatable, Sendable {
    var energy: Int?
    var mood: Int?
    var stress: Int?
    var isCompleted = false

    init(energy: Int? = nil, mood: Int? = nil, stress: Int? = nil, isCompleted: Bool = false) {
        self.energy = energy
        self.mood = mood
        self.stress = stress
        self.isCompleted = isCompleted
    }

    init?(data: Any?) {
        guard let data = data as? [String: Any] else { return nil }
        energy = data["energy"] as? Int
        mood = data["mood"] as? Int
        stress = data["stress"] as? Int
        isCompleted = data["completedAt"] != nil
    }
}

/// `users/{uid}/days/{date}`.
nonisolated struct Day: Equatable, Sendable {
    var date: String
    var sleepMinutes: Int?
    var sleepQuality: Int?
    var morning: CheckIn?
    var evening: CheckIn?
    var waterMl: Int?

    init(
        date: String, sleepMinutes: Int? = nil, sleepQuality: Int? = nil,
        morning: CheckIn? = nil, evening: CheckIn? = nil, waterMl: Int? = nil
    ) {
        self.date = date
        self.sleepMinutes = sleepMinutes
        self.sleepQuality = sleepQuality
        self.morning = morning
        self.evening = evening
        self.waterMl = waterMl
    }

    init?(data: [String: Any]) {
        guard let date = data["date"] as? String else { return nil }
        self.date = date
        let sleep = data["sleep"] as? [String: Any]
        sleepMinutes = sleep?["durationMinutes"] as? Int
        sleepQuality = sleep?["quality"] as? Int
        morning = CheckIn(data: data["morning"])
        evening = CheckIn(data: data["evening"])
        waterMl = (data["hydration"] as? [String: Any])?["amountMl"] as? Int
    }

    func checkIn(_ part: DayPart) -> CheckIn? {
        part == .morning ? morning : evening
    }

    /// The evening check-in once it is done, otherwise the morning one.
    var latestCheckIn: CheckIn? {
        [evening, morning].compactMap { $0 }.first { $0.isCompleted }
    }
}

nonisolated enum MealType: String, CaseIterable, Sendable {
    case breakfast
    case lunch
    case dinner
    case snack

    /// A default for the time of day; the person can change it.
    static func suggested(hour: Int) -> MealType {
        switch hour {
        case 5..<11: .breakfast
        case 11..<15: .lunch
        case 17..<22: .dinner
        default: .snack
        }
    }
}

/// `users/{uid}/days/{date}/meals/{id}`.
nonisolated struct Meal: Equatable, Identifiable, Sendable {
    let id: String
    var type: MealType
    var description: String
    var loggedAt: Date?
}

/// One server-made suggestion. The server stores only the key; the words live in the app.
nonisolated enum Suggestion: String, CaseIterable, Sendable {
    case rest = "sleep_recovery.protect_rest_time"
    case gentleRoutine = "energy_routine.keep_routine_gentle"
    case shortPause = "stress.schedule_short_pause"
    case lightMovement = "movement.add_light_movement"
    case water = "hydration.keep_water_within_reach"
    case checkIn = "check_in.complete_daily_check_in"
}

/// Something that can stand on the island, from the shared catalog `adan_items`.
nonisolated struct AdaItem: Equatable, Identifiable, Sendable {
    let id: String
    var nameEnglish: String
    var nameTurkish: String
    var price: Int
    var variantID: String
    /// Only one can be owned.
    var isUnique: Bool
    /// Starter pieces are in the catalog but not in the shop.
    var isForSale = true

    init(id: String, nameEnglish: String, nameTurkish: String, price: Int, variantID: String, isUnique: Bool, isForSale: Bool = true) {
        self.id = id
        self.nameEnglish = nameEnglish
        self.nameTurkish = nameTurkish
        self.price = price
        self.variantID = variantID
        self.isUnique = isUnique
        self.isForSale = isForSale
    }

    init?(data: [String: Any]) {
        let text = data["localization"] as? [String: [String: Any]]
        let variants = data["variants"] as? [[String: Any]] ?? []
        guard let id = data["itemId"] as? String,
              let price = data["priceCoins"] as? Int,
              let english = text?["en"]?["name"] as? String,
              let turkish = text?["tr"]?["name"] as? String,
              let variant = variants.first(where: { $0["enabled"] as? Bool == true })?["variantId"] as? String
        else { return nil }
        self.init(
            id: id, nameEnglish: english, nameTurkish: turkish, price: price, variantID: variant,
            isUnique: data["ownershipMode"] as? String == "unique",
            isForSale: data["active"] as? Bool == true
        )
    }

    func name(for locale: Locale) -> String {
        locale.language.languageCode?.identifier == "tr" ? nameTurkish : nameEnglish
    }
}

/// How lively the island is; it follows how recently the person checked in.
nonisolated enum Vitality: String, Sendable {
    case active
    case calm
    case dormant

    /// Lively for a day after the person last took part, calm for three days, resting after that.
    /// nil while they have never taken part.
    init?(lastActive: Date?, now: Date) {
        guard let lastActive else { return nil }
        switch now.timeIntervalSince(lastActive) {
        case ..<(24 * 3600): self = .active
        case ..<(72 * 3600): self = .calm
        default: self = .dormant
        }
    }
}

/// The person's side of Ada: coins, liveliness and what they own.
nonisolated struct Island: Equatable, Sendable {
    var coins = 0
    var vitality: Vitality?
    /// Item ids, one per owned piece.
    var ownedItemIDs: [String] = []

    func count(of item: AdaItem) -> Int {
        ownedItemIDs.count { $0 == item.id }
    }

    func canBuy(_ item: AdaItem) -> Bool {
        coins >= item.price && !(item.isUnique && count(of: item) > 0)
    }
}

/// What the person wants bi’ to pay attention to. The raw values are the backend's and never change.
nonisolated enum Interest: String, CaseIterable, Sendable {
    case nutrition
    case mentalWellbeing = "mental_wellbeing"
    case sleep
    case movement
    case routine
    case generalWellbeing = "general_wellbeing"
}

/// The one goal the person picked as most important.
nonisolated enum PrimaryGoal: String, CaseIterable, Sendable {
    case moreEnergy = "more_energy"
    case healthierHabits = "healthier_habits"
    case betterNutrition = "better_nutrition"
    case betterSleep = "better_sleep"
    case manageStress = "manage_stress"
    case balancedLife = "balanced_life"
}

/// The part of `users/{uid}` this app shows.
nonisolated struct Profile: Equatable, Sendable {
    var displayName: String?
    var interests: [Interest] = []
    var primaryGoal: PrimaryGoal?
    /// The first questions were answered. It never goes back to false.
    var onboardingCompleted = false

    init(displayName: String? = nil, interests: [Interest] = [], primaryGoal: PrimaryGoal? = nil, onboardingCompleted: Bool = false) {
        self.displayName = displayName
        self.interests = interests
        self.primaryGoal = primaryGoal
        self.onboardingCompleted = onboardingCompleted
    }

    init(data: [String: Any]) {
        let preferences = data["preferences"] as? [String: Any]
        displayName = data["displayName"] as? String
        interests = (preferences?["interests"] as? [String] ?? []).compactMap(Interest.init(rawValue:))
        primaryGoal = (preferences?["primaryGoal"] as? String).flatMap(PrimaryGoal.init(rawValue:))
        onboardingCompleted = (data["onboarding"] as? [String: Any])?["completed"] as? Bool == true
    }
}

/// The answers to the first questions, while they are being given.
nonisolated struct OnboardingAnswers: Equatable, Sendable {
    static let maxNameLength = 50

    var name = ""
    var interests: Set<Interest> = []
    var goal: PrimaryGoal?

    var trimmedName: String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxNameLength))
    }

    /// In the backend's order, so the saved list is the same however they were tapped.
    var orderedInterests: [Interest] { Interest.allCases.filter(interests.contains) }

    /// The backend completes onboarding only with a name, at least one interest and a goal.
    var isComplete: Bool { !trimmedName.isEmpty && !interests.isEmpty && goal != nil }
}

/// `users/{uid}/consent/current`: explicit consent, asked per purpose.
nonisolated struct Consent: Equatable, Sendable {
    /// Processing health data at all. Nothing is logged without it.
    var healthData: Bool
    /// Sending records to the AI provider abroad. This app has no AI feature, so it only keeps the stored answer.
    var aiTransfer: Bool
}
