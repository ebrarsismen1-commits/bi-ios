import Foundation
import Observation

/// The signed-in person's profile and consent. Decides whether the app may open:
/// nothing is asked or logged before explicit consent to processing health data.
@Observable
final class AccountModel {
    enum Gate: Equatable {
        case loading
        case needsConsent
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
            try await backend.ensureProfile(uid: user.id, email: user.email ?? "")
            profile = try await backend.profile(uid: user.id) ?? Profile()
            consent = try await backend.consent(uid: user.id)
            gate = consent?.healthData == true ? .ready : .needsConsent
        } catch {
            gate = .failed
        }
    }

    func giveConsent() async {
        await saveConsent(healthData: true)
    }

    /// Withdrawing closes the app's screens again until consent is given.
    func withdrawConsent() async {
        await saveConsent(healthData: false)
    }

    func saveName(_ name: String) async {
        let name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(50))
        guard !name.isEmpty, name != profile.displayName else { return }
        await save {
            try await backend.saveDisplayName(uid: user.id, name: name)
            profile.displayName = name
        }
    }

    /// The server removes everything the person logged and then the account itself.
    func deleteAccount() async -> Bool {
        await save { try await backend.deleteAccount() }
        deleteFailed = saveFailed
        saveFailed = false
        return !deleteFailed
    }

    private func saveConsent(healthData: Bool) async {
        let next = Consent(healthData: healthData, aiTransfer: healthData && consent?.aiTransfer == true)
        await save {
            try await backend.saveConsent(uid: user.id, next)
            consent = next
            gate = healthData ? .ready : .needsConsent
        }
    }

    private func save(_ work: () async throws -> Void) async {
        guard !isBusy else { return }
        isBusy = true
        saveFailed = false
        do {
            try await work()
        } catch {
            saveFailed = true
        }
        isBusy = false
    }
}
