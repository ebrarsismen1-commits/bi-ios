import Foundation
import Observation

/// What the archipelago needs from the server. Firebase in the app, a fake in tests.
protocol CircleBackend: AnyObject {
    /// Calls `onChange` with nil when the person is in no archipelago, and again on every change.
    func observe(today: String, onChange: @escaping (Archipelago?) -> Void)
    /// Moves "today" on after midnight: what was sent and received starts again from nothing.
    func changeDay(_ today: String)
    func publish(_ card: ProfileCard) async throws
    func create(name: String) async throws
    func join(code: String) async throws
    func leave() async throws
    func send(_ kind: InteractionKind, to neighbor: String) async throws
    /// Before the account is deleted: leaves the archipelago, removes the card and stops listening.
    func removeEverything() async throws
}

nonisolated enum CircleError: Error, Equatable {
    case invalidName, invalidCode, notFound, full, alreadyMember, alreadySent, offline

    /// What the screen says.
    var message: String {
        switch self {
        case .invalidName: "Adın 1 ile 24 karakter arasında olmalı."
        case .invalidCode: "Davet kodu 6 harf ve rakamdan oluşur."
        case .notFound: "Bu kodla bir takımada bulunamadı."
        case .full: "Bu takımada dolu. En fazla 8 kişi olabilir."
        case .alreadyMember: "Zaten bir takımadadasın."
        case .alreadySent: "Bunu bugün zaten yaptın."
        case .offline: "Bağlantı kurulamadı. Biraz sonra tekrar dene."
        }
    }
}

/// The "Takımada" tab's state: in which archipelago the person is, and acting in it.
@Observable
final class CircleModel {
    enum Status: Equatable {
        /// This build has no Firebase, so there is no one to share with.
        case unavailable
        case loading
        case none
        case member(Archipelago)
    }

    private(set) var status: Status
    private(set) var isWorking = false
    var error: CircleError?

    private let backend: CircleBackend?
    private var observing = false

    init(backend: CircleBackend?) {
        self.backend = backend
        status = backend == nil ? .unavailable : .loading
    }

    func start(today: String) {
        guard let backend, !observing else { return }
        observing = true
        backend.observe(today: today) { [weak self] archipelago in
            self?.status = archipelago.map(Status.member) ?? .none
        }
    }

    func changeDay(_ today: String) {
        guard observing else { return }
        backend?.changeDay(today)
    }

    /// Leaves the archipelago and removes the card; `start` listens again for the next account.
    func removeEverything() async throws {
        guard let backend else { return }
        try await backend.removeEverything()
        observing = false
        status = .loading
    }

    func publish(_ card: ProfileCard) async {
        try? await backend?.publish(card)
    }

    func create(name: String) async { await run { try await $0.create(name: name) } }
    func join(code: String) async { await run { try await $0.join(code: code) } }
    func leave() async { await run { try await $0.leave() } }

    func send(_ kind: InteractionKind, to neighbor: String) async {
        await run { try await $0.send(kind, to: neighbor) }
        if error == .alreadySent { error = nil }
    }

    private func run(_ work: (CircleBackend) async throws -> Void) async {
        guard let backend else { return }
        isWorking = true
        error = nil
        defer { isWorking = false }
        do {
            try await work(backend)
        } catch let circleError as CircleError {
            error = circleError
        } catch {
            self.error = .offline
        }
    }
}
