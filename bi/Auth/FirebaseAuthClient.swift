import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import FirebaseFunctions
import Foundation

/// Which Firebase project this build talks to.
///
/// Debug builds always use the local emulators with the `demo-ilnd` project.
/// A `demo-` project cannot reach the cloud, so a debug build can never touch real users.
/// Start the emulators from the ILND repo (Firestore needs Java 21 on PATH):
///
///     firebase emulators:start --only auth,firestore,functions,storage --project demo-ilnd --config firebase/firebase.json
///
/// Release builds read `bi/GoogleService-Info.plist`. That file is git-ignored: download it
/// from the Firebase console (iOS app `app.bi.wellness`) and drop it in the `bi/` folder.
/// Without it a release build shows "bi’ is not set up yet" instead of the sign-in screen.
enum FirebaseSetup {
    static let emulatorProjectID = "demo-ilnd"
    static let emulatorHost = "localhost"
    static let authEmulatorPort = 9099
    static let firestoreEmulatorPort = 8080
    static let functionsEmulatorPort = 5001
    /// Where the Cloud Functions run. Fixed by the backend.
    static let functionsRegion = "europe-west1"

    /// Configures Firebase once and returns its clients, or nil when there is no configuration.
    static func make() -> (auth: AuthClient, backend: Backend)? {
        let functions: Functions
        #if DEBUG
        // Placeholder values in the shape Firebase checks for; the emulators accept any key.
        let options = FirebaseOptions(googleAppID: "1:000000000000:ios:0000000000000000", gcmSenderID: "000000000000")
        options.apiKey = "Ademo-ilnd-local-emulator-only-key00000"
        options.projectID = emulatorProjectID
        FirebaseApp.configure(options: options)
        Auth.auth().useEmulator(withHost: emulatorHost, port: authEmulatorPort)
        // The emulator speaks plain HTTP and forgets everything on restart, so no SSL and no disk cache.
        let settings = Firestore.firestore().settings
        settings.host = "\(emulatorHost):\(firestoreEmulatorPort)"
        settings.isSSLEnabled = false
        settings.cacheSettings = MemoryCacheSettings()
        Firestore.firestore().settings = settings
        functions = Functions.functions(region: functionsRegion)
        functions.useEmulator(withHost: emulatorHost, port: functionsEmulatorPort)
        #else
        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: path) else { return nil }
        FirebaseApp.configure(options: options)
        functions = Functions.functions(region: functionsRegion)
        #endif
        return (FirebaseAuthClient(auth: Auth.auth()), FirebaseBackend(db: Firestore.firestore(), functions: functions))
    }
}

/// `AuthClient` on top of Firebase Auth. The only file that knows Firebase error codes.
struct FirebaseAuthClient: AuthClient {
    let auth: Auth

    var currentUser: AuthUser? {
        auth.currentUser.map { AuthUser(id: $0.uid, email: $0.email, isEmailVerified: $0.isEmailVerified) }
    }

    func signIn(email: String, password: String) async throws {
        try await mapped { _ = try await auth.signIn(withEmail: email, password: password) }
    }

    func createAccount(email: String, password: String) async throws {
        try await mapped {
            let result = try await auth.createUser(withEmail: email, password: password)
            auth.useAppLanguage()
            try await result.user.sendEmailVerification()
        }
    }

    func sendVerificationEmail() async throws {
        try await mapped {
            auth.useAppLanguage()
            try await auth.currentUser?.sendEmailVerification()
        }
    }

    func sendPasswordReset(email: String) async throws {
        try await mapped {
            auth.useAppLanguage()
            try await auth.sendPasswordReset(withEmail: email)
        }
    }

    func reloadUser() async throws {
        try await mapped {
            guard let user = auth.currentUser else { return }
            try await user.reload()
            // The backend reads `email_verified` from the token, so refresh that too.
            _ = try await user.getIDTokenResult(forcingRefresh: true)
        }
    }

    func reauthenticate(password: String) async throws {
        try await mapped {
            guard let user = auth.currentUser, let email = user.email else { throw AuthFailure.unknown }
            _ = try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password))
            _ = try await user.getIDTokenResult(forcingRefresh: true)
        }
    }

    func signOut() throws {
        do {
            try auth.signOut()
        } catch {
            throw Self.failure(for: error)
        }
    }

    private func mapped(_ work: () async throws -> Void) async throws {
        do {
            try await work()
        } catch {
            throw Self.failure(for: error)
        }
    }

    static func failure(for error: Error) -> AuthFailure {
        if let failure = error as? AuthFailure { return failure }
        let nsError = error as NSError
        guard nsError.domain == AuthErrorDomain, let code = AuthErrorCode(rawValue: nsError.code) else {
            return .unknown
        }
        switch code {
        case .invalidEmail: return .invalidEmail
        case .emailAlreadyInUse: return .emailInUse
        case .weakPassword: return .weakPassword
        case .invalidCredential, .wrongPassword, .userNotFound: return .wrongCredentials
        case .userDisabled: return .disabled
        case .tooManyRequests: return .tooManyRequests
        case .networkError: return .network
        case .operationNotAllowed: return .notAllowed
        default: return .unknown
        }
    }
}
