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

    /// The archipelago: neighbors and the shared island.
    let circle: CircleModel

    init(remote: Store?, circles: CircleBackend? = nil) {
        self.remote = remote
        circle = CircleModel(backend: circles)
    }

    // MARK: Loading and saving

    func load() async {
        let localState = try? await local.load()
        let remoteState = try? await remote?.load()
        state = remoteState ?? localState ?? UserState()
        isLoaded = true
        todayKey = DayKey.today
        circle.start(today: todayKey)
        if state.onboarded { await circle.publish(ProfileCard(state: state, today: todayKey)) }
        // Keeps the schedule in step with the saved hour, e.g. after a reinstall. Never prompts.
        if state.onboarded { await reminders.apply(hour: state.reminderHour, ask: false) }
    }

    /// Saves the current state: at once on the device, shortly after to Firebase.
    func commit() {
        let snapshot = state
        let day = todayKey
        pendingSave?.cancel()
        pendingSave = Task { [local, remote, circle] in
            try? await local.save(snapshot)
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            try? await remote?.save(snapshot)
            // Neighbors see only the nickname and counts, refreshed with every save.
            if snapshot.onboarded { await circle.publish(ProfileCard(state: snapshot, today: day)) }
        }
    }

    /// Removes the person's data here and in Firebase, then starts over at onboarding.
    func deleteEverything() async {
        pendingSave?.cancel()
        try? await local.deleteAll()
        try? await remote?.deleteAll()
        await reminders.apply(hour: nil, ask: false)
        // A subscription belongs to the Apple Account, so it is not cancelled here.
        state = UserState()
    }

    // MARK: Today

    /// The day the screens show. Moves on at midnight and when the app comes back to the front.
    private(set) var todayKey = DayKey.today

    /// Call when the day may have changed; does nothing if it has not.
    func dayMayHaveChanged() async {
        guard rollOver(to: DayKey.today) else { return }
        if state.onboarded { await circle.publish(ProfileCard(state: state, today: todayKey)) }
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

    func addHabit(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let area = state.areas.first ?? .bakim
        state.habits.append(Habit(id: UUID().uuidString, title: String(trimmed.prefix(40)), area: area))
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
        today = log
    }

    func addWorkout(_ workout: Workout) {
        var log = today
        log.workouts.append(workout)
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
