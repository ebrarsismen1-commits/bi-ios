import Foundation

/// The signed-in person, as much as the app needs to know.
struct AuthUser: Equatable {
    let id: String
    let email: String?
    let isEmailVerified: Bool
}

/// Why an auth call failed, without any Firebase type in it.
enum AuthFailure: Error, Equatable {
    case invalidEmail
    case emailInUse
    case weakPassword
    case wrongCredentials
    case disabled
    case tooManyRequests
    case network
    case notAllowed
    case unknown
}

/// Everything the session needs from the auth backend. Email and password only,
/// the same as the first bi’ app. Failures are thrown as `AuthFailure`.
protocol AuthClient {
    var currentUser: AuthUser? { get }
    func signIn(email: String, password: String) async throws
    /// Creates the account and sends the verification email.
    func createAccount(email: String, password: String) async throws
    func sendVerificationEmail() async throws
    /// Sends a link to choose a new password.
    func sendPasswordReset(email: String) async throws
    /// Asks the server again whether the email is verified.
    func reloadUser() async throws
    /// Signs the current person in again, so the server sees a fresh login.
    func reauthenticate(password: String) async throws
    func signOut() throws
}

#if DEBUG
/// Does nothing; lets Xcode previews draw a screen without Firebase.
struct PreviewAuthClient: AuthClient {
    var currentUser: AuthUser?
    func signIn(email: String, password: String) async throws {}
    func createAccount(email: String, password: String) async throws {}
    func sendVerificationEmail() async throws {}
    func sendPasswordReset(email: String) async throws {}
    func reloadUser() async throws {}
    func reauthenticate(password: String) async throws {}
    func signOut() throws {}
}
#endif
