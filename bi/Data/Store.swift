import Foundation

/// Where a person's state is kept. The app always keeps a local copy and, when Firebase is
/// configured, a remote one.
protocol Store {
    func load() async throws -> UserState?
    func save(_ state: UserState) async throws
    func deleteAll() async throws
}

/// The copy on this device.
struct LocalStore: Store {
    private let key = "bi.state"

    func load() async throws -> UserState? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try JSONDecoder().decode(UserState.self, from: data)
    }

    func save(_ state: UserState) async throws {
        UserDefaults.standard.set(try JSONEncoder().encode(state), forKey: key)
    }

    func deleteAll() async throws {
        UserDefaults.standard.removeObject(forKey: key)
    }
}

enum StoreFactory {
    /// The Firebase store when Firebase is configured (see `FirebaseSetup`), otherwise nil and
    /// the app runs on the local copy alone.
    static func makeRemote() -> Store? {
        FirebaseSetup.configure() ? FirebaseStore() : nil
    }

    /// The archipelago needs Firebase; without it the tab says so.
    static func makeCircles() -> CircleBackend? {
        FirebaseSetup.configure() ? FirebaseCircles(functions: FirebaseSetup.functions()) : nil
    }

    /// Meal photos and the chat need the Cloud Functions; without Firebase they are hidden.
    static func makeAssistant() -> Assistant? {
        FirebaseSetup.configure() ? FirebaseAssistant(functions: FirebaseSetup.functions()) : nil
    }
}
