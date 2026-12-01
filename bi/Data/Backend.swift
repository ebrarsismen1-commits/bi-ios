import Foundation

/// Stops a live subscription.
typealias Cancel = @MainActor () -> Void

nonisolated enum BackendError: Error, Equatable {
    /// The server wants a fresh sign in before it deletes an account.
    case recentLoginRequired
    case failed
}

/// Everything the app asks of the bi’ backend (Firestore and Cloud Functions in the ILND repo).
/// The app only writes what it owns: the profile, consent and days. Meals go through
/// `saveMealEntry`; everything derived is read-only.
protocol Backend {
    // Profile and consent
    func ensureProfile(uid: String, email: String) async throws
    func profile(uid: String) async throws -> Profile?
    func saveDisplayName(uid: String, name: String) async throws
    /// Replaces what the person focuses on and their one goal. After onboarding neither may be empty.
    func savePreferences(uid: String, interests: [Interest], goal: PrimaryGoal) async throws
    /// Saves the first answers and marks onboarding done, in one write. It cannot be undone.
    func completeOnboarding(uid: String, name: String, interests: [Interest], goal: PrimaryGoal) async throws
    /// nil when the person has not answered yet.
    func consent(uid: String) async throws -> Consent?
    func saveConsent(uid: String, _ consent: Consent) async throws

    // Days
    func observeDay(uid: String, date: String, onChange: @escaping @MainActor (Day?) -> Void) -> Cancel
    func save(_ patch: DayPatch, uid: String, date: String, timeZone: String) async throws
    func days(uid: String, from: String, through: String) async throws -> [Day]

    // Meals
    func observeMeals(uid: String, date: String, onChange: @escaping @MainActor ([Meal]) -> Void) -> Cancel
    func newMealID(uid: String, date: String) -> String
    func saveMeal(uid: String, date: String, timeZone: String, id: String, type: MealType, description: String) async throws
    func deleteMeal(uid: String, date: String, id: String) async throws

    // Insights (written by the server, read here)
    /// The newest set of suggestions, most important first.
    func suggestions(uid: String) async throws -> [Suggestion]

    // Ada (written by the server, read here; buying goes through a function)
    /// Creates the wallet and the starter island the first time. Safe to repeat.
    func openAda() async throws
    func island(uid: String) async throws -> Island
    /// Every piece that exists, for sale or not.
    func catalog() async throws -> [AdaItem]
    func buy(_ item: AdaItem, requestID: String) async throws

    // Account
    func deleteAccount() async throws
}
