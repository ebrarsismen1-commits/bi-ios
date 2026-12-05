import Foundation
import Observation

/// The one model the screens read and change.
@Observable
final class AppModel {
    var state = UserState()
    var isLoaded = false
    /// Whether the wellness island is open. There is no purchase flow yet: the paywall button
    /// flips this on the device. StoreKit has to replace it before release.
    private(set) var premium = UserDefaults.standard.bool(forKey: "bi.debugPremium")

    private let local = LocalStore()
    private let remote: Store?
    private var pendingSave: Task<Void, Never>?

    init(remote: Store?) {
        self.remote = remote
    }

    // MARK: Loading and saving

    func load() async {
        let localState = try? await local.load()
        let remoteState = try? await remote?.load()
        state = remoteState ?? localState ?? UserState()
        isLoaded = true
    }

    /// Saves the current state: at once on the device, shortly after to Firebase.
    func commit() {
        let snapshot = state
        pendingSave?.cancel()
        pendingSave = Task { [local, remote] in
            try? await local.save(snapshot)
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            try? await remote?.save(snapshot)
        }
    }

    func setPremium(_ value: Bool) {
        premium = value
        UserDefaults.standard.set(value, forKey: "bi.debugPremium")
    }

    /// Removes the person's data here and in Firebase, then starts over at onboarding.
    func deleteEverything() async {
        pendingSave?.cancel()
        try? await local.deleteAll()
        try? await remote?.deleteAll()
        setPremium(false)
        state = UserState()
    }

    // MARK: Today

    var todayKey: String { DayKey.today }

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

    var doneToday: Int { state.habits.filter { isDone($0) }.count }
    var streak: Int { state.streak(today: todayKey) }
}
