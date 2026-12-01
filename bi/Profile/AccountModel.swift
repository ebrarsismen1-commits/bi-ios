import Foundation
import Observation

/// The signed-in person's profile and consent. Decides whether the app may open:
/// nothing is asked or logged before explicit consent to processing health data.
@Observable
final class AccountModel {
    enum Gate: Equatable {
        case loading
        case needsConsent
        /// Consent is given but the first questions are not answered yet.
        case needsOnboarding
        case ready
        case failed
    }

    let user: AuthUser
    private let backend: Backend

    private(set) var gate: Gate = .loading
    private(set) var profile = Profile()
    private(set) var consent: Consent?
    private(set) var isBusy = false
    /// The last save did not reach the server.
    var saveFailed = false
    /// The server could not finish deleting the account. Trying again is safe.
    var deleteFailed = false

    init(user: AuthUser, backend: Backend) {
        self.user = user
        self.backend = backend
    }

    /// Makes sure the profile exists, then reads the consent answer.
    func load() async {
        gate = .loading
        do {
            profile = try await backend.ensureProfile(uid: user.id, email: user.email ?? "")
            consent = try await backend.consent(uid: user.id)
            gate = openGate
        } catch {
            gate = .failed
        }
    }

    /// Consent comes first; then the first questions, once.
    private var openGate: Gate {
        guard consent?.healthData == true else { return .needsConsent }
        return profile.onboardingCompleted ? .ready : .needsOnboarding
    }

    /// Saves the first answers. The app opens when `enterApp()` is called, so the last page can be shown.
    func completeOnboarding(_ answers: OnboardingAnswers) async -> Bool {
        guard answers.isComplete, let goal = answers.goal else { return false }
        await save {
            try await backend.completeOnboarding(uid: user.id, name: answers.trimmedName, interests: answers.orderedInterests, goal: goal)
            profile = Profile(displayName: answers.trimmedName, interests: answers.orderedInterests, primaryGoal: goal, onboardingCompleted: true)
        }
        return profile.onboardingCompleted
    }

    func enterApp() {
        gate = openGate
    }

    func giveConsent() async {
        await saveConsent(healthData: true)
    }

    /// Withdrawing closes the app's screens again until consent is given.
    func withdrawConsent() async {
        await saveConsent(healthData: false)
    }

    /// True when the profile now carries this name. An empty name is never saved.
    @discardableResult
    func saveName(_ name: String) async -> Bool {
        guard let name = ProfileRules.name(name) else { return false }
        guard name != profile.displayName else { return true }
        await save {
            try await backend.saveDisplayName(uid: user.id, name: name)
            profile.displayName = name
        }
        return profile.displayName == name
    }

    /// True when the profile now carries these choices. The backend refuses a profile
    /// without an interest or without a goal, so neither is sent.
    @discardableResult
    func savePreferences(_ draft: PreferencesDraft) async -> Bool {
        guard draft.isValid, let goal = draft.goal else { return false }
        let interests = draft.orderedInterests
        guard interests != profile.interests || goal != profile.primaryGoal else { return true }
        await save {
            try await backend.savePreferences(uid: user.id, interests: interests, goal: goal)
            profile.interests = interests
            profile.primaryGoal = goal
        }
        return profile.interests == interests && profile.primaryGoal == goal
    }

    /// The server removes everything the person logged and then the account itself.
    func deleteAccount() async -> Bool {
        // A save that could not start has deleted nothing.
        let deleted = await save { try await backend.deleteAccount() }
        deleteFailed = !deleted
        saveFailed = false
        return deleted
    }

    private func saveConsent(healthData: Bool) async {
        let next = Consent(healthData: healthData, aiTransfer: healthData && consent?.aiTransfer == true)
        await save {
            try await backend.saveConsent(uid: user.id, next)
            consent = next
            gate = openGate
        }
    }

    /// False when the work failed, or did not run because another save is under way.
    @discardableResult
    private func save(_ work: () async throws -> Void) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        saveFailed = false
        defer { isBusy = false }
        do {
            try await work()
            return true
        } catch {
            saveFailed = true
            return false
        }
    }
}
