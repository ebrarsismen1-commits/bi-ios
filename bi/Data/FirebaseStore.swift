@preconcurrency import FirebaseAuth
import FirebaseCore
@preconcurrency import FirebaseFirestore
@preconcurrency import FirebaseFunctions
import Foundation

/// Where Firebase points, decided apart from starting it so it can be tested.
nonisolated enum FirebaseTarget: Equatable {
    /// The live project, from the bundled `GoogleService-Info.plist`.
    case live
    /// The local emulators of the `demo-bi` project.
    case emulators
    /// No Firebase: the app runs on its local copy alone.
    case none

    /// A debug build never reaches the live project, even with the plist in the bundle:
    /// emulators when launched with `-firebaseEmulators`, otherwise the local copy.
    static func choose(isDebug: Bool, arguments: [String], hasConfigFile: Bool) -> FirebaseTarget {
        if isDebug { return arguments.contains("-firebaseEmulators") ? .emulators : .none }
        return hasConfigFile ? .live : .none
    }
}

/// Starts Firebase once, where `FirebaseTarget` says (see backend/README.md for the emulators).
enum FirebaseSetup {
    private(set) static var isConfigured = false
    private(set) static var usesEmulators = false

    static func configure() -> Bool {
        if isConfigured { return true }
        #if DEBUG
        let isDebug = true
        #else
        let isDebug = false
        #endif
        let target = FirebaseTarget.choose(
            isDebug: isDebug,
            arguments: ProcessInfo.processInfo.arguments,
            hasConfigFile: Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil)
        switch target {
        case .none:
            return false
        case .emulators:
            let options = FirebaseOptions(googleAppID: "1:1234567890:ios:0000000000000000", gcmSenderID: "1234567890")
            options.projectID = "demo-bi"
            options.apiKey = "AIzaDemoKeyForLocalEmulatorsOnly0000000"
            FirebaseApp.configure(options: options)
            Auth.auth().useEmulator(withHost: "127.0.0.1", port: 9099)
            let settings = Firestore.firestore().settings
            settings.host = "127.0.0.1:8080"
            settings.isSSLEnabled = false
            settings.cacheSettings = MemoryCacheSettings()
            Firestore.firestore().settings = settings
            usesEmulators = true
        case .live:
            FirebaseApp.configure()
        }
        isConfigured = true
        return true
    }

    /// Cloud Functions run in europe-west1, near the people using the app.
    static func functions() -> Functions {
        let functions = Functions.functions(region: "europe-west1")
        if usesEmulators { functions.useEmulator(withHost: "127.0.0.1", port: 5001) }
        return functions
    }

    /// People join with a nickname only, so sign-in is anonymous.
    static func uid() async throws -> String {
        if let current = Auth.auth().currentUser { return current.uid }
        return try await Auth.auth().signInAnonymously().user.uid
    }
}

/// `users/{uid}` in Firestore. The whole state is one JSON string for now; `backend/firestore.rules` limits each
/// person to their own document.
struct FirebaseStore: Store {
    private func reference() async throws -> DocumentReference {
        Firestore.firestore().collection("users").document(try await FirebaseSetup.uid())
    }

    func load() async throws -> UserState? {
        let snapshot = try await reference().getDocument()
        guard let json = snapshot.data()?["state"] as? String else { return nil }
        return try JSONDecoder().decode(UserState.self, from: Data(json.utf8))
    }

    func save(_ state: UserState) async throws {
        let json = String(decoding: try JSONEncoder().encode(state), as: UTF8.self)
        try await reference().setData([
            "state": json,
            "nickname": state.nickname,
            "updatedAt": FieldValue.serverTimestamp(),
        ])
    }

    func deleteAll() async throws {
        try await reference().delete()
        try await Auth.auth().currentUser?.delete()
    }
}
