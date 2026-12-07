import Foundation
import Observation

/// The one model the screens read and change.
@Observable
final class AppModel {
    var state = UserState()
    var isLoaded = false
    /// bi'+ subscriptions through StoreKit.
    let purchases = Purchases()
    /// The daily reminder notification.
    let reminders = Reminders()
    /// Today's steps from the Health app.
    let steps = StepCounter()
    /// Whether the wellness island is open: an active bi'+ subscription, as the App Store says.
    var premium: Bool { purchases.isPremium }

    private let local = LocalStore()
    private let remote: Store?
    private var pendingSave: Task<Void, Never>?
    /// True from a change until Firebase has it.
    private var remoteIsBehind = false

    /// The archipelago: neighbors and the shared island.
    let circle: CircleModel
    /// Meal estimates and the chat; nil when the app runs without Firebase.
    let assistant: Assistant?

    init(remote: Store?, circles: CircleBackend? = nil, assistant: Assistant? = nil) {
        self.remote = remote
        circle = CircleModel(backend: circles)
        self.assistant = assistant
    }

    /// Whether the person agreed that photos and messages go to Gemini to be answered.
    var assistantAllowed: Bool { state.assistantConsent != nil }

    func allowAssistant() {
        state.assistantConsent = .now
        commit()
    }

    /// Someone who finished onboarding before the consent step existed is asked once before the tabs.
    var needsHealthConsent: Bool { state.onboarded && state.healthConsent == nil }

    func giveHealthConsent() {
        state.healthConsent = .now
        commit()
    }

    // MARK: Loading and saving

    func load() async {
        let localState = try? await local.load()
        let remoteState = try? await remote?.load()
        let chosen = Self.newer(local: localState, remote: remoteState)
        var loaded = chosen ?? UserState()
        // A goal outside the allowed range, e.g. from an older version, is dropped.
        if let target = loaded.calorieTarget, !Self.isAcceptableCalorieTarget(target) { loaded.calorieTarget = nil }
        state = loaded
        isLoaded = true
        todayKey = DayKey.today
        // Changes that never reached Firebase, e.g. the app closed right after them, go up now.
        if remote != nil, let localState, chosen == localState, localState != remoteState { commit() }
        circle.start(today: todayKey)
        // Not awaited: offline, Firestore waits for the server and would hold everything below.
        if state.onboarded { Task { [circle, state, todayKey] in await circle.publish(ProfileCard(state: state, today: todayKey)) } }
        // Keeps the schedule in step with the saved hour, e.g. after a reinstall. Never prompts.
        if state.onboarded { await reminders.apply(hour: state.reminderHour, ask: false) }
    }

    /// The copy to start from: the more recently changed one, the server's when unsure.
    static func newer(local: UserState?, remote: UserState?) -> UserState? {
        guard let local, let remote else { return remote ?? local }
        return (local.modified ?? .distantPast) > (remote.modified ?? .distantPast) ? local : remote
    }

    /// Saves the current state: at once on the device, shortly after to Firebase.
    func commit() {
        state.modified = .now
        let snapshot = state
        let day = todayKey
        remoteIsBehind = remote != nil
        pendingSave?.cancel()
        pendingSave = Task { [weak self, local, remote, circle] in
            try? await local.save(snapshot)
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            if (try? await remote?.save(snapshot)) != nil, !Task.isCancelled { self?.remoteIsBehind = false }
            // Neighbors see only the nickname and counts, refreshed with every save.
            if snapshot.onboarded { await circle.publish(ProfileCard(state: snapshot, today: day)) }
        }
    }

    /// Sends a change still waiting for Firebase now, e.g. when the app goes to the background.
    func flush() async {
        guard remoteIsBehind, let remote else { return }
        pendingSave?.cancel()
        let snapshot = state
        try? await local.save(snapshot)
        if (try? await remote.save(snapshot)) != nil { remoteIsBehind = false }
    }

    /// Removes the person's data in Firebase and here, then starts over at onboarding.
    /// Throws when the server copy could not be removed; then nothing here is changed.
    func deleteEverything() async throws {
        pendingSave?.cancel()
        // A save already sending must not recreate the server copy after it is deleted.
        await pendingSave?.value
        try await circle.removeEverything()
        try await remote?.deleteAll()
        try? await local.deleteAll()
        remoteIsBehind = false
        await reminders.apply(hour: nil, ask: false)
        // A subscription belongs to the Apple Account, so it is not cancelled here.
        state = UserState()
        circle.start(today: todayKey)
    }

    // MARK: Today

    /// The day the screens show. Moves on at midnight and when the app comes back to the front.
    private(set) var todayKey = DayKey.today

    /// Call when the day may have changed; does nothing if it has not.
    func dayMayHaveChanged() async {
        guard rollOver(to: DayKey.today) else { return }
        if state.onboarded { Task { [circle, state, todayKey] in await circle.publish(ProfileCard(state: state, today: todayKey)) } }
    }

    /// Moves "today" to `key`. False when it already was that day.
    @discardableResult
    func rollOver(to key: String) -> Bool {
        guard key != todayKey else { return false }
        todayKey = key
        circle.changeDay(key)
        return true
    }

    var today: DayLog {
        get { state.log(on: todayKey) }
        set {
            state.days[todayKey] = newValue
            commit()
        }
    }

    func isDone(_ habit: Habit) -> Bool { today.done.contains(habit.id) }

    func toggle(_ habit: Habit) {
        var log = today
        if let index = log.done.firstIndex(of: habit.id) {
            log.done.remove(at: index)
        } else {
            log.done.append(habit.id)
        }
        today = log
    }

    /// Finishing a guided session ticks its habit, if the person has it and has not ticked it yet.
    func finish(_ session: GuidedSession) {
        guard let id = session.habitID, let habit = state.habits.first(where: { $0.id == id }),
              !isDone(habit) else { return }
        toggle(habit)
    }

    /// Neighbors' cards count at most this many habits.
    static let maxHabits = 50

    func addHabit(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, state.habits.count < Self.maxHabits else { return }
        let area = state.areas.first ?? .bakim
        state.habits.append(Habit(id: UUID().uuidString, title: String(trimmed.prefix(40)), area: area))
        commit()
    }

    /// Days already logged keep the habit's tick; it only leaves the list.
    func removeHabit(_ habit: Habit) {
        state.habits.removeAll { $0.id == habit.id }
        commit()
    }

    // MARK: Meals, water, workouts

    func addMeals(_ meals: [Meal]) {
        var log = today
        log.meals.append(contentsOf: meals)
        today = log
    }

    func removeMeal(_ meal: Meal) {
        var log = today
        log.meals.removeAll { $0.id == meal.id }
        today = log
    }

    func setWater(_ glasses: Int) {
        var log = today
        log.water = min(max(glasses, 0), 20)
        today = log.tickingMetHabits(state.habits)
    }

    func addWorkout(_ workout: Workout) {
        var log = today
        log.workouts.append(workout)
        today = log.tickingMetHabits(state.habits)
    }

    func setSleep(_ hours: Int?) {
        var log = today
        log.sleepHours = log.sleepHours == hours ? nil : hours
        today = log
    }

    func setEnergy(_ level: Level) {
        var log = today
        log.energy = log.energy == level ? nil : level
        today = log
    }

    func setStress(_ level: Level) {
        var log = today
        log.stress = log.stress == level ? nil : level
        today = log
    }

    func removeWorkout(_ workout: Workout) {
        var log = today
        log.workouts.removeAll { $0.id == workout.id }
        today = log
    }

    /// Accepts a goal between 1200 and 5000 kcal; anything else clears nothing and is ignored.
    static func isAcceptableCalorieTarget(_ value: Int) -> Bool { (1200...5000).contains(value) }

    @discardableResult
    func setCalorieTarget(_ value: Int?) -> Bool {
        if let value, !Self.isAcceptableCalorieTarget(value) { return false }
        state.calorieTarget = value
        commit()
        return true
    }

    func startCycleToday() {
        state.cycleStart = todayKey
        commit()
    }

    func rename(_ nickname: String) {
        let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        state.nickname = String(trimmed.prefix(24))
        commit()
    }

    func setReminder(hour: Int?) {
        state.reminderHour = hour
        commit()
        Task { await reminders.apply(hour: hour, ask: true) }
    }

    var doneToday: Int { state.habits.filter { isDone($0) }.count }
    var streak: Int { state.streak(today: todayKey) }
}
